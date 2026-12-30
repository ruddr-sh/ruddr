import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/unit_world.dart';

/// `ruddr wake at` over a sleep of the computer's (S866; team.md, The wakes):
/// a wake whose time came asleep comes as the computer wakes, once, and says
/// when it was due, on Linux, whose timers stand still asleep, and on a Mac.
void main() {
  // At 00:05 on 2 December 2026.
  final at0005 = DateTime.utc(2026, 12, 2, 0, 5);

  withServerpod(
    'A wake at a time',
    (builder, _) {
      /// The line of the wake a member asks for at [time], on [clock]'s
      /// computer, once [meanwhile] is over (mechanics only).
      Future<String?> lineOf(
        String time,
        SleepingClock clock,
        Future<void> Function() meanwhile,
      ) async {
        clock.isTheServers();
        final world = await UnitWorld.start(
          builder,
          team: quietTeam,
          now: clock.now,
        );
        final coordinator = await world.coordinator();
        final implementer = await world.member(
          coordinator,
          'implementer',
          name: 'server-implementer',
        );
        final asked = await world.wakes.at(implementer.token, time);
        final id = int.parse(asked.substring(1, asked.indexOf(' ')));
        Future<WakeAsk> kept() async =>
            (await WakeAsk.db.findById(builder.build(), id))!;
        await meanwhile();
        await until(
          () async => (await kept()).firedAt != null,
          what: 'its wake',
        );
        return (await kept()).line?.replaceFirst('wake w$id · ', '');
      }

      test(
        'Given a member on Linux that asks at 00:05 to be woken at 00:25, '
        'when the computer sleeps from 00:10 to 08:02, '
        'then its wake comes within a minute of that, and says when it was due (S866).',
        () async {
          final clock = SleepingClock.linux(at0005);

          final line = await lineOf('00:25', clock, () async {
            await clock.runsFor(const Duration(minutes: 5));
            await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
            await clock.runsFor(const Duration(minutes: 1));
          });

          expect(line, 'it was due at 00:25, it\'s 08:03 now');
        },
      );

      test(
        'Given a member on a Mac that asks at 00:05 to be woken at 00:25, '
        'when the computer sleeps from 00:10 to 08:02, '
        'then its wake comes as the computer wakes, and says when it was due (S866).',
        () async {
          final clock = SleepingClock.mac(at0005);

          final line = await lineOf('00:25', clock, () async {
            await clock.runsFor(const Duration(minutes: 5));
            await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
          });

          expect(line, 'it was due at 00:25, it\'s 08:02 now');
        },
      );

      test(
        'Given a member on Linux that asks at 00:05 to be woken at 00:25, '
        'when the computer runs on until then, '
        'then its wake says it\'s 00:25, and no more.',
        () async {
          final clock = SleepingClock.linux(at0005);

          final line = await lineOf(
            '00:25',
            clock,
            () => clock.runsFor(const Duration(minutes: 20)),
          );

          expect(line, 'it\'s 00:25');
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
