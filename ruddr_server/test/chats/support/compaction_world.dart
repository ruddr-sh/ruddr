import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentMachine;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart' show TailWrote;
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/fleet_shows.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart' show appendLines;

/// The chat services on a fake core as `run` wires them for the context and
/// compaction (SPEC §22): agents, transcripts whose compaction lines take
/// the history's causes, the chat list with Claude's windows, the chat streams
/// and the compactor. Stopped after the test or group that started it.
final class CompactionWorld {
  CompactionWorld._(
    this.core,
    this.terminals,
    this.agents,
    this.transcripts,
    this.list,
    this.streams,
    this.log,
    this._sessions,
    this.compactor,
    this.logLines,
    this.agentLines,
  );

  /// Starts the services on a new fake core, or on [core] and its
  /// [terminals] as another server left them; [settingsPath] is Claude's
  /// settings file, which gives its windows, [idleAfter] how long the
  /// idle rule waits after a turn's end, and [settleAfter] how long a send
  /// whose answer was lost waits to settle (§21), [pasteHold] how long a
  /// message holds its agent's lane at most (L103), and [compactionLimit]
  /// how long a compaction handed to hc waits for its proof before it's
  /// not seen; [now] is the compactor's clock; [mirrors] the transcripts
  /// the server writes itself, which its rows read caught up (S348);
  /// [outside] the homes whose sessions it brings in.
  static Future<CompactionWorld> start(
    TestSessionBuilder sessionBuilder, {
    String? settingsPath,
    Duration idleAfter = const Duration(minutes: 50),
    Duration settleAfter = const Duration(seconds: 10),
    Duration pasteHold = const Duration(seconds: 10),
    Duration compactionLimit = AgentMachine.notSeenWithin,
    DateTime Function()? now,
    FakeHcCore? core,
    FakeTerminals? terminals,
    TranscriptMirrors? mirrors,
    OutsideSessions? outside,
  }) async {
    final hc = core ?? await FakeHcCore.start();
    if (core == null) addTearDown(hc.stop);
    final fakes = terminals ?? FakeTerminals(hc, outside: outside);
    final gateway = HcGateway(
      socketPath: hc.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final logLines = <String>[];
    final agentLines = <String>[];
    // One clock for both: its record dates a `/compact`'s handoff, which
    // its compaction's line comes after (S168).
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: '/srv/ruddr/hooks',
      withSession: withSession,
      settleAfter: settleAfter,
      pasteHold: pasteHold,
      compactionLimit: compactionLimit,
      now: now,
      outside: outside,
      log: agentLines.add,
    );
    final log = CompactionLog(withSession: withSession);
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      chatOf: agents.chat,
      addressOf: agents.addressOf,
      compactionLine: log.lineAt,
      // Its compactions not seen, as the server's (compaction-path/p2 A).
      recordedLines: log.notSeenLinesOf,
      // Only a message Ruddr typed shows queued as yours (S220).
      typedByRuddr: agents.typedQueued,
      // Its proven sends' ids, as the server's (S307).
      withSendId: agents.sendOnce.withSendId,
    );
    final list = ChatList(
      agents: agents,
      transcripts: transcripts,
      settings: {
        AgentKind.claude: ClaudeSettings(claudeSettingsFile(settingsPath)),
      },
    )..catchUp = mirrors?.catchUp;
    final world = CompactionWorld._(
      hc,
      fakes,
      agents,
      transcripts,
      list,
      ChatStreams(agents: agents, transcripts: transcripts, list: list),
      log,
      sessionBuilder,
      Compactor(
        agents: agents,
        transcripts: transcripts,
        list: list,
        log: log,
        idleAfter: idleAfter,
        now: now,
        logLine: logLines.add,
      ),
      logLines,
      agentLines,
    );
    await log.start();
    transcripts.start();
    await agents.start();
    list.start();
    world.compactor.start();
    addTearDown(world.close);
    await until(() => gateway.connected);
    return world;
  }

  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;
  final ChatList list;
  final ChatStreams streams;
  final CompactionLog log;
  final TestSessionBuilder _sessions;
  final Compactor compactor;

  /// What the compactor logged.
  final List<String> logLines;

  /// What the agents' service logged, as a `/compact` hc refused or whose
  /// answer it lost (S190).
  final List<String> agentLines;

  var _closed = false;

  /// Stops this server's services; its rows, the core and its terminals
  /// remain.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await compactor.close();
    await list.close();
    await transcripts.close();
    await agents.close();
  }

  /// Launches [kind] in a scratch folder and waits for it in the fleet.
  Future<AgentView> launch({AgentKind kind = AgentKind.claude}) async {
    final folder = await Directory.systemTemp.createTemp('work.');
    addTearDown(() => folder.delete(recursive: true));
    final agent = await agents.launch(
      LaunchRequest(kind: kind, cwd: folder.path),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// Labels [agentId]'s terminal as its SessionStart hook does: [path] is
  /// its current transcript.
  Future<void> labelSession(String agentId, String path) async {
    const sessionId = 'probe-session';
    final record = terminals.records[agentId]!;
    final labels = {
      ...(record['labels'] as Map).cast<String, String>(),
      'ruddr.session': sessionId,
      'ruddr.transcript': path,
      'ruddr.source': 'startup',
      'ruddr.s.$sessionId': jsonEncode({
        'path': path,
        'source': 'startup',
        'at': 1794034700000,
      }),
    };
    record['labels'] = labels;
    terminals.push(agentId, 'labels', {'labels': labels});
    await hcHolds(
      agents.gateway,
      address: agentId,
      shows: (terminal) => terminal.labels['ruddr.transcript'] == path,
    );
  }

  /// Sets [agentId]'s status to [state], as hc tells it, with its [msg],
  /// and waits for the fleet to show it, even for a moment, as
  /// [fleetShows] does (L230).
  Future<void> status(String agentId, String state, {String? msg}) async {
    await fleetShows(
      agents,
      agentId,
      (view) => view.status?.state.name == state && view.status?.message == msg,
      report: () => terminals.status(agentId, state, msg: msg),
      what: 'the fleet to show $agentId $state',
    );
  }

  /// Has [agentId] ask an Allow? [id] for Bash, as its hook labels one,
  /// and waits for the fleet to show it, even for a moment (L230).
  Future<void> askAllow(String agentId, String id) async {
    await fleetShows(
      agents,
      agentId,
      (view) => view.pendingApprovals.isNotEmpty,
      report: () => terminals.label(agentId, {
        'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': 'dart test'}),
      }),
      what: 'the fleet to show $agentId\'s Allow? $id',
    );
  }

  /// Answers [agentId]'s Allow? [id], as its hook clears it, and waits for
  /// the fleet to show none, even for a moment (L230).
  Future<void> answerAllow(String agentId, String id) async {
    await fleetShows(
      agents,
      agentId,
      (view) => view.pendingApprovals.isEmpty,
      report: () => terminals.label(agentId, {'ruddr.ask.$id': ''}),
      what: 'the fleet to show $agentId with no Allow?',
    );
  }

  /// What the server typed into [agentId], in order.
  List<String> typedInto(String agentId) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.send' && params['terminal'] == agentId)
        params['text']! as String,
  ];

  /// Holds hc's answer to every send until [release] completes.
  void holdSends(Future<void> release) {
    final answer = core.onCall;
    core.onCall = (method, params) => method == 'terminal.send'
        ? release.then((_) => answer(method, params))
        : answer(method, params);
  }

  /// [chatId]'s row now.
  ChatListRow rowOf(int chatId) => list.rowOf(chatId)!;

  /// Writes the history's row of a compaction of [chatId]'s that a record
  /// typed for [cause], handed to hc [at], with [unit] and [focus], seen,
  /// its end its line's to tell, and reads the history again, as a restart
  /// would.
  Future<void> recordCompaction(
    int chatId,
    CompactionCause cause,
    DateTime at, {
    String? unit,
    String? focus,
  }) async {
    await Compaction.db.insertRow(
      _sessions.build(),
      Compaction(
        chatId: chatId,
        cause: cause,
        at: at.toUtc(),
        unit: unit,
        focus: focus,
        seen: true,
      ),
    );
    await log.start();
  }

  /// The history's rows of [chatId]'s compactions, as stored.
  Future<List<Compaction>> historyOf(int chatId) => Compaction.db.find(
    _sessions.build(),
    where: (t) => t.chatId.equals(chatId),
    orderBy: (t) => t.id,
  );

  /// Waits until [chatId]'s live tail reads [path], as [tailReads] does.
  Future<void> untilTailReads(int chatId, String path) =>
      tailReads(list, chatId, path);
}

