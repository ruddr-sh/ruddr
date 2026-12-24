import 'package:ruddr_server/src/generated/protocol.dart';

/// [state], the one a stream told last, with [move] applied as an app that
/// reads moves applies it (S626; [ReviewStateMove]): marks and parts as
/// sets, each row in place of its key's, a list that's null kept.
ReviewState movedState(ReviewState state, ReviewStateMove move) {
  Map<String, ReviewRow> byKey(List<ReviewRow> rows) => {
    for (final row in rows) row.key: row,
  };
  final files = byKey(move.files);
  final commits = byKey(move.commits);
  return state.copyWith(
    head: move.head,
    seenHead: move.seenHead,
    seenAt: move.seenAt,
    box: move.box,
    ask: move.ask,
    marked: [
      for (final id in state.marked)
        if (!move.unmarked.contains(id)) id,
      ...move.marked,
    ],
    parts: [
      for (final part in state.parts ?? const <String>[])
        if (!move.partsGone.contains(part)) part,
      ...move.parts,
    ],
    files: [for (final row in state.files) files[row.key] ?? row],
    commits: [for (final row in state.commits) commits[row.key] ?? row],
    seen: move.seen ?? state.seen,
    since: move.since ?? state.since,
    changed: move.changed ?? state.changed,
    lines: move.lines ?? state.lines,
    resolvedBases: move.resolvedBases ?? state.resolvedBases,
  );
}

/// The states an app holds of a review from [events], one for each event
/// that told it, as it comes: a snapshot's, a new head's and a whole
/// state's as told, a move's applied to the one before ([movedState]).
List<ReviewState> statesHeld(List<ReviewEvent> events) {
  final held = <ReviewState>[];
  for (final event in events) {
    if (event.state case final state?) {
      held.add(state);
    } else if (event.move case final move?) {
      held.add(movedState(held.last, move));
    }
  }
  return held;
}

/// [state] as an app holds it, its marks and parts as sets, sorted, so
/// that two of the same standing compare equal.
Map<String, Object?> standingOf(ReviewState state) => {
  ...state.toJson(),
  'marked': [...state.marked]..sort(),
  'parts': [...?state.parts]..sort(),
};
