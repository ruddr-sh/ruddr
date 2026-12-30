import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/system.dart' show setHours;

/// A refusal of the server's says it to you in your words, beside the text it
/// has for an agent (S839).
void main() {
  test(
    'Given the server\'s refusal of a pause, with words for you beside an agent\'s, '
    'when the app reads why, '
    'then it has your words.',
    () {
      final refused = RefusedByServer(
        wire.AgentException(
          kind: wire.AgentErrorKind.stopped,
          message: "chat 8 didn't pause: it stands Moving",
          says: "It didn't pause. Try again.",
        ),
      );

      expect(refused.reason, "It didn't pause. Try again.");
    },
  );

  test(
    'Given the server\'s refusal for GitHub\'s limit, which ends at 02:00 by your own clock, '
    'when the app reads why at 01:40 that day, '
    'then your words have that time.',
    () {
      final refused = withClock(
        Clock.fixed(DateTime(2026, 12, 28, 1, 40)),
        () => RefusedByServer(
          wire.AgentException(
            kind: wire.AgentErrorKind.failed,
            message:
                "GitHub can't be read now: GitHub's rate limit holds calls until "
                '2026-12-28T05:00:00.000Z',
            says: "GitHub's limit is reached. Ruddr reads it again at {at}.",
            at: DateTime(2026, 12, 28, 2).toUtc(),
          ),
        ),
      );

      expect(
        refused.reason,
        "GitHub's limit is reached. Ruddr reads it again at 02:00.",
      );
    },
  );

  test(
    'Given the server\'s refusal of a subscription whose week comes back at 00:17 on Wednesday, December 30, by your own clock, '
    'when the app reads why on Monday, December 28, '
    'then your words have that time with its day.',
    () {
      final refused = withClock(
        Clock.fixed(DateTime(2026, 12, 28, 12)),
        () => RefusedByServer(
          wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message: 'Second has no week left until 22:17 on 29 December',
            says: 'Second has no week left until {at}.',
            at: DateTime(2026, 12, 30, 0, 17).toUtc(),
          ),
        ),
      );

      expect(refused.reason, 'Second has no week left until Wed 00:17.');
    },
  );

  test('Given a refusal of a server from before S839, with one text for both, '
      'when the app reads why, '
      'then it has that text, as a sentence.', () {
    final refused = RefusedByServer(
      wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: "'Atlas' is taken",
      ),
    );

    expect(refused.reason, "'Atlas' is taken.");
  });

  test('Given a server from before S839 that refuses a chat it no longer has, '
      'when the app reads why, '
      'then it has that server\'s text, as a sentence.', () {
    final refused = RefusedByServer(
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no chat 8',
      ),
    );

    expect(refused.reason, 'No chat 8.');
  });

  test(
    "Given a message of yours that never went in, kept with why as 'its agent ended', "
    'when the app reads its line, '
    'then why is a sentence.',
    () {
      final item = itemOf(
        wire.ChatItem(
          id: 'held:4',
          kind: wire.ChatItemKind.userText,
          text: 'Fix the parser.',
          truncated: false,
          running: false,
          queued: false,
          at: DateTime(2026, 12, 28, 2),
          notSent: 'its agent ended',
        ),
      );

      expect((item as YourMessage?)?.notSent, 'Its agent ended.');
    },
  );

  test(
    'Given the server\'s refusal for GitHub\'s limit, which ends at 14:00 by your own clock, on a system set to 12 hours, '
    'when the app reads why at 13:40 that day, '
    'then your words have that time as 2:00 PM.',
    () {
      setHours(Hours.twelve);

      final refused = withClock(
        Clock.fixed(DateTime(2026, 12, 28, 13, 40)),
        () => RefusedByServer(
          wire.AgentException(
            kind: wire.AgentErrorKind.failed,
            message: "GitHub can't be read now",
            says: "GitHub's limit is reached. Ruddr reads it again at {at}.",
            at: DateTime(2026, 12, 28, 14).toUtc(),
          ),
        ),
      );

      expect(
        refused.reason,
        "GitHub's limit is reached. Ruddr reads it again at 2:00\u00A0PM.",
      );
    },
  );
}