/// Waits until [list]'s live tail of [chatId] reads [path], its agent's
/// transcript: what is written there after it reaches the tail. A tail
/// finds where it starts some time after the label or the server's start,
/// at the transcript's end then, so until it reads one, Claude's
/// permission-mode line, which Claude writes as it resumes and the chat
/// shows nothing of, goes in every 50 ms, for up to 30 s.
Future<void> tailReads(ChatList list, int chatId, String path) async {
  final read = Completer<void>();
  final told = list.tailEvents.listen((told) {
    if (told.chatId == chatId && told.event is TailWrote && !read.isCompleted) {
      read.complete();
    }
  });
  try {
    final deadline = DateTime.now().add(hangAfter);
    while (!read.isCompleted) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('chat $chatId\'s tail never read $path');
      }
      await appendLines(path, [claudePermissionMode('default')]);
      await Future.any([
        read.future,
        Future<void>.delayed(const Duration(milliseconds: 50)),
      ]);
    }
  } finally {
    await told.cancel();
  }
}

/// Writes Claude's `settings.json` with [settings] in a scratch folder, and
/// returns its path.
Future<String> claudeSettings(Map<String, Object?> settings) async {
  final folder = await Directory.systemTemp.createTemp('claude.');
  addTearDown(() => folder.delete(recursive: true));
  final file = File('${folder.path}/settings.json');
  await file.writeAsString(jsonEncode(settings));
  return file.path;
}

