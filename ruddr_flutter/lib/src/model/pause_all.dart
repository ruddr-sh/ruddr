import 'package:flutter/foundation.dart';

import 'chat.dart';

/// What the server tells of Pause all beside its chats' rows, from one that
/// stops each agent at its step (S699, S700; shell.md, *A handbrake, not a
/// button*). An older server tells none of it.
@immutable
final class PauseAllTold {
  const PauseAllTold({
    this.stopsBy,
    this.returning = const [],
    this.restartedAt,
    this.resumesAfterRestart,
  });

  /// While it pauses, when its last agent stops at the latest: new at each
  /// pull, and null once all have stopped.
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

  /// This, once Pause all is pulled, its last agent stopping at the latest
  /// by [stopsBy], or null once all have stopped.
  PauseAllTold pausing({required DateTime? stopsBy}) =>
      PauseAllTold(stopsBy: stopsBy, resumesAfterRestart: resumesAfterRestart);

  /// This, as [returning] come back, since a restart at [restartedAt] when
  /// one brought them; none once all are.
  PauseAllTold bringing(List<ChatId> returning, {DateTime? restartedAt}) =>
      PauseAllTold(
        returning: returning,
        restartedAt: restartedAt,
        resumesAfterRestart: resumesAfterRestart,
      );

  /// This, its switch turned to [resumes].
  PauseAllTold resumingAfterRestart(bool resumes) => PauseAllTold(
    stopsBy: stopsBy,
    returning: returning,
    restartedAt: restartedAt,
    resumesAfterRestart: resumes,
  );

  @override
  bool operator ==(Object other) =>
      other is PauseAllTold &&
      other.stopsBy == stopsBy &&
      listEquals(other.returning, returning) &&
      other.restartedAt == restartedAt &&
      other.resumesAfterRestart == resumesAfterRestart;

  @override
  int get hashCode => Object.hash(
    stopsBy,
    Object.hashAll(returning),
    restartedAt,
    resumesAfterRestart,
  );

  @override
  String toString() =>
      'PauseAllTold(stopsBy: $stopsBy, returning: $returning, '
      'restartedAt: $restartedAt, resumesAfterRestart: $resumesAfterRestart)';
}
