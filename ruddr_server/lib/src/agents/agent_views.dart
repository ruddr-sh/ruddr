import 'package:hc_client/hc_client.dart';

import '../approvals/pending_approvals.dart';
import '../generated/protocol.dart';
import 'agent_programs.dart';

/// The chat a ruddr terminal belongs to, from its `ruddr.chat` label.
int? chatIdOf(HcTerminal terminal) =>
    int.tryParse(terminal.labels['ruddr.chat'] ?? '');

/// [terminal] as the fleet shows it, in chat [chatId], at [now]. An agent
/// with no status [attentionAfter] after launch has stopped (SPEC §8.3);
/// Claude's own dialog shows [dialogAfter] after it blocked, and an ask
/// goes once the agent has been out of `blocked` for [movedPastAfter]
/// (§10). Its approvals go on from [approvalsBefore], those it last showed,
/// and its own dialog [answered] ([goingOnFrom]).
AgentView agentViewOf(
  HcTerminal terminal, {
  required int chatId,
  required DateTime now,
  required Duration attentionAfter,
  Duration dialogAfter = defaultDialogAfter,
  Duration movedPastAfter = defaultMovedPastAfter,
  Iterable<ApprovalRequest> approvalsBefore = const [],
  DialogAnswered? answered,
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
      since: statusSince(terminal),
    ),
  },
  pendingApprovals: goingOnFrom(
    approvalsBefore,
    terminal,
    approvalsOf(
      terminal,
      now: now,
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
    ),
    answered: answered,
  ),
  stopped: stopOf(terminal, now: now, attentionAfter: attentionAfter),
);

/// A stop with no status, as a coordinator's line and `ruddr agent ls` say
/// it.
const noStatusWords = 'no status after its launch';

/// Why [terminal]'s agent stopped at [now], or null while it runs, as the
/// fleet's view has it: hc's word. A chat's row says its machine's
/// (S213; AgentMachine.stopOf).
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

/// When [terminal]'s status began, as hc dates it (its `status_ms`); null
/// when hc tells none.
DateTime? statusSince(HcTerminal terminal) => switch (terminal.statusMs) {
  null => null,
  final ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
};

/// Whether [terminal]'s agent is blocked on what no Allow? answers, as hc
/// says (S51's calls; S213): its own question, a sign-in, or the permission
/// of an agent with no Allow? hook, as Codex's. An agent's with one, as
/// Claude's ([AgentCan.allowHook]), is its Allow?, or its own dialog's.
bool blockedOnItsOwn(HcTerminal terminal) => switch (terminal.status) {
  HcStatus(state: 'blocked', :final kind) =>
    kind != 'permission' ||
        !(programLabelled(terminal.labels)?.can.contains(AgentCan.allowHook) ??
            false),
  _ => false,
};

/// When [terminal] must have reported a status by, to count as started.
DateTime readyBy(HcTerminal terminal, Duration attentionAfter) =>
    DateTime.fromMillisecondsSinceEpoch(
      terminal.createdMs,
      isUtc: true,
    ).add(attentionAfter);