/// A prompt of yours, as Claude records it.
String claudePrompt(String id, String text, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {'content': text},
});

/// Your `/[name] [args]`, a skill or a command file of yours, as Claude Code
/// 2.1.358 records one it takes on in its turn (S740's probe): its tags, marked
/// as yours, no `command-args` for one with none.
String claudeSkillCommand(
  String id,
  String name,
  DateTime at, {
  String? args,
}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'role': 'user',
    'content': [
      '<command-message>$name</command-message>',
      '<command-name>/$name</command-name>',
      if (args != null) '<command-args>$args</command-args>',
    ].join('\n'),
  },
  'origin': {'kind': 'human'},
  'turnOrigin': 'human',
});

/// Your `/[name] [args]`, a command Claude Code 2.1.358 runs itself, as it
/// records one (S740's probe): its tags, on a line of Claude's own.
String claudeOwnCommand(
  String id,
  String name,
  DateTime at, {
  String args = '',
}) => jsonEncode({
  'type': 'system',
  'subtype': 'local_command',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'content':
      '<command-name>/$name</command-name>\n'
      '            <command-message>$name</command-message>\n'
      '            <command-args>$args</command-args>',
  'isMeta': false,
});

/// Your `/compact`, as Claude Code 2.1.358 records it once it compacted
/// (S740's probe): its tags, on a user line that's marked as nobody's.
String claudeCompactCommand(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'role': 'user',
    'content':
        '<command-name>/compact</command-name>\n'
        '            <command-message>compact</command-message>\n'
        '            <command-args></command-args>',
  },
});

/// A prompt of yours with [images] images, as Claude records one it took
/// at rest (S72, probe 17): its [text], its placeholders first, then an
/// image block for each; of [prompt], the prompt its next line names its
/// images' paths for ([claudeImageSources]).
String claudeImagePrompt(
  String id,
  String text,
  DateTime at, {
  required int images,
  String? prompt,
}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'promptId': ?prompt,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {'type': 'text', 'text': text},
      for (var i = 0; i < images; i++) {'type': 'image'},
    ],
  },
});

