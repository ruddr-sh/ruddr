import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';

import '../support/wire_fixtures.dart';

// An agent at rest with no process, as the server tells it (S783, A578): its
// row says so beside when it paused, which an app from before reads as Paused.
void main() {
  final pausedAt = DateTime.utc(2026, 11, 6, 15, 10);

  test(
    "Given Retry fix's row at rest with no process, its pausedAt 15:10 beside it for an older app, "
    'when the app maps it, '
    'then the chat is at rest with no process, and not paused.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(agentId: null, pausedAt: pausedAt, asleep: true),
      );

      expect((chat.asleep, chat.paused, chat.pausedAt), (true, false, null));
    },
  );

  test(
    "Given Retry fix's row at rest with no process and starting, its pausedAt 15:10 still beside it, "
    'when the app maps it, '
    'then the chat is resuming, and still not paused.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          agentId: null,
          pausedAt: pausedAt,
          asleep: true,
          resuming: true,
        ),
      );

      expect((chat.resuming, chat.paused), (true, false));
    },
  );

  test(
    "Given Retry fix's row paused at 15:10, from a server that says nothing of one at rest with no process, "
    'when the app maps it, '
    'then the chat is paused since 15:10, as before.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(agentId: null, pausedAt: pausedAt),
      );

      expect(
        (chat.asleep, chat.paused, chat.pausedAt),
        (false, true, pausedAt),
      );
    },
  );
}
