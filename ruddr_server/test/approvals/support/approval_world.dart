import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/approvals/approval_service.dart';
import 'package:command_server/src/approvals/pending_approvals.dart';
import 'package:command_server/src/chats/chat_streams.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:command_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// A server's approval services on a fake core, as `run` wires them: the
/// agents, their transcripts, the approvals and the chat streams. Stopped
/// after the test or group that started it; [restart] starts another
/// server on the same core.
final class ApprovalWorld {
  ApprovalWorld._(
    this.sessionBuilder,
    this.core,
    this.terminals,
    this.agents,
    this.transcripts,
    this.approvals,
    this.ackWait,
    this.movedPastAfter,
    this.now,
  ) : streams = ChatStreams(agents: agents, transcripts: transcripts);

  /// Starts a server on a new fake core. Claude's own dialog shows
  /// [dialogAfter] after hc reports it, an answer waits [ackWait] for the
  /// hook's ack, and an agent out of `blocked` for [movedPastAfter] with no
  /// ack moved past its ask.
  static Future<ApprovalWorld> start(
    TestSessionBuilder sessionBuilder, {
    Duration ackWait = const Duration(seconds: 2),
    Duration movedPastAfter = defaultMovedPastAfter,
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
      now ?? DateTime.now,
    );
  }

  static Future<ApprovalWorld> _on(
    TestSessionBuilder sessionBuilder,
    FakeHcCore core,
    FakeTerminals terminals,
    Duration ackWait,
    Duration movedPastAfter,
    DateTime Function() now,
  ) async {
    final gateway = HcGateway(
      socketPath: core.socketPath,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: '/srv/command/hooks',
      withSession: withSession,
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
      now: now,
    );
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      chatOf: agents.chat,
    );
    final approvals = ApprovalService(
      agents: agents,
      ackWait: ackWait,
      now: now,
    );
    final world = ApprovalWorld._(
      sessionBuilder,
      core,
      terminals,
      agents,
      transcripts,
      approvals,
      ackWait,
      movedPastAfter,
      now,
    );
    transcripts.start();
    approvals.start();
    await agents.start();
    addTearDown(world.stop);
    await until(() => gateway.connected);
    return world;
  }

  /// How long hc must report Claude's dialog before its card shows.
  static const dialogAfter = Duration(milliseconds: 100);

  final TestSessionBuilder sessionBuilder;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;
  final ApprovalService approvals;
  final ChatStreams streams;
  final Duration ackWait;
  final Duration movedPastAfter;
  final DateTime Function() now;
  var _stopped = false;

  /// Stops this server's services; the core and its terminals stay.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await approvals.close();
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
      now,
    );
    await until(
      () => terminals.records.keys.every(
        next.agents.gateway.terminals.containsKey,
      ),
    );
    return next;
  }

  /// Launches Claude in a scratch folder and waits for it in the fleet.
  Future<AgentView> launch() async {
    final folder = await Directory.systemTemp.createTemp('work.');
    addTearDown(() => folder.delete(recursive: true));
    final agent = await agents.launch(
      LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// The status word of [agentId] as this server's mirror holds it.
  String? stateOf(String agentId) =>
      agents.gateway.terminals[agentId]?.status?.state;

  /// Blocks [agentId] on a permission at hc turn [turn], as hc reports
  /// Claude's dialog.
  void block(String agentId, {required int turn, String what = 'ls -la'}) =>
      terminals.status(
        agentId,
        'blocked',
        kind: 'permission',
        msg: 'approve Bash: $what',
        turn: turn,
      );

  /// Asks for Bash on [what] in [agentId] as the PermissionRequest hook
  /// does, and waits for its card in the fleet. Returns the request's id.
  Future<String> ask(String agentId, {String what = 'ls -la'}) async {
    final id = 'a${DateTime.now().microsecondsSinceEpoch}000';
    terminals.label(agentId, {
      'command.ask.$id': jsonEncode({'tool': 'Bash', 'what': what}),
    });
    await until(() => pendingIds(agentId).contains(id));
    return id;
  }

  /// The hook taking each reply the server writes, as the real one does a
  /// poll later: the ack names it, and the ask and the reply go.
  void hookTakesReplies() {
    terminals.onLabel = (terminal, labels) {
      for (final MapEntry(:key, :value) in labels.entries) {
        if (!key.startsWith('command.reply.') || value.isEmpty) continue;
        final id = key.substring('command.reply.'.length);
        Timer(const Duration(milliseconds: 30), () {
          terminals.label(terminal, {
            'command.ack.$id': value,
            'command.ask.$id': '',
            'command.reply.$id': '',
          });
        });
      }
    };
  }

  /// The hook giving up on [id]: it acks `expired` and clears its ask,
  /// leaving any reply.
  void hookGivesUp(String agentId, String id) => terminals.label(agentId, {
    'command.ack.$id': 'expired',
    'command.ask.$id': '',
  });

  /// The ids of the approvals the fleet shows for [agentId].
  List<String> pendingIds(String agentId) => [
    for (final approval
        in agents.agents[agentId]?.pendingApprovals ?? <ApprovalRequest>[])
      approval.id,
  ];

  /// [agentId]'s labels in hc that name the request [id].
  Map<String, String> labelsOf(String agentId, String id) => {
    for (final MapEntry(:key, :value)
        in (terminals.records[agentId]!['labels'] as Map)
            .cast<String, String>()
            .entries)
      if (key.endsWith('.$id')) key: value,
  };

  /// The replies the server wrote to hc, in order, as (terminal, label,
  /// answer).
  List<(String, String, String)> get repliesWritten => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.label')
        for (final MapEntry(:key, :value)
            in (params['labels'] as Map).cast<String, String>().entries)
          if (key.startsWith('command.reply.') && value.isNotEmpty)
            (params['terminal'] as String, key, value),
  ];
}