/// Claude's line after prompt [prompt]'s, naming the [paths] it attached
/// its images from, in order, as it records one it took at rest (S72,
/// probe 17).
String claudeImageSources(
  String id,
  List<String> paths,
  DateTime at, {
  required String prompt,
}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'promptId': prompt,
  'isMeta': true,
  'turnCompanion': true,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      for (final path in paths)
        {'type': 'text', 'text': '[Image: source: $path]'},
    ],
  },
});

/// Claude's reply [text], whose request read a context of [tokens] on
/// [model]: input, cache creation and cache read tokens together, and
/// wrote [output] tokens when given. With [requestedModel] and [effort],
/// the reply names the model it asked for and its effort, as Claude Code
/// 2.1.322's do (S48's probe).
String claudeReply(
  String id,
  String text,
  DateTime at, {
  required int tokens,
  int? output,
  String model = 'claude-haiku-5-5',
  String? requestedModel,
  String? effort,
}) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'requestedModel': ?requestedModel,
  'effort': ?effort,
  'message': {
    'model': model,
    'id': 'msg_$id',
    'content': [
      {'type': 'text', 'text': text},
    ],
    'usage': {
      'input_tokens': 2,
      'cache_creation_input_tokens': 1000,
      'cache_read_input_tokens': tokens - 1002,
      'output_tokens': ?output,
    },
  },
});

/// Claude's line of its permission mode now, [mode], as it writes one
/// with each turn (S48's probe).
String claudePermissionMode(String mode) =>
    jsonEncode({'type': 'permission-mode', 'permissionMode': mode});

/// Claude's line of Bash call [id], at [at], that runs [command] in the
/// background, as [description] says when given: [claudeTaskStarted] of
/// [id] is its result.
String claudeBackgroundCall(
  String id,
  String command,
  DateTime at, {
  String? description,
}) => jsonEncode({
  'type': 'assistant',
  'uuid': 'call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_call-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'Bash',
        'input': {
          'command': command,
          'description': ?description,
          'run_in_background': true,
        },
      },
    ],
  },
});

/// Claude's line of Bash call [id], at [at], that runs [command] in its
/// turn: [claudeCommandEnded] of [id] is its result.
String claudeCommandCall(String id, String command, DateTime at) => jsonEncode({
  'type': 'assistant',
  'uuid': 'call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_call-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

/// Claude's line of call [id]'s result, a command's or a subagent's run's,
/// at [at], with its [output].
String claudeCommandEnded(String id, String output, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'result-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': output,
        'is_error': false,
      },
    ],
  },
});

/// Claude's line of a Bash call's result that runs a task in the
/// background, at [at]: the task [claudeTaskNotice] of [id] ends.
String claudeTaskStarted(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'started-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Command running in background with ID: task-$id.',
      },
    ],
  },
  'toolUseResult': {
    'stdout': '',
    'stderr': '',
    'interrupted': false,
    'backgroundTaskId': 'task-$id',
  },
});

/// Claude's line of Monitor call [id], at [at], that watches [command], as
/// [description] says: [claudeMonitorStarted] of [id] is its result (S452's
/// probe, on Claude Code 2.1.346).
String claudeMonitorCall(
  String id,
  String command,
  DateTime at, {
  required String description,
}) => jsonEncode({
  'type': 'assistant',
  'uuid': 'call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_call-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'Monitor',
        'input': {
          'command': command,
          'description': description,
          'timeout_ms': 1800000,
        },
      },
    ],
  },
});

/// The result of Claude's Monitor call [id], at [at], naming its task:
/// [claudeTaskNotice] of [id] ends it, [claudeMonitorEvent] doesn't.
String claudeMonitorStarted(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'started-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Monitor started (task task-$id).',
      },
    ],
  },
  'toolUseResult': {
    'taskId': 'task-$id',
    'timeoutMs': 1800000,
    'persistent': false,
  },
});

