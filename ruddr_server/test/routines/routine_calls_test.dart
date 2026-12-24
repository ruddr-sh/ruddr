import 'package:ruddr_server/src/routines/routine_calls.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:serverpod/protocol.dart' show FutureCallEntry;
import 'package:serverpod/serverpod.dart' hide Order;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/routine_world.dart';

/// Serverpod's Future Calls keep the routines' times (S682; routines.md,
/// *Build notes*): one call for each, at its next run, which Serverpod,
/// looking at its table every so often on this PC's clock, tells once.
void main() {
  withServerpod(
    'The routines\' Future Calls',
    (builder, _) {
      late RoutineWorld world;
      late RoutineChat chat;

      // Each test's own calls alone.
      setUp(() async {
        await FutureCallEntry.db.deleteWhere(
          builder.build(),
          where: (t) => t.identifier.like('routine:%'),
        );
      });

      /// The times as `run` has them kept.
      RoutineFutureCalls callsOf(TestSessionBuilder builder) =>
          RoutineFutureCalls(
            builder.build().serverpod,
            withSession: <T>(action) => action(builder.build()),
          );

      /// The times Serverpod holds a call at for the chat's routine.
      Future<List<DateTime>> callsHeld() async => [
        for (final call in await FutureCallEntry.db.find(
          builder.build(),
          where: (t) => t.identifier.like('routine:%'),
        ))
          call.time.toUtc(),
      ];

      group(
        'Given a chat whose agent set a routine for each day at a minute that has just gone by on this PC\'s clock, and no server ran then,',
        () {
          late DateTime gone;

          setUp(() async {
            final now = DateTime.now().toUtc();
            gone = DateTime.utc(
              now.year,
              now.month,
              now.day,
              now.hour,
            ).add(Duration(minutes: now.minute - 1));
            world = await RoutineWorld.start(
              builder,
              now: gone.subtract(const Duration(minutes: 1)),
              times: callsOf(builder),
            );
            RuddrServices.routines = world.routines;
            chat = await world.chat('s682-calls');
            await world.routines.set(
              chat.token,
              'The inbox',
              '${gone.minute} ${gone.hour} * * *',
              'Read the inbox.',
            );
          });

          test(
            'when Serverpod looks at its calls, '
            'then its agent is typed one run, and one call stands, a day on.',
            () async {
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await until(
                () async => (await callsHeld()).length == 1,
                what: 'the call told gone',
              );
              final held = await callsHeld();

              expect(
                [world.runsInto(chat.agentId).length, ...held],
                [1, gone.add(const Duration(days: 1))],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose agent set "The inbox" for each day at 8:00, on a clock of tomorrow at 7:00,',
        () {
          late DateTime tomorrow;

          setUp(() async {
            final now = DateTime.now().toUtc();
            tomorrow = DateTime.utc(now.year, now.month, now.day + 1);
            world = await RoutineWorld.start(
              builder,
              now: tomorrow.add(const Duration(hours: 7)),
              times: callsOf(builder),
            );
            RuddrServices.routines = world.routines;
            chat = await world.chat('s682-held');
            await world.routines.set(
              chat.token,
              'The inbox',
              '0 8 * * *',
              'Read the inbox.',
            );
          });

          test(
            'when its agent sets it for 9:00, '
            'then one call stands, at 9:00.',
            () async {
              await world.routines.set(
                chat.token,
                'The inbox',
                '0 9 * * *',
                'Read the inbox.',
              );
              final held = await callsHeld();

              expect(held, [tomorrow.add(const Duration(hours: 9))]);
            },
          );

          test(
            'when its agent turns it off, '
            'then no call stands.',
            () async {
              await world.routines.turn(chat.token, 'The inbox', on: false);
              final held = await callsHeld();

              expect(held, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
    // Serverpod looks every 5 seconds unless told otherwise.
    configOverride: (config) => config.copyWith(
      futureCall: const FutureCallConfig(
        scanInterval: Duration(milliseconds: 100),
      ),
    ),
  );
}
