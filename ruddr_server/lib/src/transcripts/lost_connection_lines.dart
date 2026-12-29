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

/// [items] without those one of Ruddr's [lines] stands for, as the chat's
/// pages, history and map draw them; [items] itself when there are none: the
/// tries a lost connection's line stands for (S244), and the agent's error
/// of a usage limit it met again while the wait for that limit's reset
/// stands (L689).
List<ChatItem> withoutTries(List<ChatItem> items, Iterable<ChatItem> lines) {
  final runs = [
    for (final line in lines)
      if (line.kind == ChatItemKind.lostConnection) line,
  ];
  final limited = lines.any((line) => line.kind == ChatItemKind.limitReached);
  if (runs.isEmpty && !limited) return items;
  final kept = [
    for (final item in items)
      if (!runs.any((run) => standsFor(run, item)) &&
          !(limited && _limitedAgain(item, lines)))
        item,
  ];
  return kept.length == items.length ? items : kept;
}

/// Whether [item] is the agent's error of a usage limit it had met already
/// (L689): it came before the reset of the limit whose line, of [lines], was
/// the latest then, with no switch to another subscription since, and has no
/// line of its own (AgentService.switchLinesOf).
bool _limitedAgain(ChatItem item, Iterable<ChatItem> lines) {
  if (item.failureCause != InterruptionCause.usageLimit) return false;
  ChatItem? latest;
  DateTime? goesOnAt;
  for (final line in lines) {
    if (line.kind == ChatItemKind.limitReached && line.id == item.id) {
      return false;
    }
    if (line.at.isAfter(item.at)) continue;
    switch (line.kind) {
      case ChatItemKind.limitReached || ChatItemKind.switchedSubscription
          when latest == null || !line.at.isBefore(latest.at):
        latest = line;
        goesOnAt = null;
      case ChatItemKind.limitWait when latest != null:
        goesOnAt = line.subscriptionLine?.goesOnAt;
      default:
    }
  }
  if (latest?.kind != ChatItemKind.limitReached) return false;
  final until = latest!.subscriptionLine?.resetsAt ?? goesOnAt;
  return until != null && item.at.isBefore(until);
}