/// Claude Code's notice of a line [event] that Monitor task [id]'s command
/// printed, as Claude takes one at rest (S452's probe): it names the task,
/// and says no status.
String claudeMonitorEvent(String id, String event, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'event-$id-${at.millisecondsSinceEpoch}',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'role': 'user',
    'content':
        '<task-notification>\n'
        '<task-id>task-$id</task-id>\n'
        '<summary>Monitor event: "probe ticks"</summary>\n'
        '<event>$event</event>\n'
        '</task-notification>',
  },
  'origin': {'kind': 'task-notification', 'producer': 'session-task'},
  'promptSource': 'system',
  'turnOrigin': 'task_notification',
});

/// Claude's line of Agent call [id], at [at], run in the background, as
/// [description] says: [claudeAgentStarted] of [id] is its result.
String claudeAgentCall(
  String id,
  String description,
  DateTime at, {
  bool background = true,
}) => jsonEncode({
  'type': 'assistant',
  'uuid': 'call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_call-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'Agent',
        'input': {
          'description': description,
          'prompt': 'Check the parser.',
          if (background) 'run_in_background': 'true',
        },
      },
    ],
  },
});

/// The result of Claude's background Agent call [id], at [at], naming its
/// task (S452's probe): [claudeTaskNotice] of [id] ends it.
String claudeAgentStarted(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'started-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': [
          {'type': 'text', 'text': 'Async agent launched successfully.'},
        ],
      },
    ],
  },
  'toolUseResult': {
    'isAsync': true,
    'status': 'async_launched',
    'agentId': 'task-$id',
  },
});

/// Claude's ScheduleWakeup call [id], at [at], asking its next wake in a
/// minute with its loop's [prompt], `/loop <its words>`, as a loop at its
/// own pace sets its next (L461): [claudeWakeSet] of [id] is its result.
String claudeWakeCall(String id, String prompt, DateTime at) => jsonEncode({
  'type': 'assistant',
  'uuid': 'wake-call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_wake_$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'ScheduleWakeup',
        'input': {
          'delaySeconds': 60,
          'reason': 'About a minute apart.',
          'prompt': prompt,
          'noop': false,
        },
      },
    ],
  },
});

/// The result of Claude's ScheduleWakeup call [id], at [at], setting a wake
/// due at [due], as Claude Code 2.1.346 writes it (S452's probe): its
/// result names no task, only when the wake is due.
String claudeWakeSet(String id, DateTime due, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'wake-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Next wakeup scheduled.',
      },
    ],
  },
  'toolUseResult': {
    'scheduledFor': due.millisecondsSinceEpoch,
    'clampedDelaySeconds': due.difference(at).inSeconds,
    'wasClamped': false,
  },
});

/// The result of Claude's ScheduleWakeup call [id], at [at], that stopped
/// its loop, cancelling each wake it had set (S452's probe).
String claudeLoopStopped(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'stop-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Loop stopped.',
      },
    ],
  },
  'toolUseResult': {
    'scheduledFor': 0,
    'clampedDelaySeconds': 0,
    'wasClamped': false,
    'stopped': true,
    'cancelledWakeups': 1,
  },
});

/// The fire of Claude's loop wake at [at], with its prompt [prompt], as
/// Claude Code 2.1.346 writes it (S452's probe): a task of its own, which
/// no ScheduleWakeup result names.
String claudeLoopFired(String id, String prompt, DateTime at) => jsonEncode({
  'type': 'system',
  'subtype': 'scheduled_task_fire',
  'uuid': 'fire-$id',
  'content': 'Claude resuming /loop wakeup',
  'isMeta': false,
  'timestamp': at.toUtc().toIso8601String(),
  'taskId': 'loop-$id',
  'prompt': prompt,
  'taskKind': 'loop',
  'cronKind': 'loop',
});

/// The result of Claude's CronCreate call [id], at [at], setting cron
/// [cron], every minute, or once when [once] (S452's probe).
String claudeCronSet(
  String id,
  String cron,
  DateTime at, {
  bool once = false,
}) => jsonEncode({
  'type': 'user',
  'uuid': 'cron-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Scheduled job $cron.',
      },
    ],
  },
  'toolUseResult': {
    'id': cron,
    'humanSchedule': 'Every minute',
    'recurring': !once,
    'durable': false,
  },
});

