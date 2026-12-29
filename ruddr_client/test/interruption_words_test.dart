import 'package:ruddr_client/interruption_words.dart';
import 'package:test/test.dart';

// What an interruption Ruddr leaves to you says (S146), the same on its stop's
// card and in its call (S834).

/// When Ruddr left it to you.
final until = DateTime.utc(2026, 11, 20, 17);

void main() {
  test(
    'Given Claude, its connection lost for 6 hours, '
    'when its stop is said, '
    'then it is "Lost connection for 6 hours".',
    () {
      final words = gaveUpWords(
        InterruptionCause.connection,
        agent: 'Claude',
        since: until.subtract(const Duration(hours: 6)),
        until: until,
      );

      expect(words, 'Lost connection for 6 hours');
    },
  );

  test(
    'Given Claude at capacity for 50 minutes, '
    'when its stop is said, '
    'then it is "Claude was at capacity for 1 hour".',
    () {
      final words = gaveUpWords(
        InterruptionCause.capacity,
        agent: 'Claude',
        since: until.subtract(const Duration(minutes: 50)),
        until: until,
      );

      expect(words, 'Claude was at capacity for 1 hour');
    },
  );

  test(
    'Given Codex, its login refused, since when not known, '
    'when its stop is said, '
    'then it says why, and that Ruddr had no success in its 6 hours.',
    () {
      final words = gaveUpWords(
        InterruptionCause.login,
        agent: 'Codex',
        since: null,
        until: until,
      );

      expect(words, 'Codex needs you to sign in again · no success in 6 hours');
    },
  );

  test(
    'Given Grok on GPT-6 Luna, which its plan leaves out, '
    'when its stop is said, '
    'then it says so and asks you to pick another model, with no hours.',
    () {
      final words = gaveUpWords(
        InterruptionCause.notInPlan,
        agent: 'Grok',
        model: 'GPT-6 Luna',
        since: until,
        until: until,
      );

      expect(words, "GPT-6 Luna isn't in Grok's plan · pick another model");
    },
  );
}
