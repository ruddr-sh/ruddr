import '../generated/protocol.dart';

/// The causes whose run of tries draws one line in its chat (S244;
/// agents.md, Auto resume, In the chat, once): a lost connection and
/// capacity. A usage limit keeps its own line (S204).
const triedCauses = {InterruptionCause.connection, InterruptionCause.capacity};

/// Whether [item] is what each try of a run draws, which its line stands
/// for (S244): the agent's own error of a lost connection or capacity
/// ([ChatItem.failureCause]), or Ruddr's "Continue where you stopped."
/// ([ChatItem.ruddrResume]).
bool isTryLine(ChatItem item) =>
    triedCauses.contains(item.failureCause) || item.ruddrResume == true;

/// Whether the lost connection's [line] stands for [item] (S244): a try's
/// line ([isTryLine]) from its turn's stop to the run's end, that end
/// included.
bool standsFor(ChatItem line, ChatItem item) {
  final run = line.lostConnection;
  final since = run?.since;
  if (line.kind != ChatItemKind.lostConnection || since == null) return false;
  if (item.at.isBefore(since)) return false;
  if (run?.endedAt case final ended? when item.at.isAfter(ended)) {
    return false;
  }
  return isTryLine(item);
}

/// Whether a chat's lines of its usage limits stand for an item, its agent's
/// own error of one, as the server keeps them (S855; AgentService
/// .limitsStandForItem).
typedef LimitsStandFor = bool Function(ChatItem item);

/// [items] without those one of Ruddr's [lines] stands for, as the chat's
/// pages, history and map draw them; [items] itself when there are none: the
/// tries a lost connection's line stands for (S244), and the agent's error
/// of a usage limit that [limits] says a limit's line does (L689, S855), but
/// for one whose own line is among [lines], which takes its place there.
List<ChatItem> withoutTries(
  List<ChatItem> items,
  Iterable<ChatItem> lines, {
  required LimitsStandFor limits,
}) {
  final runs = [
    for (final line in lines)
      if (line.kind == ChatItemKind.lostConnection) line,
  ];
  bool leavesOut(ChatItem item) =>
      runs.any((run) => standsFor(run, item)) ||
      limits(item) &&
          !lines.any(
            (line) =>
                line.kind == ChatItemKind.limitReached && line.id == item.id,
          );
  final kept = [
    for (final item in items)
      if (!leavesOut(item)) item,
  ];
  return kept.length == items.length ? items : kept;
}