/// The fire of Claude's cron [cron] at [at], with its prompt [prompt]
/// (S452's probe): it names its cron.
String claudeCronFired(String cron, String prompt, DateTime at) => jsonEncode({
  'type': 'system',
  'subtype': 'scheduled_task_fire',
  'uuid': 'fire-$cron-${at.millisecondsSinceEpoch}',
  'content': 'Running scheduled task',
  'isMeta': false,
  'timestamp': at.toUtc().toIso8601String(),
  'taskId': cron,
  'cron': '* * * * *',
  'prompt': prompt,
});

/// Claude's line of CronDelete call [id], at [at], of cron [cron]:
/// [claudeCronDeleted] of [id] is its result.
String claudeCronDeleteCall(String id, String cron, DateTime at) => jsonEncode({
  'type': 'assistant',
  'uuid': 'call-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_call-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'toolu_$id',
        'name': 'CronDelete',
        'input': {'id': cron},
      },
    ],
  },
});

/// The result of Claude's CronDelete call [id], at [at], naming the cron
/// [cron] it cancelled (S452's probe).
String claudeCronDeleted(String id, String cron, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': 'deleted-$id',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'toolu_$id',
        'content': 'Cancelled job $cron.',
      },
    ],
  },
  'toolUseResult': {'id': cron},
});

/// The end of Claude's turn.
String claudeTurnEnd(String id, DateTime at) => jsonEncode({
  'type': 'system',
  'subtype': 'turn_duration',
  'durationMs': 1000,
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
});

/// A command's [output], as Claude records one its terminal ran, as
/// `/autocompact`'s (S596's probe): a user line of its own.
String claudeCommandOutput(String id, String output, DateTime at) =>
    jsonEncode({
      'type': 'user',
      'uuid': id,
      'timestamp': at.toUtc().toIso8601String(),
      'message': {
        'role': 'user',
        'content': '<local-command-stdout>$output</local-command-stdout>',
      },
    });

/// Claude's compaction, by [trigger], of [before] tokens to [after].
String claudeCompaction(
  String id,
  DateTime at, {
  required String trigger,
  required int before,
  required int after,
}) => jsonEncode({
  'type': 'system',
  'subtype': 'compact_boundary',
  'content': 'Conversation compacted',
  'compactMetadata': {
    'trigger': trigger,
    'preTokens': before,
    'postTokens': after,
  },
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
});

/// [text] put in Claude's own queue.
String claudeEnqueue(String text, DateTime at) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'enqueue',
  'timestamp': at.toUtc().toIso8601String(),
  'content': text,
});

/// The oldest message of Claude's own queue taken out.
String claudeDequeue(DateTime at) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'dequeue',
  'timestamp': at.toUtc().toIso8601String(),
});

/// [text], queued, pulled back into Claude's input by Up (S57).
String claudePopAll(String text, DateTime at) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'popAll',
  'timestamp': at.toUtc().toIso8601String(),
  'content': text,
});

/// [text], queued, taken mid-turn (S56).
String claudeRemove(String text, DateTime at) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'remove',
  'timestamp': at.toUtc().toIso8601String(),
  'content': text,
  'reason': 'absorbed_mid_turn',
});

/// Your interrupt of Claude's turn, as it records one (claude/main.jsonl's
/// probe): no turn end follows it.
String claudeInterrupt(String id, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {'type': 'text', 'text': '[Request interrupted by user]'},
    ],
  },
});

/// A call of Bash Claude made, [callId], and its output, [size] characters
/// of it, as a long turn's work writes them: the call's line, then its
/// result's.
List<String> claudeWork(String callId, DateTime at, {required int size}) => [
  jsonEncode({
    'type': 'assistant',
    'uuid': 'call-$callId',
    'timestamp': at.toUtc().toIso8601String(),
    'message': {
      'id': 'msg_call-$callId',
      'content': [
        {
          'type': 'tool_use',
          'id': callId,
          'name': 'Bash',
          'input': {'command': 'dart test'},
        },
      ],
    },
  }),
  jsonEncode({
    'type': 'user',
    'uuid': 'result-$callId',
    'timestamp': at.toUtc().toIso8601String(),
    'message': {
      'content': [
        {
          'type': 'tool_result',
          'tool_use_id': callId,
          'content': 'x' * size,
          'is_error': false,
        },
      ],
    },
  }),
];

