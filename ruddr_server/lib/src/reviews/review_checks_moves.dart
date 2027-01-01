import 'dart:convert';

import '../generated/protocol.dart';

/// What moved of a PR's checks from [before], those its review's devices
/// were told last, to [after], of the same commit (S698;
/// [ReviewChecksMove]): each check that's new or reads otherwise, whole,
/// and the ids of those gone, with the counts as they are now. Null where
/// nothing moved, so that no device is told it.
ReviewChecksMove? checksMoveOf(ReviewChecks before, ReviewChecks after) {
  final had = {for (final row in before.rows) row.id: jsonEncode(row.toJson())};
  final has = {for (final row in after.rows) row.id};
  final moved = [
    for (final row in after.rows)
      if (had[row.id] != jsonEncode(row.toJson())) row,
  ];
  final gone = [
    for (final id in had.keys)
      if (!has.contains(id)) id,
  ];
  if (moved.isEmpty && gone.isEmpty) return null;
  return ReviewChecksMove(
    head: after.head,
    checks: after.checks,
    runningChecks: after.runningChecks,
    waitingChecks: after.waitingChecks,
    failedChecks: after.failedChecks,
    cancelledChecks: after.cancelledChecks,
    failingCheck: after.failingCheck,
    moved: moved,
    gone: gone,
  );
}
