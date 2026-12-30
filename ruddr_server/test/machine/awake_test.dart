import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/awake_world.dart';

/// When a computer is kept awake for its agents (S892; machine.md, *Awake
/// while your agents work*): by what each does, waits for or goes on at, by
/// your pick, and past a gap between two; and what's said of a sleep.
void main() {
  final evening = DateTime.utc(2026, 12, 28, 21);
  const start = Duration(minutes: 3);

  group('Given a server that started three minutes ago, its agents at rest,', () {
    late AwakeWorld world;

    setUp(() {
      world = AwakeWorld(evening)..passes(start);
    });

    test(
      'when nothing moves, '
      'then the computer isn\'t held.',
      () {
        expect(world.holds, isFalse);
      },
    );

    test(
      'when an agent begins to work, '
      'then the computer is held, for one agent at work.',
      () {
        world.says(1, works: true);

        expect(world.holds, isTrue);
        expect(world.awakeNow.working, 1);
      },
    );

    test(
      'when an agent\'s limit, which it waits for, resets at midnight, three hours on, '
      'then the computer is held, for one that goes on by itself then.',
      () {
        final midnight = DateTime.utc(2026, 12, 29);
        world.says(1, resumes: midnight);

        expect(world.holds, isTrue);
        expect(world.awakeNow.resuming, 1);
        expect(world.awakeNow.resumesAt, midnight);
      },
    );

    test(
      'when an agent\'s limit resets in three days, '
      'then the computer isn\'t held for it until 12 hours before.',
      () {
        world.says(1, resumes: evening.add(const Duration(days: 3)));
        final now = world.holds;
        world.passes(const Duration(days: 2, hours: 11));
        final before = world.holds;
        world.passes(const Duration(hours: 1));

        expect([now, before, world.holds], [false, false, true]);
      },
    );

    test(
      'when an agent that was to go on at 22:00 never did, '
      'then the computer is let go of some minutes after.',
      () {
        world.says(1, resumes: DateTime.utc(2026, 12, 28, 22));
        world.passes(const Duration(minutes: 56));
        final at2159 = world.holds;
        world.passes(const Duration(minutes: 7));

        expect([at2159, world.holds], [true, false]);
      },
    );

    test(
      'when an agent has waited for you for 11 hours, and for 13, '
      'then the computer is held at the first and not at the second.',
      () {
        world.says(1, waits: evening);
        world.passes(const Duration(hours: 11));
        final at11 = (world.holds, world.awakeNow.waiting);
        world.passes(const Duration(hours: 2));

        expect(at11, (true, 1));
        expect(world.holds, isFalse);
      },
    );

    test(
      'when two agents work and a third, at work too, waits for you besides, '
      'then each is counted once, by its work.',
      () {
        world
          ..says(1, works: true)
          ..says(2, works: true)
          ..says(3, works: true, waits: evening);

        expect(
          [
            world.awakeNow.working,
            world.awakeNow.waiting,
            world.awakeNow.resuming,
          ],
          [3, 0, 0],
        );
      },
    );
  });

  group('Given a computer held for one agent at work,', () {
    late AwakeWorld world;

    setUp(() {
      world = AwakeWorld(evening)
        ..passes(start)
        ..says(1, works: true);
    });

    test(
      'when its work ends, and another begins to work a minute after, '
      'then the computer was held all along.',
      () {
        world
          ..says(1)
          ..passes(const Duration(minutes: 1));
        final between = world.holds;
        world.says(2, works: true);

        expect([between, world.holds], [true, true]);
      },
    );

    test(
      'when its work ends, and three minutes pass, '
      'then the computer is let go of.',
      () {
        world
          ..says(1)
          ..passes(const Duration(minutes: 3));

        expect(world.holds, isFalse);
        expect(world.awakeNow.working, 0);
      },
    );

    test(
      'when Pause all pauses it, '
      'then the computer is let go of at once.',
      () {
        world.says(1, paused: true);

        expect(world.holds, isFalse);
      },
    );

    test(
      'when you pick never, '
      'then the computer is let go of at once, and each device is told the pick.',
      () {
        world.run(() => unawaited(world.awake.setPick(AwakePick.never)));

        expect(world.holds, isFalse);
        expect(world.told.last.pick, AwakePick.never);
        expect(world.told.last.working, 1);
      },
    );

    test(
      'when the pick is one this server doesn\'t know, '
      'then it\'s refused, and the computer is held as before.',
      () {
        Object? refused;
        world.run(
          () => unawaited(
            world.awake
                .setPick(AwakePick.unknown)
                .catchError((Object error) => refused = error),
          ),
        );

        expect(
          refused,
          isA<AgentException>().having(
            (it) => it.kind,
            'kind',
            AgentErrorKind.invalid,
          ),
        );
        expect(world.holds, isTrue);
      },
    );
  });

  test(
    'Given a computer to be kept awake always, its agents at rest, '
    'when a day passes, then it\'s held.',
    () {
      final world = AwakeWorld(evening, pick: AwakePick.always)
        ..passes(const Duration(days: 1));

      expect(world.holds, isTrue);
    },
  );

  test(
    'Given a server that just started, what it left at work not back yet, '
    'when a minute passes, then the computer is held meanwhile.',
    () {
      final world = AwakeWorld(evening)..passes(const Duration(minutes: 1));

      expect(world.holds, isTrue);
    },
  );

  group(
    'Given a computer awake since 21:00, with a phone\'s push that never answers,',
    () {
      late AwakeWorld world;
      late List<DateTime> pushed;

      setUp(() {
        pushed = [];
        world = AwakeWorld(
          evening,
          push: (at) {
            pushed.add(at);
            return Completer<void>().future;
          },
        )..passes(start);
      });

      test(
        'when it goes to sleep, '
        'then every app hears so at once, a push says it, and the sleep waits two seconds at most.',
        () {
          final at = world.now();
          var slept = false;
          world.run(() {
            unawaited(world.awake.goesToSleep().then((_) => slept = true));
          });
          final heard = [...world.said];
          final before = slept;
          world.passes(const Duration(seconds: 2));

          expect(heard, [at]);
          expect(pushed, [at]);
          expect([before, slept], [false, true]);
        },
      );

      test(
        'when it goes to sleep, sleeps for eight hours, and its app says that it woke, '
        'then every app hears that it\'s awake, since after that word.',
        () {
          world.run(() => unawaited(world.awake.goesToSleep()));
          final wordAt = world.said.single as DateTime;
          world.sleeps(const Duration(hours: 8));
          world.run(world.awake.wokeUp);

          expect(world.said, [wordAt, 'awake']);
          expect(world.awakeNow.awakeSince.isAfter(wordAt), isTrue);
        },
      );

      test(
        'when it goes to sleep and wakes eight hours on, nothing saying so, '
        'then the server finds it out within a minute.',
        () {
          world.run(() => unawaited(world.awake.goesToSleep()));
          world.sleeps(const Duration(hours: 8));

          expect(world.said.last, 'awake');
          expect(
            world.awakeNow.awakeSince.isAfter(DateTime.utc(2026, 12, 29, 5)),
            isTrue,
          );
        },
      );

      test(
        'when it says that it goes to sleep, and never does, '
        'then a minute after every app hears that it\'s awake.',
        () {
          world.run(() => unawaited(world.awake.goesToSleep()));
          world.passes(const Duration(minutes: 1));

          expect(world.said.last, 'awake');
        },
      );
    },
  );
}
