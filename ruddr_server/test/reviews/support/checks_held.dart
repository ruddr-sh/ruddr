import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';

/// The checks an app holds of a PR's review from [events] (S698): those
/// told whole last, with what moved since applied, each row in place of
/// its id's, and those gone taken out. Null before any were told.
ReviewChecks? checksHeld(Iterable<ReviewEvent> events) {
  ReviewChecks? held;
  for (final event in events) {
    if (event.checks case final checks?) held = checks;
    if (event.checksMove case final move?) {
      final rows = {for (final row in held!.rows) row.id: row};
      move.gone.forEach(rows.remove);
      for (final row in move.moved) {
        rows[row.id] = row;
      }
      held = ReviewChecks(
        head: move.head,
        checks: move.checks,
        runningChecks: move.runningChecks,
        waitingChecks: move.waitingChecks,
        failedChecks: move.failedChecks,
        cancelledChecks: move.cancelledChecks,
        failingCheck: move.failingCheck,
        rows: rows.values.toList(),
      );
    }
  }
  return held;
}

/// [event] as an app reads it whose models are from before the fields [since]:
/// decoded from what the wire carries, with those under names that its decoder
/// doesn't know, as theirs are to that app's.
ReviewEvent readWithout(Set<String> since, ReviewEvent event) =>
    ReviewEvent.fromJson(
      jsonDecode(
            jsonEncode(event.toJsonForProtocol()),
            reviver: (_, value) => value is Map<String, Object?>
                ? {
                    for (final MapEntry(:key, :value) in value.entries)
                      since.contains(key) ? '${key}AfterIt' : key: value,
                  }
                : value,
          )
          as Map<String, dynamic>,
    );

/// The check named [name] an app holds from [events] ([checksHeld]).
ReviewChecksRow checkIn(Iterable<ReviewEvent> events, String name) =>
    checksHeld(events)!.rows.singleWhere((row) => row.name == name);
