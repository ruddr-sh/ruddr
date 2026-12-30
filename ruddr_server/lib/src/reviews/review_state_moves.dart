import 'dart:convert';

import '../generated/protocol.dart';

/// What moved of a review's state from [before], the one a stream told
/// last, to [after] (S626; [ReviewStateMove]): its scalars, the marks and
/// parts that came and went, the rows that moved, and each list that moved,
/// whole. Null where rows can't tell it: [after]'s files or commits, by
/// their keys in their order, aren't [before]'s, as a new read's may not
/// be, and its state goes whole.
ReviewStateMove? stateMoveOf(ReviewState before, ReviewState after) {
  if (!_sameKeys(before.files, after.files) ||
      !_sameKeys(before.commits, after.commits)) {
    return null;
  }
  return headStateMoveOf(before, after);
}

/// What moved of a review's state from [before] to [after] at a new head
/// told by what moved of its view (S665; [ReviewViewMove]): as
/// [stateMoveOf] tells it, its rows by their keys over the view's new
/// ones, each that moved or came whole, those of what went gone with it.
ReviewStateMove headStateMoveOf(ReviewState before, ReviewState after) {
  final wasMarked = before.marked.toSet();
  final isMarked = after.marked.toSet();
  final wereParts = {...?before.parts};
  final areParts = {...?after.parts};
  return ReviewStateMove(
    pageId: after.pageId,
    head: after.head,
    seenHead: after.seenHead,
    seenAt: after.seenAt,
    box: after.box,
    ask: after.ask,
    gitHubSeenAt: after.gitHubSeenAt,
    marked: [
      for (final id in isMarked)
        if (!wasMarked.contains(id)) id,
    ],
    unmarked: [
      for (final id in wasMarked)
        if (!isMarked.contains(id)) id,
    ],
    parts: [
      for (final part in areParts)
        if (!wereParts.contains(part)) part,
    ],
    partsGone: [
      for (final part in wereParts)
        if (!areParts.contains(part)) part,
    ],
    files: _movedRows(before.files, after.files),
    commits: _movedRows(before.commits, after.commits),
    seen: _movedWhole(before.seen, after.seen),
    since: _movedWhole(before.since, after.since),
    notOnGitHub: _movedWhole(before.notOnGitHub, after.notOnGitHub),
    changed: _movedWhole(before.changed, after.changed),
    lines: _movedWhole(before.lines, after.lines),
    resolvedBases: _movedWhole(before.resolvedBases, after.resolvedBases),
  );
}

/// Whether [move] moves nothing of [before]: no mark, part, row or list,
/// and its scalars [before]'s, so that no stream is told it.
bool movesNothing(ReviewState before, ReviewStateMove move) =>
    move.head == before.head &&
    move.seenHead == before.seenHead &&
    move.seenAt == before.seenAt &&
    move.box == before.box &&
    move.ask == before.ask &&
    move.gitHubSeenAt == before.gitHubSeenAt &&
    move.marked.isEmpty &&
    move.unmarked.isEmpty &&
    move.parts.isEmpty &&
    move.partsGone.isEmpty &&
    move.files.isEmpty &&
    move.commits.isEmpty &&
    move.seen == null &&
    move.since == null &&
    move.notOnGitHub == null &&
    move.changed == null &&
    move.lines == null &&
    move.resolvedBases == null;

/// Whether [after]'s rows are [before]'s, by their keys, in their order.
bool _sameKeys(List<ReviewRow> before, List<ReviewRow> after) {
  if (before.length != after.length) return false;
  for (var at = 0; at < before.length; at++) {
    if (before[at].key != after[at].key) return false;
  }
  return true;
}

/// The rows of [after] that moved from [before]'s of their keys, in their
/// order: their group, or how many changes they count or you marked; or
/// that came, as a new head's may (S665).
List<ReviewRow> _movedRows(List<ReviewRow> before, List<ReviewRow> after) {
  final was = {for (final row in before) row.key: row};
  return [
    for (final row in after)
      if (was[row.key] case final old
          when old == null ||
              (old.group, old.changes, old.marked) !=
                  (row.group, row.changes, row.marked))
        row,
  ];
}

/// [after], where it isn't [before]: null where it is. A list a server
/// before it left out reads as none, as the app reads it.
List<T>? _movedWhole<T>(List<T>? before, List<T>? after) =>
    jsonEncode(before ?? const []) == jsonEncode(after ?? const [])
    ? null
    : after ?? <T>[];
