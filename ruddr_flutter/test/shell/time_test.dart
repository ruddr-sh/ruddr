import 'package:ruddr_flutter/src/shell/time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Given a message older than yesterday in the current year, '
      'when the rail asks when its label next changes, '
      'then that wakeup changes the displayed date.', () {
    final at = DateTime(2026, 11, 1);
    final now = DateTime(2026, 11, 6, 23, 59, 50);

    final changes = whenLabelChanges(at, now);

    expect(
      whenLabel(at, changes!, Hours.twentyFour),
      isNot(whenLabel(at, now, Hours.twentyFour)),
    );
  });

  test('Given a message that came 30 seconds ago, '
      'when the rail says when it came, '
      'then it says now.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(
      DateTime(2026, 11, 6, 14, 31, 10),
      now,
      Hours.twentyFour,
    );

    expect(label, 'now');
  });

  test('Given a message that came earlier today, '
      'when the rail says when it came, '
      'then it gives the time on a 24-hour clock.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2026, 11, 6, 9, 5), now, Hours.twentyFour);

    expect(label, '09:05');
  });

  test('Given a message that came yesterday, '
      'when the rail says when it came, '
      'then it says Yesterday.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(
      DateTime(2026, 11, 5, 23, 59),
      now,
      Hours.twentyFour,
    );

    expect(label, 'Yesterday');
  });

  test('Given a message that came earlier this year, '
      'when the rail says when it came, '
      'then it gives the month and day.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(
      DateTime(2026, 11, 4, 18, 40),
      now,
      Hours.twentyFour,
    );

    expect(label, 'Nov 4');
  });

  test('Given a message that came in another year, '
      'when the rail says when it came, '
      'then it gives the year too.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2025, 12, 30, 8), now, Hours.twentyFour);

    expect(label, 'Dec 30, 2025');
  });

  test('Given a message that came 30 seconds ago, '
      'when the rail asks when its label changes, '
      'then it is the end of the message\'s first minute.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = whenLabelChanges(DateTime(2026, 11, 6, 14, 31, 10), now);

    expect(changes, DateTime(2026, 11, 6, 14, 32, 10));
  });

  test('Given a message that came earlier today, '
      'when the rail asks when its label changes, '
      'then it is midnight.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = whenLabelChanges(DateTime(2026, 11, 6, 9, 5), now);

    expect(changes, DateTime(2026, 11, 7));
  });

  test('Given a message that came 30 seconds ago, '
      'when its bubble says when it came, '
      'then it gives the time on a 24-hour clock.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = stampLabel(
      DateTime(2026, 11, 6, 14, 31, 10),
      now,
      Hours.twentyFour,
    );

    expect(label, '14:31');
  });

  test('Given a message that came yesterday, '
      'when its bubble asks when its label changes, '
      'then it is midnight.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2026, 11, 5, 9, 5), now);

    expect(changes, DateTime(2026, 11, 7));
  });

  test('Given a message that came earlier this year, '
      'when its bubble asks when its label changes, '
      'then it is New Year\'s Day, when the date takes the year.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2026, 11, 1, 9, 5), now);

    expect(changes, DateTime(2027));
  });

  test('Given a message that came in another year, '
      'when its bubble asks when its label changes, '
      'then it never does.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2025, 12, 30, 8), now);

    expect(changes, isNull);
  });

  test(
    'Given a thread a quarter hour after midnight, with messages of another year, of yesterday and of earlier this year in that order, '
    'when it asks when its labels change, '
    'then it is the next midnight, as the one of yesterday says alone (A692).',
    () {
      final now = DateTime(2026, 11, 7, 0, 15);
      final yesterdays = DateTime(2026, 11, 6, 23, 50);
      final sent = [
        DateTime(2025, 12, 30, 8),
        yesterdays,
        DateTime(2026, 3, 2),
      ];

      final changes = stampLabelsChange(sent, now);

      expect([
        changes,
        stampLabelChanges(yesterdays, now),
      ], everyElement(DateTime(2026, 11, 8)));
    },
  );

  test(
    'Given a thread with messages of earlier this year and of another year, none since yesterday, '
    'when it asks when its labels change, '
    "then it is New Year's Day, as the one of this year says alone (A692).",
    () {
      final now = DateTime(2026, 11, 7, 0, 15);
      final thisYears = DateTime(2026, 1, 1);
      final sent = [thisYears, DateTime(2025, 12, 31, 23, 59)];

      final changes = stampLabelsChange(sent, now);

      expect([
        changes,
        stampLabelChanges(thisYears, now),
      ], everyElement(DateTime(2027)));
    },
  );

  test(
    "Given a thread's messages of the last year's last days, on the second of January, "
    'when it asks when its labels change, '
    'then none does again, as none says alone (A692).',
    () {
      final now = DateTime(2027, 1, 2, 0, 15);
      final sent = [DateTime(2026, 12, 29, 9), DateTime(2026, 12, 31, 23, 50)];

      final changes = stampLabelsChange(sent, now);

      expect([
        changes,
        for (final at in sent) stampLabelChanges(at, now),
      ], everyElement(isNull));
    },
  );

  test(
    'Given a message from each half hour of the days around the clocks changing in São Paulo, New York and Berlin, '
    'when each is asked for the next change of its label, a day after the clocks changed, '
    'then its label stands until that instant and is another at it (A692).',
    () {
      final changed = [
        DateTime(2018, 2, 18),
        DateTime(2018, 11, 4),
        DateTime(2026, 3, 8),
        DateTime(2026, 3, 29),
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 1),
      ];

      final sent = [
        for (final day in changed)
          for (var half = -96; half < 48; half++)
            (
              at: day.add(Duration(minutes: 30 * half)),
              now: DateTime(day.year, day.month, day.day + 1, 0, 15),
            ),
      ];

      final asked = [
        for (final (:at, :now) in sent)
          (at: at, now: now, next: stampLabelChanges(at, now)!),
      ];

      const second = Duration(seconds: 1);
      String says(DateTime at, DateTime now) =>
          stampLabel(at, now, Hours.twentyFour);
      final wrong = [
        for (final (:at, :now, :next) in asked)
          if (says(at, next.subtract(second)) != says(at, now) ||
              says(at, next) == says(at, now))
            (at: at, now: now, next: next),
      ];
      expect(wrong, isEmpty);
    },
  );

  test('Given an Allow? asked 30 seconds ago, '
      'when Needs you says how long it has waited, '
      'then it says now.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = waitLabel(DateTime(2026, 11, 6, 14, 31, 10), now);

    expect(label, 'now');
  });

  test('Given an Allow? asked six minutes ago, '
      'when Needs you says how long it has waited, '
      'then it says 6 min.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = waitLabel(DateTime(2026, 11, 6, 14, 25, 10), now);

    expect(label, '6 min');
  });

  test('Given an Allow? asked two and a half hours ago, '
      'when Needs you says how long it has waited, '
      'then it says 2 h.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = waitLabel(DateTime(2026, 11, 6, 12, 1, 40), now);

    expect(label, '2 h');
  });

  test('Given an Allow? asked three days ago, '
      'when Needs you says how long it has waited, '
      'then it says 3 d.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = waitLabel(DateTime(2026, 11, 3, 14, 31, 40), now);

    expect(label, '3 d');
  });

  test('Given a span of 20 seconds, '
      'when a line says how long it was, '
      'then it says 1 min.', () {
    final label = spanLabel(const Duration(seconds: 20));

    expect(label, '1 min');
  });

  test('Given an Allow? that has waited 6 minutes and 30 seconds, '
      'when Needs you asks when its label next changes, '
      'then it is at 7 minutes.', () {
    final at = DateTime(2026, 11, 6, 14, 25);

    final changes = waitLabelChanges(at, DateTime(2026, 11, 6, 14, 31, 30));

    expect(changes, DateTime(2026, 11, 6, 14, 32));
  });

  test('Given an Allow? that has waited 2 hours and 10 minutes, '
      'when Needs you asks when its label next changes, '
      'then it is at 3 hours.', () {
    final at = DateTime(2026, 11, 6, 12);

    final changes = waitLabelChanges(at, DateTime(2026, 11, 6, 14, 10));

    expect(changes, DateTime(2026, 11, 6, 15));
  });

  test('Given an Allow? asked a little after now, as another clock had it, '
      'when Needs you asks when its label next changes, '
      'then it is a minute after it was asked.', () {
    final at = DateTime(2026, 11, 6, 14, 31, 50);

    final changes = waitLabelChanges(at, DateTime(2026, 11, 6, 14, 31, 40));

    expect(changes, DateTime(2026, 11, 6, 14, 32, 50));
  });

  test('Given Claude deletes a chat\'s history twelve days from now, '
      'when its thread says so, '
      'then it says from Dec 2, in 12 days.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 2, 9, 40),
      DateTime(2026, 11, 20, 15, 28),
    );

    expect(notice, "Claude deletes this chat's history from Dec 2, in 12 days");
  });

  test('Given Claude deletes a chat\'s history tomorrow, '
      'when its thread says so, '
      'then it says in 1 day.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 2, 9, 40),
      DateTime(2026, 12, 1, 23, 50),
    );

    expect(notice, "Claude deletes this chat's history from Dec 2, in 1 day");
  });

  test('Given Claude deletes a chat\'s history later today, '
      'when its thread says so, '
      'then it says today.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 2, 9, 40),
      DateTime(2026, 12, 2, 0, 10),
    );

    expect(notice, "Claude deletes this chat's history from Dec 2, today");
  });

  test('Given the day Claude deletes a chat\'s history passed three days ago, '
      'when its thread says so, '
      'then it says from that day, at its next start.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 2, 9, 40),
      DateTime(2026, 12, 5, 15, 28),
    );

    expect(
      notice,
      "Claude deletes this chat's history from Dec 2, at its next start",
    );
  });

  test('Given Claude deletes a chat\'s history fifteen days from now, '
      'when its thread asks what to say, '
      'then it says in 15 days.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 5, 9, 40),
      DateTime(2026, 11, 20, 23, 59),
    );

    expect(notice, "Claude deletes this chat's history from Dec 5, in 15 days");
  });

  test('Given Claude deletes a chat\'s history sixteen days from now, '
      'when its thread asks what to say, '
      'then it says nothing yet.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 12, 6, 0, 10),
      DateTime(2026, 11, 20, 23, 59),
    );

    expect(notice, isNull);
  });

  test('Given 15:28 on Nov 20, '
      'when the thread asks when the days are counted again, '
      'then it is at midnight.', () {
    final next = nextMidnight(DateTime(2026, 11, 20, 15, 28));

    expect(next, DateTime(2026, 11, 21));
  });

  test('Given local March 7 with expiry at the same hour on March 8, '
      'when the days to expiry are counted across the spring clock change, '
      'then one calendar day remains.', () {
    final days = daysUntil(
      DateTime(2026, 3, 8, 12).toUtc(),
      DateTime(2026, 3, 7, 12).toUtc(),
    );

    expect(days, 1);
  });

  test('Given local October 31 with expiry at the same hour on November 1, '
      'when the days to expiry are counted across the autumn clock change, '
      'then one calendar day remains.', () {
    final days = daysUntil(
      DateTime(2026, 11, 1, 12).toUtc(),
      DateTime(2026, 10, 31, 12).toUtc(),
    );

    expect(days, 1);
  });

  test('Given two wire timestamps on opposite sides of local midnight, '
      'when the thread names tomorrow’s expiry, '
      'then it uses the local date and says in 1 day.', () {
    final notice = expiryNotice(
      'Claude',
      DateTime(2026, 11, 21, 0, 10).toUtc(),
      DateTime(2026, 11, 20, 23, 50).toUtc(),
    );

    expect(notice, "Claude deletes this chat's history from Nov 21, in 1 day");
  });

  test('Given local midnight at the start of the spring clock-change day, '
      'when the next notice update is scheduled, '
      'then it is at the next local midnight.', () {
    final next = nextMidnight(DateTime(2026, 3, 8).toUtc());

    expect(next, DateTime(2026, 3, 9));
  });

  test('Given a check that took 22.4 seconds, '
      'when its row says how long it took, '
      'then it says 22 s.', () {
    final label = tookLabel(const Duration(seconds: 22, milliseconds: 400));

    expect(label, '22 s');
  });

  test('Given a check that took 6 minutes and 12 seconds, '
      'when its row says how long it took, '
      'then it says 6 min 12 s.', () {
    final label = tookLabel(const Duration(minutes: 6, seconds: 12));

    expect(label, '6 min 12 s');
  });

  test('Given a check that took an hour, 4 minutes and 40 seconds, '
      'when its row says how long it took, '
      'then it says 1 h 4 min.', () {
    final label = tookLabel(const Duration(hours: 1, minutes: 4, seconds: 40));

    expect(label, '1 h 4 min');
  });

  test('Given a check that ended as it began, '
      'when its row says how long it took, '
      'then it says 1 s.', () {
    final label = tookLabel(Duration.zero);

    expect(label, '1 s');
  });

  test('Given a check that began 22 seconds ago, '
      'when its row says how long it has run and when that next changes, '
      'then it says 22 s so far, until a second later.', () {
    final began = DateTime(2026, 11, 6, 14, 31);
    final now = began.add(const Duration(seconds: 22, milliseconds: 300));

    final changes = soFarLabelChanges(began, now);

    expect(
      [soFarLabel(began, now), soFarLabel(began, changes)],
      ['22 s so far', '23 s so far'],
    );
  });

  test('Given a check that began 4 minutes and 10 seconds ago, '
      'when its row says how long it has run and when that next changes, '
      'then it says 4 min so far, until its fifth minute is up.', () {
    final began = DateTime(2026, 11, 6, 14, 31);
    final now = began.add(const Duration(minutes: 4, seconds: 10));

    final changes = soFarLabelChanges(began, now);

    expect(
      [
        soFarLabel(began, now),
        soFarLabel(began, changes.subtract(const Duration(milliseconds: 1))),
        soFarLabel(began, changes),
      ],
      ['4 min so far', '4 min so far', '5 min so far'],
    );
  });

  test(
    'Given a check that began a little after now, as GitHub\'s clock had it, '
    'when its row says how long it has run, '
    'then it says 1 s so far.',
    () {
      final now = DateTime(2026, 11, 6, 14, 31);

      final label = soFarLabel(now.add(const Duration(seconds: 3)), now);

      expect(label, '1 s so far');
    },
  );

  test('Given a note updated this morning, '
      'when Notes says when it was updated, '
      'then it gives the day alone, as for any day this year.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = dayLabel(DateTime(2026, 11, 6, 9, 12), now);

    expect(label, 'Nov 6');
  });

  test('Given a note updated last year, '
      'when Notes says when it was updated, '
      'then it gives the day with its year.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = dayLabel(DateTime(2025, 11, 3, 11, 5), now);

    expect(label, 'Nov 3, 2025');
  });

  test('Given a note updated this year, '
      'when Notes asks when its label next changes, '
      'then that wakeup gives it its year.', () {
    final at = DateTime(2026, 11, 3, 11, 5);
    final now = DateTime(2026, 12, 31, 23, 59, 50);

    final changes = dayLabelChanges(at, now);

    expect(dayLabel(at, changes!), 'Nov 3, 2026');
  });

  group(
    'Given chats archived at 14:21 that day, at 16:10 the day before and 5 days before at 11:00, the clock at 14:31,',
    () {
      final now = DateTime(2026, 11, 6, 14, 31);
      final archived = [
        DateTime(2026, 11, 6, 14, 21),
        DateTime(2026, 11, 5, 16, 10),
        DateTime(2026, 11, 1, 11),
      ];

      test('when their rows say when they were archived, '
          'then they say 10 min, yesterday and 5 d.', () {
        expect(
          [for (final at in archived) archivedLabel(at, now)],
          ['10 min', 'yesterday', '5 d'],
        );
      });

      test('when their bars and the Overview say when they were archived, '
          'then they say 10 min ago, yesterday and 5 days ago.', () {
        expect(
          [for (final at in archived) archivedAgoLabel(at, now)],
          ['10 min ago', 'yesterday', '5 days ago'],
        );
      });
    },
  );

  test(
    'Given commits written 2 hours, 29 days and 30 days before the clock at 14:31 on 6 November, '
    'when their blames say when, '
    'then they say 2 h ago, 29 days ago, then the date.',
    () {
      final now = DateTime(2026, 11, 6, 14, 31);

      expect(
        [
          blameLabel(DateTime(2026, 11, 6, 12, 31), now),
          blameLabel(DateTime(2026, 10, 8, 9), now),
          blameLabel(DateTime(2026, 10, 7, 9), now),
        ],
        ['2 h ago', '29 days ago', 'Oct 7'],
      );
    },
  );

  test("Given a try tomorrow at 09:00, at 14:31, "
      'when its line asks when its time next reads otherwise, '
      'then it is midnight, when its weekday goes.', () {
    final changes = tryLabelChanges(
      DateTime(2026, 11, 7, 9),
      DateTime(2026, 11, 6, 14, 31),
    );

    expect(changes, DateTime(2026, 11, 7));
  });

  test("Given a try today at 19:00, at 14:31, "
      'when its line asks when its time next reads otherwise, '
      'then it never does.', () {
    final changes = tryLabelChanges(
      DateTime(2026, 11, 6, 19),
      DateTime(2026, 11, 6, 14, 31),
    );

    expect(changes, isNull);
  });

  test('Given 60 minutes to a reset, '
      'when the bar says them, '
      'then it reads 1 h (L700).', () {
    final label = shortSpanLabel(60);

    expect(label, '1 h');
  });

  test('Given 130 minutes to a reset, '
      'when the bar says them, '
      'then it reads 2h 10m.', () {
    final label = shortSpanLabel(130);

    expect(label, '2h 10m');
  });

  test('Given two days to a reset, to the hour, '
      'when the bar says them, '
      'then it reads 2 d (L700).', () {
    final label = shortSpanLabel(2 * 24 * 60);

    expect(label, '2 d');
  });

  test("Given a routine's next run later today, "
      'when its row says it, '
      'then it gives the time.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = nextRunLabel(
      DateTime(2026, 11, 6, 18),
      now,
      Hours.twentyFour,
    );

    expect(label, 'today at 18:00');
  });

  test("Given a routine's next run tomorrow, "
      'when its row says it, '
      'then it says tomorrow.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = nextRunLabel(DateTime(2026, 11, 7, 8), now, Hours.twentyFour);

    expect(label, 'tomorrow');
  });

  test("Given a routine's next run in the new year, "
      'when its row says it, '
      'then it gives the date alone (schedules/p2 A).', () {
    final now = DateTime(2026, 12, 27, 10, 16);

    final label = nextRunLabel(DateTime(2027, 1, 3, 10), now, Hours.twentyFour);

    expect(label, 'on 3 January');
  });

  test("Given a routine's next run more than a year away, "
      'when the routine opened says it, '
      'then its date has the year.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = nextRunTimeLabel(
      DateTime(2027, 11, 8, 9),
      now,
      Hours.twentyFour,
    );

    expect(label, '8 November 2027, 09:00');
  });

  test('Given a routine that ran more than a week ago, '
      'when its line says when, '
      'then it gives its date.', () {
    final now = DateTime(2026, 11, 6, 14, 31);

    final label = ranAtLabel(DateTime(2026, 10, 18, 10), now, Hours.twentyFour);

    expect(label, '18 October 10:00');
  });

  group('Given a system set to 12 hours,', () {
    test('when midnight, five past it, noon and 14:05 are said, '
        'then they are 12:00 AM, 12:05 AM, 12:00 PM and 2:05 PM.', () {
      expect(
        [
          hourOfDayLabel(0, 0, Hours.twelve),
          hourOfDayLabel(0, 5, Hours.twelve),
          hourOfDayLabel(12, 0, Hours.twelve),
          hourOfDayLabel(14, 5, Hours.twelve),
        ],
        ['12:00\u00A0AM', '12:05\u00A0AM', '12:00\u00A0PM', '2:05\u00A0PM'],
      );
    });

    test('when a message of 14:31 says when it came, that day at 15:00, '
        'then it says 2:31 PM.', () {
      final label = stampLabel(
        DateTime(2026, 11, 6, 14, 31),
        DateTime(2026, 11, 6, 15),
        Hours.twelve,
      );

      expect(label, '2:31\u00A0PM');
    });

    test("when a routine's next run, today at 18:00, is said, "
        'then it is today at 6:00 PM.', () {
      final label = nextRunLabel(
        DateTime(2026, 11, 6, 18),
        DateTime(2026, 11, 6, 14, 31),
        Hours.twelve,
      );

      expect(label, 'today at 6:00\u00A0PM');
    });

    test(
      'when a build of the evening before, at 20:26, says when it first ran, '
      'then it says Yesterday 8:26 PM.',
      () {
        final label = buildLabel(
          DateTime(2026, 11, 5, 20, 26),
          DateTime(2026, 11, 6, 14, 31),
          Hours.twelve,
        );

        expect(label, 'Yesterday 8:26\u00A0PM');
      },
    );
  });

  test('Given a pull request opened at 9:20, '
      'when its row says its age at 14:31 that day, '
      'then it says 5 h (L719).', () {
    expect(
      ageLabel(DateTime(2026, 12, 20, 9, 20), DateTime(2026, 12, 20, 14, 31)),
      '5 h',
    );
  });

  test('Given a pull request opened this very minute, '
      'when its row says its age, '
      'then it says 1 min, never 0 d (L719).', () {
    expect(
      ageLabel(DateTime(2026, 12, 20, 14, 31), DateTime(2026, 12, 20, 14, 31)),
      '1 min',
    );
  });

  test('Given a reply written at 23:50, '
      'when its row says its age ten minutes past the midnight after, '
      'then it says 1 d.', () {
    expect(
      ageLabel(DateTime(2026, 12, 20, 23, 50), DateTime(2026, 12, 21, 0, 10)),
      '1 d',
    );
  });

  test('Given an issue opened on 21 December 2025, '
      'when its row says its age on 20 December 2026, '
      'then it says 364 d (L719).', () {
    expect(
      ageLabel(DateTime(2025, 12, 21, 9), DateTime(2026, 12, 20, 14)),
      '364 d',
    );
  });

  test('Given an issue opened on 20 December 2025, '
      'when its row says its age on 20 December 2026, '
      'then it says 1 y (L719).', () {
    expect(
      ageLabel(DateTime(2025, 12, 20, 9), DateTime(2026, 12, 20, 14)),
      '1 y',
    );
  });

  test('Given a pull request opened today at 14:20 and one of 9 days ago, '
      'when their ages are read at 14:31:30, '
      'then the first of them changes at 14:32 (L719).', () {
    expect(
      ageLabelsChange([
        DateTime(2026, 12, 11, 9),
        DateTime(2026, 12, 20, 14, 20),
      ], DateTime(2026, 12, 20, 14, 31, 30)),
      DateTime(2026, 12, 20, 14, 32),
    );
  });

  test('Given a pull request opened today at 22:30, '
      'when its age is read at 23:40, '
      'then it changes at midnight, before its second hour (L719).', () {
    expect(
      ageLabelsChange([
        DateTime(2026, 12, 20, 22, 30),
      ], DateTime(2026, 12, 20, 23, 40)),
      DateTime(2026, 12, 21),
    );
  });
}
