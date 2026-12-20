import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscription_limits.dart';
import 'package:ruddr_server/src/machine/subscription_room.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// What ran out is kept with the subscription (S219; subscriptions.md, The
/// switch, at the limit; server-reviewer's point 2; the coordinator's
/// ruling on round 3; L239, team/p21 A): each limit a report of its own
/// row, corrected by that row alone, written as it's read and read back by
/// the machine's next start as it is, so a restart decides room as before
/// it, until Ruddr's own read of its account after its limit shows room
/// (S539, round 6's rule). The reports here name no chat, as a deleted
/// chat's report doesn't.
void main() {
  final now = DateTime.utc(2026, 11, 27, 9, 26);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);

  withServerpod(
    'What ran out, kept',
    (builder, _) {
      group(
        'Given a machine that kept Main\'s week out until Nov 30 at 14:00, and Second\'s five hours out with no reset known until 09:41, then stopped,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              null,
              UsageWindowKind.week,
              mainWeekBack,
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 7),
            );
            await before.machine.room.ranOut(
              second,
              null,
              DateTime.utc(2026, 11, 27, 9, 41),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 11),
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again, Main\'s account not read since,',
            () {
              late MachineWorld again;

              setUpAll(() async {
                again = await MachineWorld.start(
                  now: () => now,
                  subscriptions: subscriptions,
                  limits: limits,
                );
                await again.machine.readProviders();
              });

              test(
                'then Main\'s week reads out until Nov 30 at 14:00 (06:26).',
                () {
                  expect(
                    again.machine.room.roomOf(null).weekOutUntil,
                    mainWeekBack,
                  );
                },
              );

              test(
                'then Second reads out, all of it, until 09:41, the hold it was given.',
                () {
                  expect(
                    again.machine.room.roomOf(second).outUntil,
                    DateTime.utc(2026, 11, 27, 9, 41),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine that kept Main\'s week out until Nov 30 at 14:00, as a limit met at 09:07 held it, then stopped,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              null,
              UsageWindowKind.week,
              mainWeekBack,
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 7),
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again, and at 09:26 Main\'s account reads its week 40% used, its figures taken after that limit,',
            () {
              late MachineWorld again;

              setUpAll(() async {
                again = await MachineWorld.start(
                  now: () => now,
                  subscriptions: subscriptions,
                  limits: limits,
                  accounts: GivenAccounts(
                    claude: [weekWindow(used: 40, resetsAt: mainWeekBack)],
                    at: () => now,
                  ),
                );
                await again.machine.readProviders();
              });

              test(
                'then Main\'s week has room, the reset its limit named a forecast that reading ends (S539).',
                () {
                  expect(again.machine.room.roomOf(null).weekOutUntil, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine whose two reports of limits both met at 09:00, their chats since deleted, kept Second\'s five hours out until 13:00 and its week until Nov 29 at 04:00, then stopped,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              second,
              UsageWindowKind.fiveHours,
              DateTime.utc(2026, 11, 27, 13),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9),
            );
            await before.machine.room.ranOut(
              second,
              UsageWindowKind.week,
              DateTime.utc(2026, 11, 29, 4),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9),
            );
            await before.machine.close();
          });

          group('when a machine starts again,', () {
            late Room again;

            setUpAll(() async {
              final restarted = await MachineWorld.start(
                now: () => now,
                subscriptions: subscriptions,
                limits: limits,
              );
              again = restarted.machine.room.roomOf(second);
            });

            test(
              'then Second reads its five hours out until 13:00 and its week until Nov 29 at 04:00, each report kept (server-reviewer\'s probe, S219 round 4).',
              () {
                expect(
                  [again.fiveHoursOutUntil, again.weekOutUntil],
                  [
                    DateTime.utc(2026, 11, 27, 13),
                    DateTime.utc(2026, 11, 29, 4),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a machine whose report of a limit naming no window, met at 09:11, kept Second out, all of it, until 09:41,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;
          late MachineWorld before;
          late LimitReport report;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            report = await before.machine.room.ranOut(
              second,
              null,
              DateTime.utc(2026, 11, 27, 9, 41),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 11),
            );
          });

          group(
            'when that report is corrected to Second\'s five hours, out until 09:30, as its line tells it, then a machine starts again,',
            () {
              late Room corrected;
              late Room again;

              setUpAll(() async {
                await before.machine.room.ranOut(
                  second,
                  UsageWindowKind.fiveHours,
                  DateTime.utc(2026, 11, 27, 9, 30),
                  chatId: null,
                  at: DateTime.utc(2026, 11, 27, 9, 11),
                  report: report,
                );
                corrected = before.machine.room.roomOf(second);
                await before.machine.close();
                final restarted = await MachineWorld.start(
                  now: () => now,
                  subscriptions: subscriptions,
                  limits: limits,
                );
                again = restarted.machine.room.roomOf(second);
              });

              test(
                'then Second reads its five hours out until 09:30, and no hold of all of it.',
                () {
                  expect(
                    [corrected.fiveHoursOutUntil, corrected.outUntil],
                    [DateTime.utc(2026, 11, 27, 9, 30), null],
                  );
                },
              );

              test(
                'then the machine started again reads it so too, the report rewritten in the database.',
                () {
                  expect(
                    [again.fiveHoursOutUntil, again.outUntil],
                    [DateTime.utc(2026, 11, 27, 9, 30), null],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine whose two reports of limits naming no window, met at 09:11 and at 09:12, kept Second out, all of it, until 09:41 and until 09:42,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;
          late MachineWorld before;
          late LimitReport later;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              second,
              null,
              DateTime.utc(2026, 11, 27, 9, 41),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 11),
            );
            later = await before.machine.room.ranOut(
              second,
              null,
              DateTime.utc(2026, 11, 27, 9, 42),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 12),
            );
          });

          group(
            'when the report met at 09:12 is corrected to Second\'s five hours, out until 09:30, then a machine starts again,',
            () {
              late Room corrected;
              late Room again;

              setUpAll(() async {
                await before.machine.room.ranOut(
                  second,
                  UsageWindowKind.fiveHours,
                  DateTime.utc(2026, 11, 27, 9, 30),
                  chatId: null,
                  at: DateTime.utc(2026, 11, 27, 9, 12),
                  report: later,
                );
                corrected = before.machine.room.roomOf(second);
                await before.machine.close();
                final restarted = await MachineWorld.start(
                  now: () => now,
                  subscriptions: subscriptions,
                  limits: limits,
                );
                again = restarted.machine.room.roomOf(second);
              });

              test(
                'then Second reads out, all of it, until 09:41, the other report\'s hold.',
                () {
                  expect(corrected.outUntil, DateTime.utc(2026, 11, 27, 9, 41));
                },
              );

              test('then the machine started again reads it so too.', () {
                expect(again.outUntil, DateTime.utc(2026, 11, 27, 9, 41));
              });
            },
          );
        },
      );

      group(
        'Given a machine whose two reports, met at 09:00 and at 09:01, kept Second\'s five hours out until 13:00,',
        () {
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;
          late MachineWorld before;
          late FakeClock clock;
          late LimitReport later;

          setUpAll(() async {
            clock = FakeClock(DateTime.utc(2026, 11, 27, 9));
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: clock.now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            before = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              second,
              UsageWindowKind.fiveHours,
              DateTime.utc(2026, 11, 27, 13),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9),
            );
            clock.moveTo(DateTime.utc(2026, 11, 27, 9, 1));
            later = await before.machine.room.ranOut(
              second,
              UsageWindowKind.fiveHours,
              DateTime.utc(2026, 11, 27, 13),
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 1),
            );
          });

          group(
            'when the report met at 09:01 is corrected to 11:00, and a machine starts again at 11:01,',
            () {
              late Room corrected;
              late Room again;

              setUpAll(() async {
                await before.machine.room.ranOut(
                  second,
                  UsageWindowKind.fiveHours,
                  DateTime.utc(2026, 11, 27, 11),
                  chatId: null,
                  at: DateTime.utc(2026, 11, 27, 9, 1),
                  report: later,
                );
                clock.moveTo(DateTime.utc(2026, 11, 27, 11, 1));
                corrected = before.machine.room.roomOf(second);
                await before.machine.close();
                final restarted = await MachineWorld.start(
                  now: clock.now,
                  subscriptions: subscriptions,
                  limits: limits,
                );
                again = restarted.machine.room.roomOf(second);
              });

              test(
                'then Second\'s five hours read out until 13:00, the other report\'s.',
                () {
                  expect(
                    corrected.fiveHoursOutUntil,
                    DateTime.utc(2026, 11, 27, 13),
                  );
                },
              );

              test(
                'then the machine started again reads them so too (server-reviewer\'s probe, round 3).',
                () {
                  expect(
                    again.fiveHoursOutUntil,
                    DateTime.utc(2026, 11, 27, 13),
                  );
                },
              );
            },
          );
        },
      );

      group(
        "Given a machine that kept Second's Fable week out until Nov 29 at 12:00, as a Fable chat's limit there met it, then stopped,",
        () {
          final fableBack = DateTime.utc(2026, 11, 29, 12);
          late SubscriptionLimits limits;
          late Subscriptions subscriptions;
          late int second;

          setUpAll(() async {
            limits = await keptLimits(builder);
            subscriptions = await keptSubscriptions(builder, now: () => now);
            second = (await subscriptions.add('Second', 'second-token')).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
            );
            await before.machine.room.ranOut(
              second,
              UsageWindowKind.model,
              fableBack,
              chatId: null,
              at: DateTime.utc(2026, 11, 27, 9, 7),
              model: 'Fable',
            );
            await before.machine.close();
          });

          group('when a machine starts again,', () {
            late MachineWorld again;

            setUpAll(() async {
              again = await MachineWorld.start(
                now: () => now,
                subscriptions: subscriptions,
                limits: limits,
              );
            });

            test(
              "then Second's Fable week reads out for a Fable chat until Nov 29 at 12:00 (S500).",
              () {
                expect(
                  again.machine.room
                      .roomOf(second, model: 'Fable')
                      .modelOutUntil,
                  fableBack,
                );
              },
            );

            test(
              "then Second has room for an Opus chat, Fable's week holding out Fable's chats alone (S500).",
              () {
                expect(
                  again.machine.room.roomOf(second, model: 'Opus').hasRoom,
                  isTrue,
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
