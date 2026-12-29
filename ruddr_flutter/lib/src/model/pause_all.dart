import 'package:flutter/foundation.dart';

import 'chat.dart';

/// What the server tells of Pause all beside its chats' rows, from one that
/// stops each agent at its step (S699, S700, S708; shell.md, *A handbrake,
/// not a button*). An older server tells none of it.
@immutable
final class PauseAllTold {
  const PauseAllTold({
    this.holds,
    this.takes,
    this.stopsBy,
    this.returning = const [],
    this.restartedAt,
    this.resumesAfterRestart,
    this.compactFirst,
  });

  /// The chats Pause all holds (S771), all of them from its pull, before the
  /// first row says so, until they're let go; null from a server that leaves
  /// it to the rows ([Chat.inPauseAll]), and while one starts.
  final List<ChatId>? holds;

  /// The chats Pause all would take, pulled now, never one whose agent has
  /// ended, those on their way back among them; none while it holds any. Null
  /// as [holds] is.
  final List<ChatId>? takes;

  /// While it pauses, when its last agent stops at the latest: new at each
  /// pull, and null once all have stopped; and null for a pause that
  /// compacts first, until Pause now, as nobody can say when that ends.
  final DateTime? stopsBy;

  /// The chats being brought back, those already back too, until all are:
  /// by a Resume all, whichever app pulled it, or after a restart.
  final List<ChatId> returning;

  /// While a restart's [returning] come back, when the machine restarted;
  /// null after a Resume all.
  final DateTime? restartedAt;

  /// Whether the agents it holds resume by themselves once the machine has
  /// restarted; null from a server that can't yet, which has no switch.
  final bool? resumesAfterRestart;

  /// Whether the pause that stands compacts large contexts before their
  /// agents stop (handbrake/p2 C), until it holds none: false with no pause,
  /// and for one pulled by a hold; null from a server that can't, which has
  /// no such switch.
  final bool? compactFirst;

  /// This, once Pause all is pulled, its last agent stopping at the latest
  /// by [stopsBy], or null once all have stopped, compacting first or not.
  PauseAllTold pausing({
    required DateTime? stopsBy,
    bool compactFirst = false,
  }) => PauseAllTold(
    stopsBy: stopsBy,
    resumesAfterRestart: resumesAfterRestart,
    compactFirst: this.compactFirst == null ? null : compactFirst,
  );

  /// This, as [returning] come back, since a restart at [restartedAt] when
  /// one brought them; none once all are.
  PauseAllTold bringing(List<ChatId> returning, {DateTime? restartedAt}) =>
      PauseAllTold(
        returning: returning,
        restartedAt: restartedAt,
        resumesAfterRestart: resumesAfterRestart,
        compactFirst: compactFirst == null ? null : false,
      );

  /// This, naming whom it [holds], and whom it [takes].
  PauseAllTold naming({
    required List<ChatId> holds,
    required List<ChatId> takes,
  }) => PauseAllTold(
    holds: holds,
    takes: takes,
    stopsBy: stopsBy,
    returning: returning,
    restartedAt: restartedAt,
    resumesAfterRestart: resumesAfterRestart,
    compactFirst: compactFirst,
  );

  /// This, its switch turned to [resumes].
  PauseAllTold resumingAfterRestart(bool resumes) => PauseAllTold(
    holds: holds,
    takes: takes,
    stopsBy: stopsBy,
    returning: returning,
    restartedAt: restartedAt,
    resumesAfterRestart: resumes,
    compactFirst: compactFirst,
  );

  @override
  bool operator ==(Object other) =>
      other is PauseAllTold &&
      listEquals(other.holds, holds) &&
      listEquals(other.takes, takes) &&
      other.stopsBy == stopsBy &&
      listEquals(other.returning, returning) &&
      other.restartedAt == restartedAt &&
      other.resumesAfterRestart == resumesAfterRestart &&
      other.compactFirst == compactFirst;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(holds ?? const []),
    Object.hashAll(takes ?? const []),
    stopsBy,
    Object.hashAll(returning),
    restartedAt,
    resumesAfterRestart,
    compactFirst,
  );

  @override
  String toString() =>
      'PauseAllTold(holds: $holds, takes: $takes, stopsBy: $stopsBy, '
      'returning: $returning, '
      'restartedAt: $restartedAt, resumesAfterRestart: $resumesAfterRestart, '
      'compactFirst: $compactFirst)';
}
