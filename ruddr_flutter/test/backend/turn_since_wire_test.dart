import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';

import '../support/wire_fixtures.dart';

// A chat's row says when its agent went to work on its open turn (S404;
// chat.md, *Its next step*, 4), which its live line counts from, whatever
// hc's word dates.

void main() {
  test(
    "Given Retry fix's row pausing on its open turn since 14:30:54, hc saying it is idle since 14:30:59, "
    'when the app maps it, '
    'then the chat counts its turn from 14:30:54, hc idle since 14:30:59.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: wire.AgentStatusView(
            state: wire.AgentState.idle,
            word: 'idle',
            since: DateTime.utc(2026, 11, 6, 14, 30, 59),
          ),
        ).copyWith(
          pausing: true,
          turnOpen: true,
          turnSince: DateTime.utc(2026, 11, 6, 14, 30, 54),
        ),
      );

      expect(
        (chat.turnSince, chat.since),
        (
          DateTime.utc(2026, 11, 6, 14, 30, 54),
          DateTime.utc(2026, 11, 6, 14, 30, 59),
        ),
      );
    },
  );

  test(
    "Given Retry fix's row from a server that doesn't say when its turn began, "
    'when the app maps it, '
    'then the chat has no count of its own, hc\'s word standing for it.',
    () {
      final chat = chatOf(retryFixRow());

      expect(chat.turnSince, isNull);
    },
  );
}
