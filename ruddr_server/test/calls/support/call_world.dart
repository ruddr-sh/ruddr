import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentMachine;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/outside_sessions.dart'
    show OutsideSessions;
import 'package:ruddr_server/src/calls/call_service.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart'
    show PushData, PushWords;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart' show claudeTurnEnd;
import '../../decisions/support/decision_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// The calls as `run` wires them, on a decision world: what they push kept
/// in [pushes] in place of FCM, their clock movable by [advance]. Stopped
/// after the test or group that started it.
final class CallWorld {
  CallWorld._(this.decisions, this._sessionBuilder, this._before);

  /// Starts the services, the calls unless [calling] is false: then
  /// [restart] starts them. Their chats start in [roles], on hc's [core]
  /// when given, and it returns before hc's first snapshot unless
  /// [waitsForHc] (ChatWorld.start); a start that tells nothing is called
  /// after [startLimit]. With [typesNotes], what an
  /// agent is owed is typed in. The sessions that ran outside the app are
  /// [outside]'s.
  static Future<CallWorld> start(
    TestSessionBuilder sessionBuilder, {
    bool calling = true,
    Roles? roles,
    Duration startLimit = AgentMachine.noStatusAfter,
    bool typesNotes = false,
    FakeHcCore? core,
    bool waitsForHc = true,
    OutsideSessions? outside,
  }) async {
    final world = CallWorld._(
      await DecisionWorld.start(
        sessionBuilder,
        roles: roles,
        startLimit: startLimit,
        typesNotes: typesNotes,
        core: core,
        waitsForHc: waitsForHc,
        outside: outside,
      ),
      sessionBuilder,
      // The calls of the worlds before this one, on the same database.
      await _earlierCalls(sessionBuilder),
    );
    if (calling) await world.restart();
    return world;
  }

  /// How many calls the worlds before this one made on the same database,
  /// their pushes' devices dropped: their gones are none of this world's.
  static Future<int> _earlierCalls(TestSessionBuilder sessionBuilder) async {
    final session = sessionBuilder.build();
    final earlier = await Call.db.find(session);
    for (final call in earlier) {
      if (call.pushedTo != null) {
        await Call.db.updateRow(
          session,
          call.copyWith(pushedTo: null),
          columns: (t) => [t.pushedTo],
        );
      }
    }
    return earlier.length;
  }

  final DecisionWorld decisions;
  ChatWorld get chats => decisions.chats;

  /// What the calls pushed, in order.
  final pushes = <PushData>[];

  /// The words each push in [pushes] carried, in its order (S557).
  final pushedWords = <PushWords?>[];

  /// The row each of [pushes] named its call by (S564), in order.
  final pushedCalls = <int>[];

  /// The ids of the devices each push reaches, as FCM took it for them:
  /// none until a test names them.
  var reaches = const <int>[];

  /// The gones the calls told (S112), in order: each the row it named its
  /// call by, its push's data, and the ids of the devices it went to.
  final gones = <({int call, PushData data, List<int> to})>[];

  /// What the calls logged, across restarts.
  final logLines = <String>[];

  /// The calls now: the latest [restart]'s.
  late CallService calls;
  var _calling = false;

  final TestSessionBuilder _sessionBuilder;
  final int _before;
  var _ahead = Duration.zero;
  final _transcripts = <String, File>{};

  /// Moves the calls' clock [by] ahead of the machine's.
  void advance(Duration by) => _ahead += by;

  /// New calls, on the database through [withSession] when given, stopped
  /// after the test or group that made them.
  CallService _callsOn(WithSession? withSession) {
    final calls = CallService(
      withSession:
          withSession ?? <T>(action) => action(_sessionBuilder.build()),
      agents: chats.agents,
      list: chats.list,
      decisions: decisions.decisions,
      transcripts: chats.transcripts,
      projects: decisions.projects,
      asks: chats.asks,
      push: (call, data, words) async {
        pushedCalls.add(call);
        pushes.add(data);
        pushedWords.add(words);
        return reaches;
      },
      gone: (call, data, to) async =>
          gones.add((call: call, data: data, to: to)),
      now: () => DateTime.now().add(_ahead),
      log: logLines.add,
    );
    addTearDown(calls.close);
    return calls;
  }

  /// Stops the calls and starts them again on the same rows, as a restart
  /// of the server does; the chats and the decisions go on. The new calls
  /// reach the database through [withSession] when given; a start that
  /// fails throws, its calls still [calls].
  Future<void> restart({WithSession? withSession}) async {
    if (_calling) await calls.close();
    calls = _callsOn(withSession);
    _calling = true;
    await calls.start();
  }

  /// Stops the calls, as a server that is down; [restart] starts them.
  Future<void> stop() => calls.close();

