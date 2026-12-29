import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/approvals/approval_lines.dart';
import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/approvals/pending_approvals.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../contract/support/kit.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// A server's approval services on a fake core, as `run` wires them: the
/// agents, their transcripts, the approvals, the lines of those that went,
/// the chat list, whose tails the chat streams follow (S520), and the chat
/// streams. Stopped after the test or group that started it;
/// [restart] starts another server on the same core.
final class ApprovalWorld {
  ApprovalWorld._(
    this.sessionBuilder,
    this.core,
    this.terminals,
    this.agents,
    this.transcripts,
    this.list,
    this.approvals,
    this.lines,
    this.ackWait,
    this.movedPastAfter,
    this.wordsWithin,
    this.now,
    this._clock,
    this._lineWrites,
  ) : streams = ChatStreams(
        agents: agents,
        transcripts: transcripts,
        approvalLines: lines,
      );

  /// Starts a server on a new fake core. Claude's own dialog shows
  /// [dialogAfter] after hc reports it, or once the test says after a
  /// [block], an answer waits [ackWait] for the hook's ack, an agent out of
  /// `blocked` for [movedPastAfter] with no ack moved past its ask, and what
  /// follows a deny's keys waits [wordsWithin] for the agent to be past its
  /// dialog.
  static Future<ApprovalWorld> start(
    TestSessionBuilder sessionBuilder, {
    Duration ackWait = const Duration(seconds: 2),
    Duration movedPastAfter = defaultMovedPastAfter,
    Duration wordsWithin = const Duration(seconds: 10),
    DateTime Function()? now,
  }) async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    return _on(
      sessionBuilder,
      core,
      FakeTerminals(core),
      ackWait,
      movedPastAfter,
      wordsWithin,
      now ?? DateTime.now,
      _LineWrites(),
    );
  }

  static Future<ApprovalWorld> _on(
    TestSessionBuilder sessionBuilder,
    FakeHcCore core,
    FakeTerminals terminals,
    Duration ackWait,
    Duration movedPastAfter,
    Duration wordsWithin,
    DateTime Function() now,
    _LineWrites lineWrites,
  ) async {
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final clock = _AgentsClock(now);
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: '/srv/ruddr/hooks',
      withSession: withSession,
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
      now: clock.read,
    );
    final lines = ApprovalLines(
      agents: agents,
      // Its writes wait while a test holds them, and its reads of a chat's
      // lines too, unless they're let go.
      withSession: <T>(action) async {
        if (!lineWrites.readsGo || T != List<ApprovalLine>) {
          await lineWrites.held?.future;
        }
        return withSession(action);
      },
      now: now,
    );
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      chatOf: agents.chat,
      addressOf: agents.addressOf,
      recordedLines: lines.linesOf,
      // Only a message Ruddr typed shows queued as yours (S220).
      typedByRuddr: agents.typedQueued,
    );
    final approvals = ApprovalService(
      agents: agents,
      lines: lines,
      ackWait: ackWait,
      wordsWithin: wordsWithin,
      now: now,
    );
    // Each live chat's one tail, which its streams follow (S520).
    final list = ChatList(agents: agents, transcripts: transcripts);
    final world = ApprovalWorld._(
      sessionBuilder,
      core,
      terminals,
      agents,
      transcripts,
      list,
      approvals,
      lines,
      ackWait,
      movedPastAfter,
      wordsWithin,
      now,
      clock,
      lineWrites,
    );
    transcripts.start();
    approvals.start();
    await lines.start();
    await agents.start();
    list.start();
    addTearDown(world.stop);
    await until(() => gateway.connected);
    return world;
  }

  /// How long hc must report an agent's own dialog before its card shows,
  /// by the clock its server reads.
  static const dialogAfter = Duration(milliseconds: 100);

  final TestSessionBuilder sessionBuilder;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;
  final ChatList list;
  final ApprovalService approvals;
  final ApprovalLines lines;
  final ChatStreams streams;
  final Duration ackWait;
  final Duration movedPastAfter;
  final Duration wordsWithin;
  final DateTime Function() now;
  final _AgentsClock _clock;
  final _LineWrites _lineWrites;
  var _stopped = false;

  /// Stops this server's services; the core and its terminals stay.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await approvals.close();
    _lineWrites.held?.complete();
    _lineWrites.held = null;
    await lines.close();
    await list.close();
    await transcripts.close();
    await agents.close();
  }

  /// Stops this server and starts another on the same core, which finds
  /// the terminals and their labels in its first snapshot.
  Future<ApprovalWorld> restart() async {
    await stop();
    final next = await _on(
      sessionBuilder,
      core,
      terminals,
      ackWait,
      movedPastAfter,
      wordsWithin,
      now,
      _LineWrites(),
    );
    for (final address in terminals.records.keys) {
      await hcHolds(next.agents.gateway, address: address);
    }
    return next;
  }

  /// Launches Claude, or the agent [kind], in a scratch folder and waits
  /// for it in the fleet.
  Future<AgentView> launch({AgentKind kind = AgentKind.claude}) async {
    final folder = await Directory.systemTemp.createTemp('work.');
    addTearDown(() => folder.delete(recursive: true));
    final agent = await agents.launch(
      LaunchRequest(kind: kind, cwd: folder.path),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// Holds the writes of the Allow?s' lines until [releaseLineWrites]; the
  /// reads of a chat's too, unless [readsGo].
  void holdLineWrites({bool readsGo = false}) {
    _lineWrites
      ..readsGo = readsGo
      ..held ??= Completer<void>();
  }

  /// Lets the held writes of the Allow?s' lines go.
  void releaseLineWrites() {
    _lineWrites.held?.complete();
    _lineWrites.held = null;
  }

  /// The lines of the Allow?s that went in chat [chatId]'s newest page.
  Future<List<ChatItem>> approvalLinesOf(int chatId) async => [
    for (final item in (await streams.page(chatId)).items)
      if (item.kind == ChatItemKind.approval) item,
  ];

  /// Waits until chat [chatId]'s page shows the line of the approval [id].
  Future<ChatItem> lineOnce(int chatId, String id) async {
    final deadline = DateTime.now().add(hangAfter);
    while (true) {
      final line = (await approvalLinesOf(
        chatId,
      )).where((item) => item.approval?.id == id).firstOrNull;
      if (line != null) return line;
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('no line of $id in chat $chatId');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  /// A transcript for [agent], labelled as its session's, as its
  /// SessionStart hook does: lines go in with [write].
  Future<File> transcriptOf(AgentView agent) async {
    final folder = await Directory.systemTemp.createTemp('transcript.');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/s1.jsonl');
    await file.writeAsString('');
    final session = 'session-${agent.chatId}';
    terminals.label(agent.id, {
      'ruddr.session': session,
      'ruddr.transcript': file.path,
      'ruddr.source': 'startup',
      'ruddr.s.$session': jsonEncode({
        'path': file.path,
        'source': 'startup',
        'at': DateTime.now().millisecondsSinceEpoch,
      }),
    });
    await hcHolds(
      agents.gateway,
      address: agent.id,
      shows: (terminal) => terminal.labels['ruddr.transcript'] == file.path,
    );
    return file;
  }

  /// Writes [lines] at the end of [transcript].
  Future<void> write(File transcript, List<String> lines) =>
      transcript.writeAsString('${lines.join('\n')}\n', mode: FileMode.append);

  /// The status word of [agentId] as this server's mirror holds it.
  String? stateOf(String agentId) =>
      agents.gateway.terminals[agentId]?.status?.state;

  /// Blocks [agentId] on a permission at hc turn [turn], as hc reports
  /// Claude's dialog, its screen, where the test drew none, Claude's own
  /// tool prompt as its kit recorded it (`screens/permission.json`): its
  /// cursor on "1. Yes", over "Yes, and …" and "No", Esc its cancel.
  ///
  /// The dialog's own card then waits, however slow the machine, until the
  /// test says its wait ends ([dialogWaitEnds]), as [ask] does once its
  /// hook's card is there, and [dialogShows]. So an ask that lands late, as
  /// after a stall, finds no card of the dialog's before it.
  void block(String agentId, {required int turn, String what = 'ls -la'}) {
    _clock.stop();
    _report(agentId, turn: turn, what: what);
  }

  /// Ends the wait a [block] left its dialog in: its card shows
  /// [dialogAfter] after the block, or at once where that has passed, while
  /// no hook asks.
  void dialogWaitEnds() => _clock.goOn();

  /// Ends the wait a [block] of [agentId] left its dialog in
  /// ([dialogWaitEnds]), and waits for the dialog's card.
  Future<void> dialogShows(String agentId) async {
    dialogWaitEnds();
    final id = dialogId(agentId, terminals.records[agentId]!['turn']! as int);
    await until(
      () => pendingIds(agentId).contains(id),
      what: 'the card of its own dialog, $id',
    );
  }

  /// Waits until a dialog hc reported before this call would have its card:
  /// another Claude's, reported now, has its own, whose wait began later.
  Future<void> dialogWaitPasses() async {
    final later = await launch();
    _report(later.id, turn: 1, what: 'true');
    await until(
      () => pendingIds(later.id).isNotEmpty,
      what: 'a later dialog\'s card',
    );
  }

  void _report(String agentId, {required int turn, required String what}) {
    terminals.screens.putIfAbsent(
      agentId,
      () =>
          Kit.named('claude').json('screens/permission.json')['text']!
              as String,
    );
    terminals.status(
      agentId,
      'blocked',
      kind: 'permission',
      msg: 'approve Bash: $what',
      turn: turn,
    );
  }

  /// Asks for Bash on [what] in [agentId] as the PermissionRequest hook
  /// does, and waits for its card in the fleet; then the wait a [block]
  /// left its dialog in ends ([dialogWaitEnds]). Returns the request's id,
  /// which its card is known by too, unless the dialog had its own already.
  /// Its hook asked at [askedAt], now unless given.
  Future<String> ask(
    String agentId, {
    String what = 'ls -la',
    DateTime? askedAt,
  }) async {
    final id = putAsk(agentId, what: what, askedAt: askedAt);
    await until(
      () => pendingOf(
        agentId,
      ).any((approval) => (approval.askId ?? approval.id) == id),
      what: 'the card of the ask $id',
    );
    dialogWaitEnds();
    return id;
  }

  /// Puts an ask for Bash on [what] in [agentId], as its hook does, waiting
  /// for nothing: one its hook asked at [askedAt], now unless given. Returns
  /// the request's id.
  String putAsk(String agentId, {required String what, DateTime? askedAt}) {
    final id = 'a${(askedAt ?? DateTime.now()).microsecondsSinceEpoch}000';
    terminals.label(agentId, {
      'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': what}),
    });
    return id;
  }

  /// Puts an ask for Bash on [what] in [agentId] as [putAsk] does, its event
  /// held back until [tellLabels]: only hc's own answers show it meanwhile.
  String putAskUntold(String agentId, {required String what}) {
    final id = 'a${DateTime.now().microsecondsSinceEpoch}000';
    final record = terminals.records[agentId]!;
    record['labels'] = {
      ...record['labels']! as Map,
      'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': what}),
    };
    return id;
  }

  /// hc tells [agentId]'s labels as they are now.
  void tellLabels(String agentId) => terminals.label(agentId, const {});

  /// The hook taking each reply the server writes, as the real one does a
  /// poll later: the ack names it, and the ask and the reply go.
  void hookTakesReplies() {
    terminals.onLabel = (terminal, labels) {
      for (final MapEntry(:key, :value) in labels.entries) {
        if (!key.startsWith('ruddr.reply.') || value.isEmpty) continue;
        final id = key.substring('ruddr.reply.'.length);
        Timer(const Duration(milliseconds: 30), () {
          terminals.label(terminal, {
            'ruddr.ack.$id': value,
            'ruddr.ask.$id': '',
            'ruddr.reply.$id': '',
          });
        });
      }
    };
  }

  /// The hook giving up on [id]: it acks `expired` and clears its ask,
  /// leaving any reply.
  void hookGivesUp(String agentId, String id) => terminals.label(agentId, {
    'ruddr.ack.$id': 'expired',
    'ruddr.ask.$id': '',
  });

  /// The ids of the approvals the fleet shows for [agentId].
  List<String> pendingIds(String agentId) => [
    for (final approval in pendingOf(agentId)) approval.id,
  ];

  /// The approvals the fleet shows for [agentId].
  List<ApprovalRequest> pendingOf(String agentId) =>
      agents.agents[agentId]?.pendingApprovals ?? const [];

  /// [agentId]'s labels in hc that name the request [id].
  Map<String, String> labelsOf(String agentId, String id) => {
    for (final MapEntry(:key, :value)
        in (terminals.records[agentId]!['labels'] as Map)
            .cast<String, String>()
            .entries)
      if (key.endsWith('.$id')) key: value,
  };

  /// The labels the server asked hc to remove from [agentId], in order.
  List<String> labelsRemoved(String agentId) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.label' && params['terminal'] == agentId)
        for (final MapEntry(:key, :value)
            in (params['labels'] as Map).cast<String, String>().entries)
          if (value.isEmpty) key,
  ];

  /// The replies the server wrote to hc, in order, as (terminal, label,
  /// answer).
  List<(String, String, String)> get repliesWritten =>
      labelsWritten('ruddr.reply.');

  /// The labels under [prefix] the server wrote, each with its terminal
  /// and value, in order: none it removed.
  List<(String, String, String)> labelsWritten(String prefix) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.label')
        for (final MapEntry(:key, :value)
            in (params['labels'] as Map).cast<String, String>().entries)
          if (key.startsWith(prefix) && value.isNotEmpty)
            (params['terminal'] as String, key, value),
  ];
}

/// The clock a world's agents read: the world's, which stands still from a
/// block until the test says its dialog's wait ends. The server's own timer
/// looks at the dialog again each time its wait would be over, so its card
/// comes by that timer once the clock goes on.
final class _AgentsClock {
  _AgentsClock(this._now);

  final DateTime Function() _now;
  DateTime? _stoppedAt;

  DateTime read() => _stoppedAt ?? _now();

  void stop() => _stoppedAt ??= _now();

  void goOn() => _stoppedAt = null;
}

/// Whether a test holds the writes of the Allow?s' lines, and until when.
final class _LineWrites {
  Completer<void>? held;

  /// Whether the reads of a chat's lines go while they are.
  var readsGo = false;
}

/// Claude's call of Bash on [command], as it writes it while its Allow?
/// waits, stamped with its message's time (S31's probe).
String claudeBashCall(
  String id,
  String callId,
  String command,
  DateTime at,
) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_$id',
    'content': [
      {
        'type': 'tool_use',
        'id': callId,
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

/// The result of Claude's call [callId], as it writes it after the
/// answer, at the answer's time.
String claudeCallResult(String id, String callId, DateTime at) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': callId,
        'content': '(Bash completed with no output)',
        'is_error': false,
      },
    ],
  },
});