/// [text], your message Claude took mid-turn: the `queued_command` line
/// that draws it, after its `remove` (S56).
String claudeTakenMidTurn(String id, String text, DateTime at) => jsonEncode({
  'type': 'attachment',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'attachment': {
    'type': 'queued_command',
    'delivery_id': 'delivery-$id',
    'prompt': text,
    'commandMode': 'prompt',
  },
});

/// Claude's line taking your [prompt], with an image, mid-turn as delivery
/// [id] at [at] (S56, S72).
String takenWithImage(String id, String prompt, DateTime at) => jsonEncode({
  'type': 'attachment',
  'uuid': 'line-$id',
  'timestamp': at.toIso8601String(),
  'attachment': {
    'type': 'queued_command',
    'prompt': [
      {'type': 'text', 'text': prompt},
      {'type': 'image'},
    ],
    'delivery_id': id,
    'commandMode': 'prompt',
  },
});

/// Claude Code's notice of a background task's end, its summary
/// [summary], as Claude takes one at rest; naming the call that left the
/// task running, [call], when given.
String claudeTaskNotice(
  String id,
  String summary,
  DateTime at, {
  String? call,
}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'role': 'user',
    'content':
        '<task-notification>\n'
        '<task-id>task-$id</task-id>\n'
        '${call == null ? '' : '<tool-use-id>$call</tool-use-id>\n'}'
        '<status>completed</status>\n'
        '<summary>$summary</summary>\n'
        '</task-notification>',
  },
  'origin': {'kind': 'task-notification', 'producer': 'session-task'},
  'promptSource': 'system',
  'turnOrigin': 'task_notification',
});

/// The skill in [folder] loaded by Claude's Skill tool, its [body] as its
/// file had it then, as Claude Code 2.1.333 writes it (S289): a meta user
/// line, after the tool's result, whose text names the folder first.
String claudeSkillLoad(
  String id,
  DateTime at, {
  required String folder,
  required String body,
}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'isSidechain': false,
  'isMeta': true,
  'turnCompanion': true,
  'sourceToolUseID': 'toolu_$id',
  'message': {
    'role': 'user',
    'content': [
      {
        'type': 'text',
        'text': 'Base directory for this skill: $folder\n\n$body',
      },
    ],
  },
});

/// The skills a compaction of Claude's puts back, as Claude Code 2.1.333
/// writes them (S289): an `invoked_skills` attachment, each skill by its
/// [skills]' name, its folder and its body as the session held it.
String claudeSkillsPutBack(
  String id,
  DateTime at,
  List<({String name, String folder, String body})> skills,
) => jsonEncode({
  'type': 'attachment',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'isSidechain': false,
  'attachment': {
    'type': 'invoked_skills',
    'skills': [
      for (final (:name, :folder, :body) in skills)
        {
          'name': name,
          'path': 'plugin:$name',
          'content': 'Base directory for this skill: $folder\n\n$body',
        },
    ],
  },
});

/// The first line of Codex's session [id], as it began at [at]: its
/// metadata, which shows nothing in the chat.
String codexSessionMeta(String id, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'session_meta',
  'payload': {'id': id},
});

/// A message that went into Codex, [text], as Codex records it: yours, or
/// another agent's in hc's wrapper.
String codexPrompt(String id, String text, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'UserMessage',
      'id': id,
      'content': [
        {'text': text},
      ],
    },
  },
});

/// Codex's reply [text].
String codexReply(String id, String text, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'AgentMessage',
      'id': id,
      'content': [
        {'text': text},
      ],
    },
  },
});

/// Codex's progress note [text] (L220): its words between its steps, as
/// Codex labels them, `phase: commentary`, never its reply.
String codexNote(String id, String text, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'AgentMessage',
      'id': id,
      'content': [
        {'text': text},
      ],
      'phase': 'commentary',
    },
  },
});

