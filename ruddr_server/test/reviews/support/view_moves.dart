import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';

import 'state_moves.dart';

/// [view], the one a stream told last, with [move] applied as an app that
/// reads the view's moves applies it (S665; [ReviewViewMove]): the files
/// gone left out, then each file told at its place, in place of the entry
/// of its path or put in there; the commits the same way, by their keys;
/// its scalars as told; its folders, units and pushes where told.
ReviewView movedView(ReviewView view, ReviewViewMove move) {
  List<T> moved<T>(
    List<T> entries,
    List<String> gone,
    List<T> told,
    List<int> at,
    String Function(T entry) keyOf,
  ) {
    final list = [
      for (final entry in entries)
        if (!gone.contains(keyOf(entry))) entry,
    ];
    for (final (index, entry) in told.indexed) {
      final place = at[index];
      if (place < list.length && keyOf(list[place]) == keyOf(entry)) {
        list[place] = entry;
      } else {
        list.insert(place, entry);
      }
    }
    return list;
  }

  return view.copyWith(
    source: move.source,
    url: move.url,
    title: move.title,
    branch: move.branch,
    baseBranch: move.baseBranch,
    base: move.base,
    head: move.head,
    path: move.path,
    wslDistro: move.wslDistro,
    files: moved(
      view.files,
      move.filesGone,
      move.files,
      move.filesAt,
      (file) => file.path,
    ),
    commits: moved(
      view.commits,
      move.commitsGone,
      move.commits,
      move.commitsAt,
      (commit) => commit.key ?? commit.sha,
    ),
    folders: move.folders ?? view.folders,
    units: move.units ?? view.units,
    pushes: move.pushes ?? view.pushes,
  );
}

/// The views and states an app holds of a review from [events], one for
/// each event that told either, as it comes: a snapshot's and a whole
/// head's as told, a state's with the view before it, a move's state
/// applied to the one before ([movedState]), and a moved head's view and
/// state applied to those before ([movedView]).
List<({ReviewView view, ReviewState state})> heldOf(List<ReviewEvent> events) {
  final held = <({ReviewView view, ReviewState state})>[];
  for (final event in events) {
    switch (event) {
      case ReviewEvent(:final view?, :final state?):
        held.add((view: view, state: state));
      case ReviewEvent(:final state?):
        held.add((view: held.last.view, state: state));
      case ReviewEvent(:final viewMove?, :final move?):
        final view = movedView(held.last.view, viewMove);
        held.add((
          view: view,
          state: movedState(held.last.state, move, view: view),
        ));
      case ReviewEvent(:final move?):
        held.add((
          view: held.last.view,
          state: movedState(held.last.state, move),
        ));
      default:
    }
  }
  return held;
}

/// The view and the state an app on A462 holds from [events], in that
/// order: its last view told whole, and its state as its moves give it.
List<Object?> wholeOf(List<ReviewEvent> events) => [
  jsonEncode(events.lastWhere((event) => event.view != null).view),
  standingOf(statesHeld(events).last),
];

/// The view and the state an app that reads the view's moves holds from
/// [events], as [wholeOf] gives them.
List<Object?> movedOf(List<ReviewEvent> events) {
  final (:view, :state) = heldOf(events).last;
  return [jsonEncode(view), standingOf(state)];
}
