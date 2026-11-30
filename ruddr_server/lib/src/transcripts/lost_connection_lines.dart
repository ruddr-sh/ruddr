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

/// [items] without those a lost connection's line among [lines] stands
/// for (S244), as the chat's pages, history and map draw them; [items]
/// itself when there are none.
List<ChatItem> withoutTries(List<ChatItem> items, Iterable<ChatItem> lines) {
  final runs = [
    for (final line in lines)
      if (line.kind == ChatItemKind.lostConnection) line,
  ];
  if (runs.isEmpty) return items;
  final kept = [
    for (final item in items)
      if (!runs.any((run) => standsFor(run, item))) item,
  ];
  return kept.length == items.length ? items : kept;
}