/// Codex's call [callId] of `exec_command` running [command], as its
/// function call tells it: a running call the chat shows until its output.
String codexCommandCall(String callId, String command, DateTime at) =>
    jsonEncode({
      'timestamp': at.toUtc().toIso8601String(),
      'type': 'response_item',
      'payload': {
        'type': 'function_call',
        'call_id': callId,
        'name': 'exec_command',
        'arguments': jsonEncode({'cmd': command}),
      },
    });

/// The [output] of Codex's call [callId], which ends it.
String codexCommandOutput(String callId, String output, DateTime at) =>
    jsonEncode({
      'timestamp': at.toUtc().toIso8601String(),
      'type': 'response_item',
      'payload': {
        'type': 'function_call_output',
        'call_id': callId,
        'output': output,
      },
    });

/// Codex's lines of [command], left running in the background as
/// process [process] at [at]: its call, and that call's result, which the
/// command outlived (S452's probe, codex/background_commands.jsonl).
List<String> codexLeftRunning(int process, String command, DateTime at) => [
  jsonEncode({
    'timestamp': at.toUtc().toIso8601String(),
    'type': 'response_item',
    'payload': {
      'type': 'custom_tool_call',
      'call_id': 'call_$process',
      'name': 'exec',
      'input':
          'const r = await tools.exec_command({cmd: ${jsonEncode(command)}, '
          'yield_time_ms: 1000});\ntext(JSON.stringify(r));\n',
    },
  }),
  jsonEncode({
    'timestamp': at.toUtc().toIso8601String(),
    'type': 'response_item',
    'payload': {
      'type': 'custom_tool_call_output',
      'call_id': 'call_$process',
      'output': [
        {
          'type': 'input_text',
          'text': 'Script completed\nWall time 1.2 seconds\nOutput:\n',
        },
        {
          'type': 'input_text',
          'text': jsonEncode({'session_id': process, 'output': ''}),
        },
      ],
    },
  }),
];

/// Codex's reading of its context at [at]: its last request's [tokens], of
/// a window of 258,400, with its [output] tokens and the session's [total]
/// so far when given.
String codexTokenCount(int tokens, DateTime at, {int? output, int? total}) =>
    jsonEncode({
      'timestamp': at.toUtc().toIso8601String(),
      'type': 'event_msg',
      'payload': {
        'type': 'token_count',
        'info': {
          'total_token_usage': ?switch (total) {
            final total? => {'total_tokens': total},
            null => null,
          },
          'last_token_usage': {
            'input_tokens': tokens,
            'output_tokens': ?output,
          },
          'model_context_window': 258400,
        },
      },
    });

/// Codex's compaction [id] of its context.
String codexCompaction(String id, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {'id': id, 'type': 'ContextCompaction'},
  },
});

/// Your interrupt of Codex's turn, as it records one (the contract kit's
/// codex/transcripts/interrupted.jsonl): no turn end follows it.
String codexTurnAborted(DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {'type': 'turn_aborted'},
});

/// The end of Codex's turn.
String codexTurnEnd(DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {'type': 'task_complete'},
});

/// Codex's thread settings at [at]: what its session runs on from there,
/// as its `/model` applies them (S85's second probe).
String codexSettings(String model, String effort, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'thread_settings_applied',
    'thread_settings': {'model': model, 'reasoning_effort': effort},
  },
});

/// Codex's context of a turn at [at]: its [model], [effort] and approval
/// policy, [approval].
String codexTurnContext(
  String model,
  String effort,
  DateTime at, {
  String approval = 'on-request',
}) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'turn_context',
  'payload': {
    'cwd': '/work',
    'approval_policy': approval,
    'model': model,
    'effort': effort,
    'summary': 'none',
  },
});

/// [text] as Claude records a paste of it in a queued message, marked
/// (SPEC §9.4): the queue trims the blank lines around its marks.
String claudePasted(String text, {String id = 'a1b2'}) =>
    '<pasted_content id="$id">\n$text\n</pasted_content id="$id">';
