import 'package:hc_client/hc_client.dart';

import '../approvals/pending_approvals.dart';
import '../generated/protocol.dart';

/// The chat a ruddr terminal belongs to, from its `ruddr.chat` label.
int? chatIdOf(HcTerminal terminal) =>
    int.tryParse(terminal.labels['ruddr.chat'] ?? '');

/// [terminal] as the fleet shows it, in chat [chatId], at [now]. An agent
/// with no status [attentionAfter] after launch has stopped (SPEC §8.3);
/// Claude's own dialog shows [dialogAfter] after it blocked, and an ask
/// goes once the agent has been out of `blocked` for [movedPastAfter]
/// (§10).
AgentView agentViewOf(
  HcTerminal terminal, {
  required int chatId,
  required DateTime now,
  required Duration attentionAfter,
  Duration dialogAfter = defaultDialogAfter,
  Duration movedPastAfter = defaultMovedPastAfter,
}) => AgentView(
  id: terminal.address,
  chatId: chatId,
  kind: AgentKind.fromJson(terminal.labels['ruddr.agent'] ?? ''),
  cwd: terminal.cwd,
  live: terminal.live,
  status: switch (terminal.status) {
    null => null,
    final status => AgentStatusView(
      state: AgentState.fromJson(status.state),
      word: status.state,
      blockKind: status.kind,
      message: status.msg,
      progress: status.progress,
      since: switch (terminal.statusMs) {
        null => null,
        final ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      },
    ),
  },
  pendingApprovals: approvalsOf(
    terminal,
    now: now,
    dialogAfter: dialogAfter,
    movedPastAfter: movedPastAfter,
  ),
  stopped: stopOf(terminal, now: now, attentionAfter: attentionAfter),
);

/// Why [terminal]'s agent stopped at [now], or null while it runs.
AgentStop? stopOf(
  HcTerminal terminal, {
  required DateTime now,
  required Duration attentionAfter,
}) {
  if (!terminal.live) return AgentStop.exited;
  if (terminal.status?.state == 'error') return AgentStop.error;
  if (!terminal.reported && !now.isBefore(readyBy(terminal, attentionAfter))) {
    return AgentStop.noStatus;
  }
  return null;
}

/// When [terminal] must have reported a status by, to count as started.
DateTime readyBy(HcTerminal terminal, Duration attentionAfter) =>
    DateTime.fromMillisecondsSinceEpoch(
      terminal.createdMs,
      isUtc: true,
    ).add(attentionAfter);
