import 'package:ruddr_server/src/said_duration.dart';
import 'package:test/test.dart';

/// A stretch as an agent reads it: short in a line, and in words in a
/// sentence (L721).
void main() {
  group('Given a run that took 1 hour, 24 minutes and 12 seconds,', () {
    const took = Duration(hours: 1, minutes: 24, seconds: 12);

    test(
      'when a line says it, '
      'then it is its hours and minutes.',
      () {
        final said = saidDuration(took);

        expect(said, '1h 24m');
      },
    );

    test(
      'when a sentence says it, '
      'then it is its minutes in words.',
      () {
        final said = limitWords(took);

        expect(said, '84 minutes');
      },
    );
  });

  test(
    'Given a stall of 2 hours, '
    'when a line says it, '
    'then it is its hours alone.',
    () {
      final said = saidDuration(const Duration(hours: 2));

      expect(said, '2h');
    },
  );

  test(
    'Given a call that took 3 minutes and 12 seconds, '
    'when a line says it, '
    'then it is its minutes and seconds.',
    () {
      final said = saidDuration(const Duration(minutes: 3, seconds: 12));

      expect(said, '3m 12s');
    },
  );

  group('Given a wait of 200 milliseconds,', () {
    const wait = Duration(milliseconds: 200);

    test(
      'when a line says it, '
      'then it is its milliseconds.',
      () {
        final said = saidDuration(wait);

        expect(said, '200ms');
      },
    );

    test(
      'when a sentence says it, '
      'then it is its milliseconds, apart from their unit.',
      () {
        final said = limitWords(wait);

        expect(said, '200 ms');
      },
    );
  });
}
