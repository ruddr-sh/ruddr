import 'package:ruddr_server/src/said_time.dart';
import 'package:test/test.dart';

/// A time as an agent reads it: a line's has its day as numbers, and a
/// sentence's as words (L721).
void main() {
  group('Given 01:10 on 23 December 2026,', () {
    final at = DateTime(2026, 12, 23, 1, 10);

    test(
      'when a line names it that same day, '
      'then it is the time alone.',
      () {
        final said = timeNamed(at, DateTime(2026, 12, 23, 9));

        expect(said, '01:10');
      },
    );

    test(
      'when a line names it the next day, '
      'then it has its day before it.',
      () {
        final said = timeNamed(at, DateTime(2026, 12, 24, 9));

        expect(said, '2026-12-23 01:10');
      },
    );

    test(
      'when a line that is read on any day names it, '
      'then it has its day before it.',
      () {
        final said = timeNamed(at, null);

        expect(said, '2026-12-23 01:10');
      },
    );

    test(
      'when a sentence names it that same day, '
      'then it is the time alone.',
      () {
        final said = timeInWords(at, now: DateTime(2026, 12, 23, 9));

        expect(said, '01:10');
      },
    );

    test(
      'when a sentence names it the next day, '
      'then it has its day in words.',
      () {
        final said = timeInWords(at, now: DateTime(2026, 12, 24, 9));

        expect(said, '01:10 on 23 December');
      },
    );

    test(
      'when a sentence read on a day nobody knows yet names it, '
      'then it has its day in words (S846).',
      () {
        final said = timeInWords(at, now: null);

        expect(said, '01:10 on 23 December');
      },
    );
  });
}
