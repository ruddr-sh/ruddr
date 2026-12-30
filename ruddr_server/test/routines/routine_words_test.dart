import 'package:ruddr_server/src/cron.dart';
import 'package:ruddr_server/src/routines/routine_words.dart';
import 'package:test/test.dart';

/// When a routine runs, in Ruddr's words (S682; routines.md, *Setting
/// one*): its days and its times, as the owner reads them; its next run, as
/// its agent's calls say it; and why a run that starts its chat fresh goes
/// on in the conversation, as its agent reads it (S705).
void main() {
  /// The words of the cron [text].
  String? wordsOf(String text) => wordsOfCron(Cron.parse(text)!);

  test(
    'Given a cron of every day at 8:00, '
    'when it is put in words, '
    'then they are "Every day at 08:00".',
    () {
      expect(wordsOf('0 8 * * *'), 'Every day at 08:00');
    },
  );

  test(
    'Given a cron of every day at 8:00 and 20:00, '
    'when it is put in words, '
    'then they name both times.',
    () {
      expect(wordsOf('0 8,20 * * *'), 'Every day at 08:00 and 20:00');
    },
  );

  test(
    'Given a cron of Monday to Friday at 9:30, '
    'when it is put in words, '
    'then they are "Weekdays at 09:30".',
    () {
      expect(wordsOf('30 9 * * 1-5'), 'Weekdays at 09:30');
    },
  );

  test(
    'Given a cron of Sundays at 10:00, '
    'when it is put in words, '
    'then they are "Sundays at 10:00".',
    () {
      expect(wordsOf('0 10 * * 0'), 'Sundays at 10:00');
    },
  );

  test(
    'Given a cron of Sundays, Mondays and Thursdays at 9:00, '
    'when it is put in words, '
    'then they name the days from Monday on, Sunday last.',
    () {
      expect(
        wordsOf('0 9 * * 0,1,4'),
        'Mondays, Thursdays and Sundays at 09:00',
      );
    },
  );

  test(
    'Given a cron of the 1st of the month at 9:00, '
    'when it is put in words, '
    'then they are "The 1st of each month at 09:00".',
    () {
      expect(wordsOf('0 9 1 * *'), 'The 1st of each month at 09:00');
    },
  );

  test(
    'Given a cron of the 2nd and the 23rd of the month at 9:00, '
    'when it is put in words, '
    'then they name both days.',
    () {
      expect(
        wordsOf('0 9 2,23 * *'),
        'The 2nd and 23rd of each month at 09:00',
      );
    },
  );

  test(
    'Given a cron of every hour, '
    'when it is put in words, '
    'then they are "Every hour".',
    () {
      expect(wordsOf('0 * * * *'), 'Every hour');
    },
  );

  test(
    'Given a cron of every two hours at a quarter past, '
    'when it is put in words, '
    'then they are "Every 2 hours at :15".',
    () {
      expect(wordsOf('15 */2 * * *'), 'Every 2 hours at :15');
    },
  );

  test(
    'Given a cron of every five hours, which a day doesn\'t divide into, '
    'when it is put in words, '
    'then it has none.',
    () {
      expect(wordsOf('0 */5 * * *'), isNull);
    },
  );

  test(
    'Given a cron of the 1st of January alone, '
    'when it is put in words, '
    'then it has none.',
    () {
      expect(wordsOf('0 9 1 1 *'), isNull);
    },
  );

  test(
    'Given a cron naming a day of the month and one of the week, '
    'when it is put in words, '
    'then it has none.',
    () {
      expect(wordsOf('0 9 1 * 1'), isNull);
    },
  );

  group('Given Thursday 24 December 2026 at 9:00,', () {
    final now = DateTime.utc(2026, 12, 24, 9);

    /// The words of the next run [at], of a routine whose words are [words].
    String nextOf(DateTime at, {required String? words}) => nextWords(
      at,
      words: words,
      now: now,
      offsetAt: (_) => Duration.zero,
    );

    test(
      'when the next run of "Sundays at 10:00" is said, '
      'then its date is enough.',
      () {
        final said = nextOf(
          DateTime.utc(2026, 12, 27, 10),
          words: 'Sundays at 10:00',
        );

        expect(said, 'next on 27 December');
      },
    );

    test(
      'when the next run of "Every day at 08:00 and 20:00" is said, '
      'then its time says which of the two.',
      () {
        final said = nextOf(
          DateTime.utc(2026, 12, 24, 20),
          words: 'Every day at 08:00 and 20:00',
        );

        expect(said, 'next on 24 December at 20:00');
      },
    );

    test(
      'when the next run of a routine with no words is said, '
      'then its date and time say it alone.',
      () {
        final said = nextOf(DateTime.utc(2027, 1, 1, 9), words: null);

        expect(said, 'next on 1 January at 09:00');
      },
    );

    test(
      'when a next run over a year away is said, '
      'then it names its year.',
      () {
        final said = nextOf(DateTime.utc(2028, 2, 29, 9), words: null);

        expect(said, 'next on 29 February 2028 at 09:00');
      },
    );
  });

  test(
    'Given an agent that left `npm run dev` and `tail -f app.log` running, '
    'when why its run doesn\'t start fresh is said, '
    'then it names both, and what lets the next one.',
    () {
      expect(
        notFreshWords(['npm run dev', 'tail -f app.log']),
        'You set this routine to start fresh, which would end the 2 commands '
        'you left running, `npm run dev` and `tail -f app.log`, so this run '
        'goes on in the conversation. Stop what you no longer need, and the '
        'next run starts fresh.',
      );
    },
  );

  test(
    'Given a routine\'s words, "Mondays and Thursdays at 09:00, 14:30 and 20:00", '
    'when their days and their times are read apart, '
    'then they are its two days, and three times in minutes after midnight.',
    () {
      final named = timesIn('Mondays and Thursdays at 09:00, 14:30 and 20:00')!;

      expect(
        (named.days, named.times.join(' ')),
        ('Mondays and Thursdays', '540 870 1200'),
      );
    },
  );

  test('Given a routine\'s words, "The 1st of each month at 00:05", '
      'when their days and their time are read apart, '
      'then they are the 1st of each month, and 5 minutes after midnight.', () {
    final named = timesIn('The 1st of each month at 00:05')!;

    expect(
      (named.days, named.times.join(' ')),
      ('The 1st of each month', '5'),
    );
  });

  test('Given a routine\'s words, "Every 2 hours at :15", '
      'when their days and their times are read apart, '
      'then they name none.', () {
    final named = timesIn('Every 2 hours at :15');

    expect(named, isNull);
  });

  test('Given a routine whose cron has no words, '
      'when its days and its times are read apart, '
      'then they name none.', () {
    final named = timesIn(null);

    expect(named, isNull);
  });

  test('Given a routine set for 8:00 every day, '
      'when whether its words name a time of day is asked, '
      'then they do, on the PC\'s clock (L700).', () {
    final names = namesTimesOfDay(Cron.parse('0 8 * * *')!);

    expect(names, isTrue);
  });

  test('Given a routine set for every two hours, '
      'when whether its words name a time of day is asked, '
      'then they name none (L700).', () {
    final names = namesTimesOfDay(Cron.parse('0 */2 * * *')!);

    expect(names, isFalse);
  });

  test(
    'Given an agent that left a command running that nothing names, '
    'when why its run doesn\'t start fresh is said, '
    'then it says a command was left running.',
    () {
      expect(
        notFreshWords([]),
        startsWith(
          'You set this routine to start fresh, which would end the command '
          'you left running, so this run goes on in the conversation.',
        ),
      );
    },
  );

  test(
    'Given an agent with its subagent "Check the parser" at work, '
    'when why its run doesn\'t start fresh is said, '
    'then it calls it a subagent (S977).',
    () {
      expect(
        notFreshWords([], subagents: ['Check the parser']),
        contains(
          'would end the subagent you have at work, `Check the parser`, so',
        ),
      );
    },
  );

  test(
    'Given an agent that left `npm run dev` running and set a wake, '
    'when why its run doesn\'t start fresh is said, '
    'then it names both.',
    () {
      expect(
        notFreshWords(['npm run dev'], wakes: true),
        contains(
          'would end the wake you set and the command you left running, '
          '`npm run dev`, so',
        ),
      );
    },
  );
}
