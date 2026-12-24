import 'package:ruddr_server/src/cron.dart';
import 'package:test/test.dart';

/// When a cron comes next on a clock (S682): the one reading a loop's next
/// firing (goals.md) and a routine's next run (routines.md) share. Summer
/// time keeps each of its times once.
void main() {
  /// Berlin's offset from UTC in 2026 and 2027: an hour, and two between
  /// the last Sundays of March and October, 01:00 UTC.
  Duration berlin(DateTime at) {
    final summers = [
      (DateTime.utc(2026, 3, 29, 1), DateTime.utc(2026, 10, 25, 1)),
      (DateTime.utc(2027, 3, 28, 1), DateTime.utc(2027, 10, 31, 1)),
    ];
    final summer = summers.any(
      (it) => !at.isBefore(it.$1) && at.isBefore(it.$2),
    );
    return Duration(hours: summer ? 2 : 1);
  }

  Duration utc(DateTime at) => Duration.zero;

  /// The first [count] times [cron] comes after [after], each looked for
  /// from the one before it, as a routine's are.
  List<DateTime?> timesOf(
    String cron,
    DateTime after, {
    required int count,
    required Duration Function(DateTime at) offsetAt,
  }) {
    final read = Cron.parse(cron)!;
    final times = <DateTime?>[];
    DateTime? at = after;
    for (var i = 0; i < count && at != null; i++) {
      times.add(at = read.next(after: at, offsetAt: offsetAt));
    }
    return times;
  }

  test(
    'Given a cron of Sundays at 10:00, '
    'when its next time is looked for on Thursday 24 December, '
    'then it is that Sunday, the 27th, at 10:00.',
    () {
      final next = Cron.parse(
        '0 10 * * 0',
      )!.next(after: DateTime.utc(2026, 12, 24, 9), offsetAt: utc);

      expect(next, DateTime.utc(2026, 12, 27, 10));
    },
  );

  test(
    'Given a cron of Sundays at 10:00, '
    'when its next time is looked for as one comes, that Sunday at 10:00, '
    'then it is the next Sunday\'s.',
    () {
      final next = Cron.parse(
        '0 10 * * 0',
      )!.next(after: DateTime.utc(2026, 12, 27, 10), offsetAt: utc);

      expect(next, DateTime.utc(2027, 1, 3, 10));
    },
  );

  test(
    'Given a cron whose Sunday is written 7, '
    'when its next time is looked for on Thursday 24 December, '
    'then it is that Sunday, as for 0.',
    () {
      final next = Cron.parse(
        '0 10 * * 7',
      )!.next(after: DateTime.utc(2026, 12, 24, 9), offsetAt: utc);

      expect(next, DateTime.utc(2026, 12, 27, 10));
    },
  );

  test(
    'Given a cron of Sundays at 10:00 on a clock an hour ahead of UTC, '
    'when its next time is looked for on Thursday 24 December, '
    'then it is that Sunday at 9:00 UTC.',
    () {
      final next = Cron.parse(
        '0 10 * * 0',
      )!.next(after: DateTime.utc(2026, 12, 24, 9), offsetAt: berlin);

      expect(next, DateTime.utc(2026, 12, 27, 9));
    },
  );

  test(
    'Given a cron naming both the 1st of the month and Mondays, '
    'when its next times are looked for from Tuesday 29 December, '
    'then each day either names comes, the 1st and then Monday the 4th.',
    () {
      final times = timesOf(
        '0 9 1 * 1',
        DateTime.utc(2026, 12, 29),
        count: 2,
        offsetAt: utc,
      );

      expect(times, [DateTime.utc(2027, 1, 1, 9), DateTime.utc(2027, 1, 4, 9)]);
    },
  );

  test(
    'Given a cron of the 29th of February, '
    'when its next time is looked for in December 2026, '
    'then it is the next leap year\'s, 2028.',
    () {
      final next = Cron.parse(
        '0 9 29 2 *',
      )!.next(after: DateTime.utc(2026, 12, 24), offsetAt: utc);

      expect(next, DateTime.utc(2028, 2, 29, 9));
    },
  );

  test(
    'Given a cron of the 31st of February, '
    'when its next time is looked for, '
    'then there is none.',
    () {
      final next = Cron.parse(
        '0 9 31 2 *',
      )!.next(after: DateTime.utc(2026, 12, 24), offsetAt: utc);

      expect(next, isNull);
    },
  );

  group('Given the night Berlin\'s clock goes from 02:00 to 03:00,', () {
    final evening = DateTime.utc(2027, 3, 27, 20);

    test(
      'when the next two times of a cron of 02:30 each day are looked for, '
      'then the hour skipped comes once, at 03:30, and the next day\'s at 02:30.',
      () {
        final times = timesOf(
          '30 2 * * *',
          evening,
          count: 2,
          offsetAt: berlin,
        );

        expect(times, [
          DateTime.utc(2027, 3, 28, 1, 30),
          DateTime.utc(2027, 3, 29, 0, 30),
        ]);
      },
    );

    test(
      'when the next two times of a cron of 10:00 each day are looked for, '
      'then both are 10:00 there, an hour earlier by UTC.',
      () {
        final times = timesOf(
          '0 10 * * *',
          DateTime.utc(2027, 3, 26, 20),
          count: 2,
          offsetAt: berlin,
        );

        expect(times, [
          DateTime.utc(2027, 3, 27, 9),
          DateTime.utc(2027, 3, 28, 8),
        ]);
      },
    );
  });

  group('Given the night Berlin\'s clock goes from 03:00 back to 02:00,', () {
    test(
      'when the next two times of a cron of 02:30 each day are looked for, '
      'then the time shown twice comes the first time alone.',
      () {
        final times = timesOf(
          '30 2 * * *',
          DateTime.utc(2026, 10, 24, 20),
          count: 2,
          offsetAt: berlin,
        );

        expect(times, [
          DateTime.utc(2026, 10, 25, 0, 30),
          DateTime.utc(2026, 10, 26, 1, 30),
        ]);
      },
    );

    test(
      'when the next three times of a cron of every hour are looked for, '
      'then each hour comes, both that show 02:00 among them.',
      () {
        final times = timesOf(
          '0 * * * *',
          DateTime.utc(2026, 10, 24, 23, 30),
          count: 3,
          offsetAt: berlin,
        );

        expect(times, [
          DateTime.utc(2026, 10, 25),
          DateTime.utc(2026, 10, 25, 1),
          DateTime.utc(2026, 10, 25, 2),
        ]);
      },
    );
  });

  test(
    'Given a cron of six fields, '
    'when it is read, '
    'then it is none.',
    () {
      expect(Cron.parse('0 0 10 * * 0'), isNull);
    },
  );

  test(
    'Given a cron whose hour is 25, '
    'when it is read, '
    'then it is none.',
    () {
      expect(Cron.parse('0 25 * * *'), isNull);
    },
  );

  test(
    'Given a cron with a step of 0, '
    'when it is read, '
    'then it is none.',
    () {
      expect(Cron.parse('0 */0 * * *'), isNull);
    },
  );

  test(
    'Given a cron with a word for its day, '
    'when it is read, '
    'then it is none.',
    () {
      expect(Cron.parse('0 10 * * SUN'), isNull);
    },
  );
}
