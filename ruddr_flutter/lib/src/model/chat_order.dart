import 'chat_thread.dart';
import 'thread.dart';

// Where each line of a chat stands (threads.md, *The chat shows its line
// alone*; A544): by what it belongs to, as the chat's transcript has it,
// never by when it came. Its transcript's own lines keep their order, and
// Ruddr's stand among them by their time, each after the lines of its time,
// as the server's pages have them (TranscriptService._merged): the line of a
// thread, whose time is its message's, right under that message. The store's
// copy of a chat's turn and the thread you read both place a line by this.

/// Whether [item] is one of Ruddr's own lines, from the server's records of a
/// decision, a page, an issue, a thread, a routine, an Allow? that went, a stop
/// that's over, or what else became of the agent, and none of the transcript's.
/// One that stands for a line of the transcript, as a usage limit's does, has
/// that line's place in its run, and is as the transcript's.
bool isRuddrs(ThreadItem item) =>
    item.runAt == null &&
    switch (item) {
      DecisionCard() ||
      DecisionLine() ||
      PageCard() ||
      PageLine() ||
      IssueCard() ||
      ThreadLine() ||
      ApprovalLine() ||
      Stopped(kept: true) ||
      RoutineLine() ||
      HouseChange() ||
      Pause() ||
      RunsOnChange() ||
      AgentSwitch() ||
      SubscriptionChange() ||
      NewVersion() ||
      LostConnection() ||
      Compaction(seen: false) => true,
      _ => false,
    };

/// Whether [item] is a message of yours with no line yet, which waits to go
/// in: on its way from this window, kept by the server for its agent, or in
/// its agent's queue, one its agent took among them until its line comes. One
/// that says it wasn't sent waits no more, whichever says it, this window or
/// the server ([YourMessage.notSent]), and stays where it is as the chat goes
/// on under it, but one sent from here behind its agent's turn, which stands
/// at the thread's foot until it goes ([entriesOf]). So does another agent's
/// that the server keeps, as a coordinator's that moves its member to another
/// agent (A525).
bool waitsToGoIn(ThreadItem item) => switch (item) {
  YourMessage(waiting: true) || FromAgent(held: true) => true,
  YourMessage(:final sending?) => sending.behind || !sending.notSent,
  _ => false,
};

/// Whether [item] is a line of the chat's that keeps its place in it: not a
/// message of yours that waits, nor the window's own piece ([isWindows]).
bool standsInChat(ThreadItem item) => !waitsToGoIn(item) && !isWindows(item);

/// Whether [line], one of Ruddr's, stands above [item], a line of the
/// transcript's: one of an earlier time, and of its own time one the agent
/// came by before the message [item] was typed to it ([_readies]). Any other
/// stands after the lines of its time.
bool _above(ThreadItem line, ThreadItem item) =>
    line.at.isBefore(item.at) ||
    _readies(line) &&
        (item is YourMessage || item is FromAgent) &&
        line.at.isAtSameMomentAs(item.at);

/// Whether [line] says what the agent became as a message woke it or moved
/// it, before that message was typed to it: another agent (A458), resumed or
/// started fresh, on what you picked, on a newer version, or on another
/// subscription. A pause, a limit, a lost connection, and a move that failed
/// can come of the message, and stand under it.
bool _readies(ThreadItem line) => switch (line) {
  AgentSwitch() || RunsOnChange() => true,
  Pause(:final resumed) => resumed,
  NewVersion(:final failure) => failure == null,
  SubscriptionChange(
    ranOut: false,
    pinned: null,
    picked: false,
    waitsFor: null,
  ) =>
    true,
  _ => false,
};

/// [items] in their order, and each of [others], in theirs, just before the
/// first of [items] it stands above ([_above]).
List<ThreadItem> merged(List<ThreadItem> items, List<ThreadItem> others) {
  final all = <ThreadItem>[];
  var next = 0;
  for (final item in items) {
    while (next < others.length && _above(others[next], item)) {
      all.add(others[next++]);
    }
    all.add(item);
  }
  return [...all, ...others.skip(next)];
}

/// [items], the oldest first, with [lines] of Ruddr's [merged] in by their
/// time; those of one time in the order they're given.
List<ThreadItem> withLines(List<ThreadItem> items, Iterable<ThreadItem> lines) {
  final byTime = lines.indexed.toList()
    ..sort((a, b) {
      final order = a.$2.at.compareTo(b.$2.at);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return merged(items, [for (final (_, line) in byTime) line]);
}

/// Where [item], new to [items], goes among them: one of Ruddr's by its time,
/// and one of the transcript's after all they hold of it, above any of
/// Ruddr's that is later than it and came ahead of it. What waits at the foot
/// ([waitsToGoIn]) stays under both.
int placeOf(List<ThreadItem> items, ThreadItem item) {
  if (waitsToGoIn(item)) return items.length;
  if (isRuddrs(item)) {
    final later = items.indexWhere(
      (each) => standsInChat(each) && _above(item, each),
    );
    if (later >= 0) return later;
  }
  var at = items.length;
  for (var index = items.length - 1; index >= 0; index--) {
    final each = items[index];
    if (standsInChat(each)) {
      final cameAhead =
          !isRuddrs(item) && isRuddrs(each) && !_above(each, item);
      if (!cameAhead) break;
    }
    at = index;
  }
  return at;
}

/// The times of a chat that [items] hold, the oldest first: from the oldest of
/// them on, or from the chat's start once they reach it, [atStart]. Of a
/// thread that holds a part of the chat away from its foot (A106), up to the
/// last read there, [farEnd] of them, then from its foot's first on: what's
/// between isn't read yet.
class TimesHeld {
  TimesHeld(List<ThreadItem> items, {required this.atStart, int farEnd = 0})
    : _from = items.where(standsInChat).firstOrNull?.at,
      _farTo = farEnd == 0 ? null : items[farEnd - 1].at,
      _footFrom = farEnd == 0
          ? null
          : items.skip(farEnd).where(standsInChat).firstOrNull?.at;

  final bool atStart;
  final DateTime? _from;
  final DateTime? _farTo;
  final DateTime? _footFrom;

  /// Whether they hold any: a turn the thread draws nothing of doesn't,
  /// above which the chat goes on.
  bool get any => atStart || _from != null;

  /// Whether [line], one of Ruddr's, is of a time they hold, so that it has
  /// its place among them; one that isn't comes with its page. What comes
  /// while they hold none is at the chat's foot, as they are.
  bool hold(ThreadItem line) {
    final from = _from;
    if (from == null) return true;
    if (!atStart && line.at.isBefore(from)) return false;
    final farTo = _farTo;
    if (farTo == null || !line.at.isAfter(farTo)) return true;
    final footFrom = _footFrom;
    return footFrom != null && !line.at.isBefore(footFrom);
  }
}

/// The line of [thread] in its chat, as the server's pages have it: at the
/// time of the message it started from, else when it was started.
ThreadLine threadLineOf(ChatThread thread) => ThreadLine(
  id: 'thread:${thread.id.value}',
  at: thread.fromAt ?? thread.openedAt,
  thread: thread.id,
);
