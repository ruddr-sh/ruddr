import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';

/// Follows [work], a project's work as `reviews.work` streams it, until the
/// test or group ends, and waits for its reading to end (S159): its
/// snapshot, the rows read again behind it, then `read`.
Future<List<WorkEvent>> followingWork(Stream<WorkEvent> work) async {
  final events = <WorkEvent>[];
  final subscription = work.listen(events.add);
  addTearDown(subscription.cancel);
  await until(
    () => events.any((event) => event.kind == WorkEventKind.read),
    within: const Duration(seconds: 30),
  );
  return events;
}

/// The rows [events] hold, by their keys: the snapshot's, then each that
/// changed, came or went.
Map<String, WorkRow> rowsHeld(Iterable<WorkEvent> events) {
  final rows = <String, WorkRow>{};
  for (final event in events) {
    switch (event) {
      case WorkEvent(kind: WorkEventKind.snapshot, rows: final snapshot?):
        rows
          ..clear()
          ..addAll({for (final row in snapshot) row.key: row});
      case WorkEvent(kind: WorkEventKind.changed, row: final row?):
        rows[row.key] = row;
      case WorkEvent(kind: WorkEventKind.removed, key: final key?):
        rows.remove(key);
      default:
    }
  }
  return rows;
}
