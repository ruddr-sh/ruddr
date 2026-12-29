import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/shell/attention.dart' show stopReasonOf;

import '../support/wire_fixtures.dart';

// A chat's row says since when its agent starts, and how long a start that
// tells nothing is given (S677): what the app counts a start from, and what
// it words its stop by (A487). A server before it says neither, and gave a
// start 20 s.

void main() {
  test("Given Retry fix's row, its agent starting since 14:30:54, "
      'when the app maps it, '
      'then the chat counts its start from 14:30:54.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        startingSince: DateTime.utc(2026, 11, 6, 14, 30, 54),
        startLimitSeconds: 300,
      ),
    );

    expect(chat.startingSince, DateTime.utc(2026, 11, 6, 14, 30, 54));
  });

  test(
    "Given Retry fix's row, its agent called as its start told nothing for 300 s, "
    'when the app maps it, '
    'then its stop reads It wasn\'t ready within 5 min.',
    () {
      final chat = chatOf(
        retryFixRow(
          stopped: wire.AgentStop.noStatus,
        ).copyWith(startLimitSeconds: 300),
      );

      expect(
        stopReasonOf(chat, FakeAgents.claude),
        "It wasn't ready within 5 min",
      );
    },
  );

  test(
    "Given Retry fix's row from a server that doesn't say how long a start is given, its agent called for no status, "
    'when the app maps it, '
    'then its stop reads It wasn\'t ready within 20 s.',
    () {
      final chat = chatOf(retryFixRow(stopped: wire.AgentStop.noStatus));

      expect(
        stopReasonOf(chat, FakeAgents.claude),
        "It wasn't ready within 20 s",
      );
    },
  );
}