  /// The calls made in this world, oldest first, once the checks of what
  /// was read so far are done.
  Future<List<Call>> made() async {
    await calls.settled;
    return (await Call.db.find(
      _sessionBuilder.build(),
      orderBy: (t) => t.id,
    )).skip(_before).toList();
  }

  /// Launches a Claude chat and reports it [status], as hc does, waiting
  /// for its row to say so.
  Future<AgentView> launch({String status = 'working'}) async {
    final agent = await chats.launch();
    await statusOf(agent, status);
    return agent;
  }

  /// Reports [agent]'s status [state], with its [kind] and [msg], at hc's
  /// [turn] when given, as hc does, and waits for its row to say so, and
  /// for its record to take it, as the calls read whether it's at work
  /// (S211): each move asked of the record before it is in by then. An
  /// error waits for its transcript to be read up to it, and a block of its
  /// own for its screen to be looked at, as each is a stop only then (S219).
  Future<void> statusOf(
    AgentView agent,
    String state, {
    String? kind,
    String? msg,
    int? turn,
  }) async {
    chats.terminals.status(agent.id, state, kind: kind, msg: msg, turn: turn);
    await until(() {
      final terminal = chats.agents
          .recordOf(agent.chatId)
          ?.terminalAt(agent.id);
      return chats.list.rowOf(agent.chatId)?.status?.word == state &&
          chats.list.rowOf(agent.chatId)?.status?.blockKind == kind &&
          (terminal == null || terminal.status.name == state);
    });
    if (state == 'error') await chats.errorRead(agent);
    if (state == 'blocked' && kind != 'permission') {
      await chats.blockLooked(agent);
    }
  }

