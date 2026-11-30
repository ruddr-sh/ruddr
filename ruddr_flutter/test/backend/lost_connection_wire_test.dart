import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

// A lost connection's or capacity's line as the server's wire says it
// (S244, L265; agents.md, *Auto resume*, *In the chat, once*): its cause
// and start, Ruddr's tries, the agent's last words, and once a try got
// through, when and on which try.

/// [item]'s lost connection, as the fields the app keeps.
Object? fieldsOf(ThreadItem? item) => switch (item) {
  LostConnection(
    :final id,
    :final cause,
    :final since,
    :final tries,
    :final words,
    :final wordsAt,
    :final backAt,
    :final backOn,
    :final endedAt,
    :final endedFor,
  ) =>
    (
      id,
      cause,
      since,
      tries,
      words,
      wordsAt,
      backAt,
      backOn,
      endedAt,
      endedFor,
    ),
  _ => item,
};

void main() {
  test(
    "Given the server's line of a connection lost at 03:31, of 5 tries, its agent's last words told at 04:04, "
    'when the app maps it, '
    "then the thread's item is that lost connection, still trying.",
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.lostConnection).copyWith(
          id: 'lost:3',
          lostConnection: wire.LostConnectionLine(
            cause: wire.InterruptionCause.connection,
            since: DateTime.utc(2026, 11, 6, 3, 31),
            tries: 5,
            words: "Can't reach the API server (EAI_AGAIN)",
            wordsAt: DateTime.utc(2026, 11, 6, 4, 4),
          ),
        ),
      );

      expect(fieldsOf(item), (
        'lost:3',
        InterruptionCause.connection,
        DateTime.utc(2026, 11, 6, 3, 31),
        5,
        "Can't reach the API server (EAI_AGAIN)",
        DateTime.utc(2026, 11, 6, 4, 4),
        null,
        null,
        null,
        null,
      ));
    },
  );

  test(
    "Given the server's line of capacity since 03:31, back at 05:49 on the 12th try, "
    'when the app maps it, '
    "then the thread's item is that capacity, ended back on the 12th try.",
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.lostConnection).copyWith(
          id: 'lost:4',
          lostConnection: wire.LostConnectionLine(
            cause: wire.InterruptionCause.capacity,
            since: DateTime.utc(2026, 11, 6, 3, 31),
            tries: 12,
            backAt: DateTime.utc(2026, 11, 6, 5, 49),
            backOn: 12,
            endedAt: DateTime.utc(2026, 11, 6, 5, 49),
            endedFor: wire.LostConnectionEnd.back,
          ),
        ),
      );

      expect(fieldsOf(item), (
        'lost:4',
        InterruptionCause.capacity,
        DateTime.utc(2026, 11, 6, 3, 31),
        12,
        null,
        null,
        DateTime.utc(2026, 11, 6, 5, 49),
        12,
        DateTime.utc(2026, 11, 6, 5, 49),
        LostConnectionEnd.back,
      ));
    },
  );

  test("Given the server's lost connection item with no line, "
      'when the app maps it, '
      'then the thread has no item for it.', () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.lostConnection).copyWith(id: 'lost:5'),
    );

    expect(item, isNull);
  });
}
