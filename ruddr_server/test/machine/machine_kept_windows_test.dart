import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/subscription_limits.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Each of Claude's subscriptions' newest windows, kept as they're read
/// (S315; subscriptions.md, Each subscription's windows): Main's on its own
/// record, the others' on their rows, each with when it was read, and read
/// back by the machine's next start, so Providers and the status bar show
/// what they showed before it until a newer reading, which replaces the
/// kept one; nothing older does, nor one of the same second. Where a new
/// chat starts is decided on Main's account read again, never its kept
/// windows, and a newer reading of its account replaces its kept models'
/// own weeks. Each restart here is a machine started again on a new hc,
/// where no chat runs.
void main() {
  final now = DateTime.utc(2026, 12, 3, 10, 30);
  final mainWeekResets = DateTime.utc(2026, 12, 7, 14);
  final secondWeekResets = DateTime.utc(2026, 12, 9, 8);

  /// [subscription]'s windows: each one's kind, used share and reading.
  List<(UsageWindowKind?, double?, DateTime?)> windowsOf(
    ProviderSubscription subscription,
  ) => [
    for (final window in subscription.windows!)
      (window.kind, window.usedPercent, window.readAt),
  ];

  /// Claude's subscriptions in [machine], as Providers reads them.
  List<ProviderSubscription> claudeIn(Machine machine) => machine.providers!
      .singleWhere((provider) => provider.vendor == AgentKind.claude)
      .subscriptions!;

  /// What Providers and the status bar show of Claude in [machine], but
  /// how many chats run on each subscription.
  Object shownIn(Machine machine) => [
    for (final each in claudeIn(machine))
      each.copyWith(chats: 0).toJson().toString(),
    for (final window in machine.remaining!)
      if (window.vendor == AgentKind.claude) window.toJson().toString(),
  ];

  withServerpod(
    'Each subscription\'s windows, kept',
    (builder, _) {
      group(
        'Given a machine on which Main\'s account read its week 54% used and Fable\'s 20% at 10:20, '
        'and Second\'s one chat labelled its five hours 12% used and its week 30% at 10:25, Providers read, then stopped,',
        () {
          late int second;
          late Object shownBefore;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => now,
            );
            second = (await subscriptions.add(
              'Second',
              'second-token',
              plan: SubscriptionPlan.max,
            )).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 54, resetsAt: mainWeekResets),
                  modelWindow('Fable', used: 20, resetsAt: mainWeekResets),
                ],
                at: () => DateTime.utc(2026, 12, 3, 10, 20),
              ),
              loginPlan: () async => SubscriptionPlan.ultra,
            );
            final chat = await before.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second,
            );
            before.limits(
              chat,
              limitsLabelOf([
                fiveHoursWindow(
                  used: 12,
                  resetsAt: DateTime.utc(2026, 12, 3, 13),
                ),
                weekWindow(used: 30, resetsAt: secondWeekResets),
              ], at: DateTime.utc(2026, 12, 3, 10, 25)),
            );
            await before.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.claude, null) != null &&
                  subscriptions.windowsOf(AgentKind.claude, second)?.at ==
                      DateTime.utc(2026, 12, 3, 10, 25),
              what: 'both subscriptions\' windows kept',
            );
            shownBefore = shownIn(before.machine.machine);
            await before.machine.close();
          });

          group(
            'when a machine starts again with no chat running, Main\'s account answering none,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => now,
                  subscriptions: await keptAgain(builder, now: () => now),
                  accounts: GivenAccounts(at: () => now),
                  loginPlan: () async => SubscriptionPlan.ultra,
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Main\'s windows are its account\'s week, 54% used, and Fable\'s, 20%, read at 10:20.',
                () {
                  final main = claudeIn(machine).first;

                  expect(
                    [windowsOf(main), main.readAt],
                    [
                      [
                        (
                          UsageWindowKind.week,
                          54.0,
                          DateTime.utc(2026, 12, 3, 10, 20),
                        ),
                        (
                          UsageWindowKind.model,
                          20.0,
                          DateTime.utc(2026, 12, 3, 10, 20),
                        ),
                      ],
                      DateTime.utc(2026, 12, 3, 10, 20),
                    ],
                  );
                },
              );

              test(
                'then Second\'s windows are its chat\'s five hours, 12% used, and week, 30%, read at 10:25.',
                () {
                  final row = claudeIn(machine).last;

                  expect(
                    [windowsOf(row), row.readAt],
                    [
                      [
                        (
                          UsageWindowKind.fiveHours,
                          12.0,
                          DateTime.utc(2026, 12, 3, 10, 25),
                        ),
                        (
                          UsageWindowKind.week,
                          30.0,
                          DateTime.utc(2026, 12, 3, 10, 25),
                        ),
                      ],
                      DateTime.utc(2026, 12, 3, 10, 25),
                    ],
                  );
                },
              );

              test(
                'then Providers shows Claude\'s subscriptions, and the status bar its Claude windows, as they showed before the restart.',
                () {
                  expect(shownIn(machine), shownBefore);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine that kept Second\'s week 30% used, read at 10:25 by its chat\'s status line, then stopped, '
        'and a machine started again with no chat running,',
        () {
          late int second;
          late Subscriptions kept;
          late MachineWorld again;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => now,
            );
            second = (await subscriptions.add('Second', 'second-token')).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
            );
            final chat = await before.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second,
            );
            before.limits(
              chat,
              limitsLabelOf([
                weekWindow(used: 30, resetsAt: secondWeekResets),
              ], at: DateTime.utc(2026, 12, 3, 10, 25)),
            );
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.claude, second)?.at ==
                  DateTime.utc(2026, 12, 3, 10, 25),
              what: 'Second\'s windows kept',
            );
            await before.machine.close();
            kept = await keptAgain(builder, now: () => now);
            again = await MachineWorld.start(
              now: () => now,
              subscriptions: kept,
            );
          });

          test(
            'when a chat on Second labels its week 35% used at 10:40, '
            'then Second\'s windows are those, read at 10:40, in Providers and on its record.',
            () async {
              final chat = await again.agent(
                AgentKind.claude,
                chatId: 3,
                subscription: second,
              );
              again.limits(
                chat,
                limitsLabelOf([
                  weekWindow(used: 35, resetsAt: secondWeekResets),
                ], at: DateTime.utc(2026, 12, 3, 10, 40)),
              );
              await until(
                () =>
                    kept.windowsOf(AgentKind.claude, second)?.at ==
                    DateTime.utc(2026, 12, 3, 10, 40),
                what: 'the newer windows kept',
              );
              final record = (await keptAgain(
                builder,
                now: () => now,
              )).windowsOf(AgentKind.claude, second)!;
              final row = claudeIn(again.machine.machine).last;

              expect(
                [
                  windowsOf(row),
                  [
                    for (final window in record.windows)
                      (window.kind, window.usedPercent, window.readAt),
                  ],
                ],
                [
                  [
                    (
                      UsageWindowKind.week,
                      35.0,
                      DateTime.utc(2026, 12, 3, 10, 40),
                    ),
                  ],
                  [
                    (
                      UsageWindowKind.week,
                      35.0,
                      DateTime.utc(2026, 12, 3, 10, 40),
                    ),
                  ],
                ],
              );
            },
          );

          test(
            'when a chat on Second labels its week 20% used at 10:10, older than the kept reading, '
            'then Second\'s windows are still the kept ones, 30% used, read at 10:25.',
            () async {
              final taken = <DateTime>[];
              final reads = again.machine.subscriptionReads.listen(
                (read) => taken.add(read.reading.at),
              );
              addTearDown(reads.cancel);
              final chat = await again.agent(
                AgentKind.claude,
                chatId: 3,
                subscription: second,
              );
              again.limits(
                chat,
                limitsLabelOf([
                  weekWindow(used: 20, resetsAt: secondWeekResets),
                ], at: DateTime.utc(2026, 12, 3, 10, 10)),
              );
              await until(
                () => taken.contains(DateTime.utc(2026, 12, 3, 10, 10)),
                what: 'the older label read',
              );
              await again.machine.readProviders();
              final row = claudeIn(again.machine.machine).last;

              expect(
                [windowsOf(row), row.readAt],
                [
                  [
                    (
                      UsageWindowKind.week,
                      30.0,
                      DateTime.utc(2026, 12, 3, 10, 25),
                    ),
                  ],
                  DateTime.utc(2026, 12, 3, 10, 25),
                ],
              );
            },
          );

          test(
            'when another chat on Second labels its week 28% used at 10:25, the kept reading\'s own second, '
            'then Second\'s windows are still the kept ones, 30% used, read at 10:25.',
            () async {
              final taken = <DateTime>[];
              final reads = again.machine.subscriptionReads.listen(
                (read) => taken.add(read.reading.at),
              );
              addTearDown(reads.cancel);
              final chat = await again.agent(
                AgentKind.claude,
                chatId: 3,
                subscription: second,
              );
              again.limits(
                chat,
                limitsLabelOf([
                  weekWindow(used: 28, resetsAt: secondWeekResets),
                ], at: DateTime.utc(2026, 12, 3, 10, 25)),
              );
              await until(
                () => taken.contains(DateTime.utc(2026, 12, 3, 10, 25)),
                what: 'the same second\'s label read',
              );
              await again.machine.readProviders();
              final row = claudeIn(again.machine.machine).last;

              expect(
                [windowsOf(row), row.readAt],
                [
                  [
                    (
                      UsageWindowKind.week,
                      30.0,
                      DateTime.utc(2026, 12, 3, 10, 25),
                    ),
                  ],
                  DateTime.utc(2026, 12, 3, 10, 25),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a machine that kept Main\'s week 90% used, read by its account at 10:00, and Second with room, then stopped, '
        'and a machine started again at 12:00, whose Main\'s account reads its week all used,',
        () {
          late int second;
          late MachineWorld again;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => now,
            );
            second = (await subscriptions.add('Second', 'second-token')).id!;
            final before = await MachineWorld.start(
              now: () => DateTime.utc(2026, 12, 3, 10),
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 90, resetsAt: mainWeekResets)],
                at: () => DateTime.utc(2026, 12, 3, 10),
              ),
            );
            await before.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.claude, null)?.at ==
                  DateTime.utc(2026, 12, 3, 10),
              what: 'Main\'s windows kept',
            );
            await before.machine.close();
            again = await MachineWorld.start(
              now: () => DateTime.utc(2026, 12, 3, 12),
              subscriptions: await keptAgain(builder, now: () => now),
              accounts: GivenAccounts(
                claude: [weekWindow(used: 100, resetsAt: mainWeekResets)],
                at: () => DateTime.utc(2026, 12, 3, 12),
              ),
            );
          });

          test(
            'when a new chat asks where it starts before Providers opens, '
            'then it starts on Second, Main\'s account read first.',
            () async {
              final startsOn = await again.machine.startsOn(AgentKind.claude);

              expect(startsOn, second);
            },
          );
        },
      );

      group(
        'Given a machine that kept Main\'s week 54% used and Fable\'s 20%, read by its account at 10:20, then stopped,',
        () {
          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => now,
            );
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 54, resetsAt: mainWeekResets),
                  modelWindow('Fable', used: 20, resetsAt: mainWeekResets),
                ],
                at: () => DateTime.utc(2026, 12, 3, 10, 20),
              ),
            );
            await before.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.claude, null)?.at ==
                  DateTime.utc(2026, 12, 3, 10, 20),
              what: 'Main\'s windows kept',
            );
            await before.machine.close();
          });

          test(
            'when a machine started again reads Main\'s account at 10:40, its week 57% used and no model\'s own week, '
            'then Main\'s windows are that week alone, read at 10:40.',
            () async {
              final again = await MachineWorld.start(
                now: () => now,
                subscriptions: await keptAgain(builder, now: () => now),
                accounts: GivenAccounts(
                  claude: [weekWindow(used: 57, resetsAt: mainWeekResets)],
                  at: () => DateTime.utc(2026, 12, 3, 10, 40),
                ),
              );
              await again.machine.readProviders();
              final main = claudeIn(again.machine.machine).first;

              expect(windowsOf(main), [
                (
                  UsageWindowKind.week,
                  57.0,
                  DateTime.utc(2026, 12, 3, 10, 40),
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a machine on which Main\'s chat labelled its week 30% used and Fable\'s 20% at 10:20, '
        'then Main\'s account read its week 45% used and no model\'s own week at 10:30,',
        () {
          final labelledAt = DateTime.utc(2026, 12, 3, 10, 20);
          final accountAt = DateTime.utc(2026, 12, 3, 10, 30);
          final labelled = [
            (
              AgentKind.claude,
              limitsLabelOf([
                weekWindow(used: 30, resetsAt: mainWeekResets),
                modelWindow('Fable', used: 20, resetsAt: mainWeekResets),
              ], at: labelledAt),
            ),
          ];
          late Subscriptions subscriptions;
          late MachineWorld before;

          setUpAll(() async {
            subscriptions = await keptSubscriptions(
              builder,
              now: () => accountAt,
            );
            before = await MachineWorld.start(
              now: () => accountAt,
              labelled: labelled,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 45, resetsAt: mainWeekResets)],
                at: () => accountAt,
              ),
            );
            await before.machine.readProviders();
          });

          group(
            'when it stops once Main\'s windows are kept, and a machine starts again on which the same chat\'s 10:20 label shows again, no account answering,',
            () {
              late ProviderSubscription live;
              late ProviderSubscription restored;

              setUpAll(() async {
                await until(
                  () =>
                      subscriptions.windowsOf(AgentKind.claude, null)?.at ==
                      accountAt,
                  what: 'Main\'s 10:30 windows kept',
                );
                live = claudeIn(before.machine.machine).first;
                await before.machine.close();
                final again = await MachineWorld.start(
                  now: () => accountAt,
                  labelled: labelled,
                  subscriptions: await keptAgain(builder, now: () => accountAt),
                  accounts: GivenAccounts(at: () => accountAt),
                );
                await again.machine.readProviders();
                restored = claudeIn(again.machine.machine).first;
              });

              test(
                'then Main showed its week 45% used alone before the restart, read at 10:30, as its account\'s newer read names no model\'s own week (S403).',
                () {
                  expect(windowsOf(live), [
                    (UsageWindowKind.week, 45.0, accountAt),
                  ]);
                },
              );

              test(
                'then Main shows its week 45% used alone after the restart, read at 10:30, as the older label shown again leaves the kept windows (S403).',
                () {
                  expect(windowsOf(restored), [
                    (UsageWindowKind.week, 45.0, accountAt),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Main on Ultra, its account reading its week 54% used at 10:20, '
        'and Second on Max, whose chat\'s status line read its week all used on Nov 25 at 21:30, resetting Nov 26 at 05:00, held out of its week until Dec 6 at 01:00 by the limit its chat met, then stopped,',
        () {
          late int second;
          late SubscriptionLimits limits;

          setUpAll(() async {
            limits = await keptLimits(builder);
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => now,
            );
            second = (await subscriptions.add(
              'Second',
              'second-token',
              plan: SubscriptionPlan.max,
            )).id!;
            final before = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              limits: limits,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 54, resetsAt: mainWeekResets)],
                at: () => DateTime.utc(2026, 12, 3, 10, 20),
              ),
              loginPlan: () async => SubscriptionPlan.ultra,
            );
            final chat = await before.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second,
            );
            before.limits(
              chat,
              limitsLabelOf([
                weekWindow(
                  used: 100,
                  resetsAt: DateTime.utc(2026, 11, 26, 5),
                ),
              ], at: DateTime.utc(2026, 11, 25, 21, 30)),
            );
            await before.machine.room.ranOut(
              second,
              UsageWindowKind.week,
              DateTime.utc(2026, 12, 6, 1),
              chatId: null,
              at: DateTime.utc(2026, 11, 25, 21, 31),
            );
            await before.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.claude, null) != null &&
                  subscriptions.windowsOf(AgentKind.claude, second) != null,
              what: 'both subscriptions\' windows kept',
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again on Dec 3 at 10:30, no chat running on Second,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => now,
                  subscriptions: await keptAgain(builder, now: () => now),
                  limits: limits,
                  accounts: GivenAccounts(at: () => now),
                  loginPlan: () async => SubscriptionPlan.ultra,
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Second\'s row holds its week again, past its reset, 0% used, read Nov 25 at 21:30, on Max and out of its week until Dec 6 at 01:00.',
                () {
                  // What the app's combined bar folds (combinedOf): a week
                  // read, out, counts its Max part as none, so with Main's
                  // 46% left on Ultra it reads (10 × 46% + 5 × 0) / 15, about
                  // 31%; with no week read, Second stood out of it, and the
                  // bar read Main's 46% alone.
                  final row = claudeIn(machine).last;

                  expect(
                    [windowsOf(row), row.readAt, row.weekOutUntil, row.plan],
                    [
                      [
                        (
                          UsageWindowKind.week,
                          0.0,
                          DateTime.utc(2026, 11, 25, 21, 30),
                        ),
                      ],
                      DateTime.utc(2026, 11, 25, 21, 30),
                      DateTime.utc(2026, 12, 6, 1),
                      SubscriptionPlan.max,
                    ],
                  );
                },
              );

              test(
                'then Main\'s week reads 54% used, 46% left, on Ultra.',
                () {
                  final main = claudeIn(machine).first;

                  expect(
                    [windowsOf(main), main.plan],
                    [
                      [
                        (
                          UsageWindowKind.week,
                          54.0,
                          DateTime.utc(2026, 12, 3, 10, 20),
                        ),
                      ],
                      SubscriptionPlan.ultra,
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
