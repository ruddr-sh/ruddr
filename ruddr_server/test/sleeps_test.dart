import 'package:ruddr_server/src/machine/libc.dart' show macAwake;
import 'package:ruddr_server/src/sleeps.dart';
import 'package:test/test.dart';

import 'chats/support/fake_clock.dart';

/// The computer's sleeps, as the server tells them from the wall's clock and
/// the one its timers run on, and what fell due in one (S866): on Linux,
/// whose timers stand still asleep, and on a Mac, whose timers run on and go
/// off as it wakes.
void main() {
  // At 23:55, on the clock here.
  final at2355 = DateTime(2026, 12, 27, 23, 55);

  group(
    'Given a Linux computer awake since 23:55, with a timer for 00:20 and one for 09:00,',
    () {
      late SleepingClock clock;
      late List<(String, DateTime)> wentOff;
      late List<Slept> told;

      setUp(() async {
        clock = SleepingClock.linux(at2355);
        wentOff = [];
        told = [];
        clock.sleeps.slept.listen(told.add);
        clock.sleeps
          ..timer(
            const Duration(minutes: 25),
            () => wentOff.add(('00:20', clock.now())),
          )
          ..timer(
            const Duration(hours: 9, minutes: 5),
            () => wentOff.add(('09:00', clock.now())),
          );
      });

      test(
        'when it sleeps from 00:10 to 08:02, '
        'then the timer for 00:20 goes off within a minute of its waking.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          await clock.runsFor(const Duration(minutes: 1));

          expect(wentOff, [('00:20', DateTime(2026, 12, 28, 8, 3))]);
        },
      );

      test(
        'when it sleeps from 00:10 to 08:02 and runs on until 09:00, '
        'then each timer went off once, the one for 09:00 at its time.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          await clock.runsFor(const Duration(minutes: 58));

          expect(wentOff, [
            ('00:20', DateTime(2026, 12, 28, 8, 3)),
            ('09:00', DateTime(2026, 12, 28, 9)),
          ]);
        },
      );

      test(
        'when it sleeps from 00:10 to 08:02, '
        'then that sleep is told once, by how long it was asleep.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          await clock.runsFor(const Duration(minutes: 5));

          expect(told, [
            (
              from: DateTime(2026, 12, 28, 0, 10),
              to: DateTime(2026, 12, 28, 8, 3),
              asleep: const Duration(hours: 7, minutes: 52),
            ),
          ]);
        },
      );

      test(
        'when it sleeps from 00:10 to 08:02, '
        'then its log says so, with the day it fell asleep only where that is another.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          await clock.runsFor(const Duration(minutes: 1));

          expect(clock.logLines, ['the computer slept from 00:10 to 08:03']);
        },
      );

      test(
        'when it sleeps from 00:05 to 00:15, and again from 00:16 to 08:02, '
        'then the timer for 00:20 goes off once, after the second.',
        () async {
          await clock.runsFor(const Duration(minutes: 10));
          await clock.sleepsFor(const Duration(minutes: 10));
          await clock.runsFor(const Duration(minutes: 1));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 46));
          await clock.runsFor(const Duration(minutes: 1));

          expect(
            [wentOff, told.length],
            [
              [('00:20', DateTime(2026, 12, 28, 8, 3))],
              2,
            ],
          );
        },
      );

      test(
        'when it runs on until 00:20 with no sleep, '
        'then the timer for 00:20 goes off at its time, and no sleep is told.',
        () async {
          await clock.runsFor(const Duration(minutes: 25));

          expect(
            [wentOff, told],
            [
              [('00:20', DateTime(2026, 12, 28, 0, 20))],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when somebody sets its clock forward by an hour at 00:00, '
        'then the timer for 00:20, whose time that passed, goes off once.',
        () async {
          await clock.runsFor(const Duration(minutes: 5));
          clock.isSetForward(const Duration(hours: 1));
          await clock.runsFor(const Duration(minutes: 30));

          expect(wentOff, [('00:20', DateTime(2026, 12, 28, 1, 1))]);
        },
      );
    },
  );

  group(
    'Given a Mac awake since 23:55, with a timer for 00:20, one for 00:25 and one for 09:00,',
    () {
      late SleepingClock clock;
      late List<Object> happened;

      setUp(() async {
        clock = SleepingClock.mac(at2355);
        happened = [];
        clock.sleeps.slept.listen((_) => happened.add('slept'));
        clock.sleeps
          ..timer(const Duration(minutes: 25), () => happened.add('00:20'))
          ..timer(const Duration(minutes: 30), () => happened.add('00:25'))
          ..timer(
            const Duration(hours: 9, minutes: 5),
            () => happened.add('09:00'),
          );
      });

      test(
        'when it sleeps from 00:10 to 08:02, '
        'then as it wakes its sleep is told first, and the two timers it slept over go off in their order.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));

          expect(happened, ['slept', '00:20', '00:25']);
        },
      );

      test(
        'when it sleeps from 00:10 to 08:02 and runs on until 09:00, '
        'then each timer went off once.',
        () async {
          await clock.runsFor(const Duration(minutes: 15));
          await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          await clock.runsFor(const Duration(minutes: 58));

          expect(happened, ['slept', '00:20', '00:25', '09:00']);
        },
      );
    },
  );

  test(
    'Given a Mac whose clocks were looked at a moment ago, '
    'when it sleeps for 90 seconds, '
    'then as it wakes that sleep is told, by how long it was asleep.',
    () async {
      final clock = SleepingClock.mac(at2355);
      final told = <Duration>[];
      clock.sleeps.slept.listen((slept) => told.add(slept.asleep));

      await clock.sleepsFor(const Duration(seconds: 90));

      expect(told, [const Duration(seconds: 90)]);
    },
  );

  test(
    'Given a Linux computer whose clocks were looked at a moment ago, '
    'when it sleeps for 90 seconds, '
    'then within a minute of its waking that sleep is told, by how long it was asleep.',
    () async {
      final clock = SleepingClock.linux(at2355);
      final told = <Duration>[];
      clock.sleeps.slept.listen((slept) => told.add(slept.asleep));

      await clock.sleepsFor(const Duration(seconds: 90));
      await clock.runsFor(const Duration(minutes: 1));

      expect(told, [const Duration(seconds: 90)]);
    },
  );

  test(
    'Given a server that looks at the clocks each minute, '
    'when it\'s held for 3 minutes with the computer awake, '
    'then no sleep is told.',
    () {
      var passed = Duration.zero;
      final sleeps = Sleeps(
        now: () => at2355.add(passed),
        awake: () => passed,
        timer: FakeClock(at2355).timer,
      )..watch();

      passed = const Duration(minutes: 3);

      expect(sleeps.look(), isFalse);
    },
  );

  test(
    'Given a Mac, '
    'when its own clock of how long it has been awake is read twice, '
    'then it has been awake a while, and no less at the second read.',
    () {
      final first = macAwake();
      final second = macAwake();

      expect([first > Duration.zero, second >= first], [true, true]);
    },
    testOn: 'mac-os',
  );

  group('Given a timer for 00:20 that was cancelled,', () {
    late SleepingClock clock;
    late bool wentOff;

    setUp(() {
      clock = SleepingClock.linux(at2355);
      wentOff = false;
      clock.sleeps
          .timer(const Duration(minutes: 25), () => wentOff = true)
          .cancel();
    });

    test(
      'when the computer sleeps over its time, '
      'then it never goes off.',
      () async {
        await clock.sleepsFor(const Duration(hours: 8));
        await clock.runsFor(const Duration(minutes: 30));

        expect(wentOff, isFalse);
      },
    );
  });
}