  /// Puts an Allow? for [what] on [agent], as its PermissionRequest hook
  /// does, its agent blocked on it, and waits for its row to show it.
  /// Returns the Allow?'s id: the request's, unless its agent's own dialog
  /// had its card already.
  Future<String> ask(AgentView agent, String what) async {
    await statusOf(agent, 'blocked', kind: 'permission');
    final id = 'a${DateTime.now().microsecondsSinceEpoch * 1000}';
    chats.terminals.label(agent.id, {
      'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': what}),
    });
    return _allowOf(
      agent,
      (approval) => (approval.askId ?? approval.id) == id,
    );
  }

  /// [agent]'s hook takes [answer] to each ask it has, `allow` or `deny`:
  /// its ack names it, and the ask goes.
  void hookTakes(AgentView agent, String answer) {
    final asks = [
      for (final label
          in (chats.terminals.records[agent.id]!['labels']! as Map).keys)
        if ('$label'.startsWith('ruddr.ask.'))
          '$label'.substring('ruddr.ask.'.length),
    ];
    chats.terminals.label(agent.id, {
      for (final id in asks) ...{'ruddr.ack.$id': answer, 'ruddr.ask.$id': ''},
    });
  }

  /// Blocks [agent] on its own dialog for [what], its hook silent, and waits
  /// for its row to show the dialog's Allow?. Returns that Allow?'s id.
  Future<String> showDialog(AgentView agent, String what) async {
    await statusOf(
      agent,
      'blocked',
      kind: 'permission',
      msg: 'approve Bash: $what',
      turn: ++_dialogs,
    );
    return _allowOf(
      agent,
      (approval) => approval.kind == ApprovalKind.dialog,
    );
  }

  /// Puts your [answer] to [agent]'s own dialog in hc, `allow` or `deny`, as
  /// the server does before it presses the dialog's key.
  void answerDialog(AgentView agent, String answer) {
    final turn = chats.terminals.records[agent.id]!['turn'];
    chats.terminals.label(agent.id, {'ruddr.dialog.$turn': answer});
  }

  /// The dialogs [showDialog] showed, each at a turn of its own: a dialog is
  /// known by its terminal and its turn, which the worlds before this one, on
  /// the same database, had too.
  static var _dialogs = 0;

  /// The id of the Allow? of [agent]'s row that [picks] tells, once it shows.
  Future<String> _allowOf(
    AgentView agent,
    bool Function(ApprovalRequest approval) picks,
  ) async {
    ApprovalRequest? shown() => chats.list
        .rowOf(agent.chatId)
        ?.pendingApprovals
        .where(picks)
        .firstOrNull;
    await until(() => shown() != null, what: 'the Allow? on its row');
    return shown()!.id;
  }

  /// Ends [agent]'s program on its own with [exitCode], as hc reports it,
  /// and waits for its row to show the end.
  Future<void> exit(AgentView agent, int exitCode) async {
    final finishedMs = DateTime.now().millisecondsSinceEpoch;
    chats.terminals.records[agent.id]!
      ..['state'] = 'finished'
      ..['reason'] = 'exited'
      ..['exit_code'] = exitCode
      ..['finished_ms'] = finishedMs;
    chats.terminals.push(agent.id, 'finished', {
      'exit_code': exitCode,
      'finished_ms': finishedMs,
      'reason': 'exited',
      'signal': null,
    });
    await until(() => chats.list.rowOf(agent.chatId)?.stopped != null);
  }

  /// The id member chat [chatId]'s latest stop is kept by, which its
  /// coordinator's line names it by.
  Future<int> stopRowOf(int chatId) async {
    final rows = await MemberAsk.db.find(
      _sessionBuilder.build(),
      where: (t) => t.chatId.equals(chatId) & t.type.equals(CallType.stopped),
      orderBy: (t) => t.id,
    );
    return rows.last.id!;
  }

  /// Ends [agent]'s program as `hc kill` does, and waits for its row to
  /// show the end.
  Future<void> kill(AgentView agent) async {
    await chats.agents.gateway.kill(agent.id);
    await until(() => chats.list.rowOf(agent.chatId)?.stopped != null);
  }

  /// A transcript for [agent], labelled as its session's: lines go in with
  /// [write]. With [writtenBy], one that agent wrote, as the agent its
  /// chat moved from did (S648; ChatWorld.labelSessionOf). It holds
  /// [holding] as it's labelled, as [source].
  Future<File> transcriptOf(
    AgentView agent, {
    AgentKind? writtenBy,
    List<String> holding = const [],
    String source = 'startup',
  }) async {
    if (_transcripts[agent.id] case final known?) return known;
    final folder = await Directory.systemTemp.createTemp('transcript.');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/s1.jsonl');
    await file.writeAsString(holding.map((line) => '$line\n').join());
    if (writtenBy == null) {
      await chats.labelSession(
        agent.id,
        sessionId: 'session-${agent.chatId}',
        path: file.path,
        source: source,
      );
    } else {
      await chats.labelSessionOf(
        writtenBy,
        agent.id,
        sessionId: 'session-${agent.chatId}',
        path: file.path,
        source: source,
      );
    }
    _transcripts[agent.id] = file;
    return file;
  }

  /// Reports the end of a Claude turn in both sources: hc's status, then
  /// its transcript's end marker (SPEC §9.6), dated [at], else now.
  Future<void> endTurnOf(AgentView agent, {DateTime? at}) async {
    final transcript = await transcriptOf(agent);
    await statusOf(agent, 'idle');
    final end = at ?? DateTime.now().toUtc();
    await write(agent, transcript, [
      claudeTurnEnd('end-${end.microsecondsSinceEpoch}', end),
    ], end: end);
  }

  /// Begins [agent]'s turn at [at] on [line], the line that starts it, as
  /// its transcript reads it (S211): hc says it works, and [line] goes at
  /// the end of its transcript; waits until its record read the line.
  Future<void> beginTurnOf(
    AgentView agent,
    String line, {
    required DateTime at,
  }) async {
    final transcript = await transcriptOf(agent);
    await statusOf(agent, 'working');
    await transcript.writeAsString('$line\n', mode: FileMode.append);
    await until(() {
      final begun = chats.agents
          .recordOf(agent.chatId)
          ?.terminalAt(agent.id)
          ?.begunAt;
      return begun != null && !begun.isBefore(at);
    });
  }

  /// Writes [lines] at the end of [transcript], and waits for [agent]'s
  /// row to have read a turn's end at [end].
  Future<void> write(
    AgentView agent,
    File transcript,
    List<String> lines, {
    required DateTime end,
  }) async {
    await transcript.writeAsString(
      '${lines.join('\n')}\n',
      mode: FileMode.append,
    );
    await rowRead(
      chats.list,
      agent.chatId,
      (row) => row.lastTurnEndedAt == end.toUtc(),
    );
  }
}

/// An app watching the calls: the calls it got, and where it says it is.
final class Watching {
  Watching._(this._places, this.calls);

  final StreamController<AppPlace> _places;

  /// The calls it got, in order.
  final List<CallView> calls;

  /// Says it's at [place] now.
  void at(AppPlace place) => _places.add(place);

  /// Ends its places' stream, its watch going on.
  Future<void> endPlaces() => _places.close();
}

/// Watches [world]'s calls as an app at [place], from now until the test or
/// group ends.
Watching watchAs(CallWorld world, AppPlace place) {
  // Sync: the place stands as soon as it's sent.
  final places = StreamController<AppPlace>(sync: true);
  final calls = <CallView>[];
  final subscription = world.calls
      .watch(places.stream)
      .listen((event) => calls.add(event.call!));
  addTearDown(subscription.cancel);
  places.add(place);
  return Watching._(places, calls);
}

/// The desktop app at [chatId], or at none, [front] or behind.
AppPlace desktopAt({required bool front, int? chatId}) =>
    AppPlace(platform: DevicePlatform.windows, front: front, chatId: chatId);

/// The phone at [chatId], or at none, [front] or behind.
AppPlace phoneAt({required bool front, int? chatId}) =>
    AppPlace(platform: DevicePlatform.android, front: front, chatId: chatId);
