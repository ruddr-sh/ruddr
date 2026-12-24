import 'package:hc_client/hc_client.dart';

import '../approvals/pending_approvals.dart';
import '../generated/protocol.dart';
import '../said_duration.dart';
import 'agent_programs.dart';
import 'hc_word.dart';

/// The chat a ruddr terminal belongs to, from its `ruddr.chat` label.
int? chatIdOf(HcTerminal terminal) =>
    int.tryParse(terminal.labels['ruddr.chat'] ?? '');

/// [terminal] as the fleet shows it, in chat [chatId], at [now].
/// Claude's own dialog shows [dialogAfter] after it blocked, and an ask
/// goes once the agent has been out of `blocked` for [movedPastAfter]
/// (§10). Its approvals go on from [approvalsBefore], those it last showed,
/// and its own dialog [answered] ([goingOnFrom]).
AgentView agentViewOf(
  HcTerminal terminal, {
  required int chatId,
  required DateTime now,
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
  status: switch (terminal.word) {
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
  stopped: stopOf(terminal),
);

/// A stop with no status within [limit], how long a start hc tells nothing
/// of is given (S677), as a coordinator's line and `ruddr agent ls` say it.
String noStatusWords(Duration limit) =>
    'no status ${limitWords(limit)} after its launch';

/// Why [terminal]'s agent stopped, or null while it runs, as the fleet's view
/// has it: hc's word. A chat's row says its machine's (S213;
/// AgentMachine.stopOf), which alone tells a start that told nothing (S677).
AgentStop? stopOf(HcTerminal terminal) {
  if (!terminal.live) return AgentStop.exited;
  if (terminal.status?.state == 'error') return AgentStop.error;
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
bool blockedOnItsOwn(HcTerminal terminal) => switch (terminal.word) {
  HcStatus(state: 'blocked', :final kind) =>
    kind != 'permission' ||
        !(programLabelled(terminal.labels)?.can.contains(AgentCan.allowHook) ??
            false),
  _ => false,
};
