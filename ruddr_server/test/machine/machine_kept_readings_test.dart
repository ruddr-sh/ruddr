import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Every agent's last reading, kept across a restart (S381; other-agents.md,
/// Every agent's last reading, kept across a restart (S381; other-agents.md,
/// Kept across a restart), as Claude's is (S315): Codex's, Grok's and
/// Antigravity's Main windows, kept as they're read, with when, and read
/// back by the machine's next start, so Providers shows them with their age
/// until a newer reading replaces them. An agent never read still has no
/// reading. Each restart here is a machine started again on a new hc, where
/// no chat runs. Nothing is rolled back between tests: a machine's keep can
/// land while a then runs, and the next start reads it.
void main() {
  final readAt = DateTime.utc(2026, 12, 7, 10, 20);
  final resetsAt = DateTime.utc(2026, 12, 9, 8);

  /// [vendor]'s row in Providers in [machine]: each of its windows' kind
  /// and used share, then when it was read; null for no row, as for an
  /// agent with no reading.
  List<Object?>? shownOf(Machine machine, AgentKind vendor) {
    final rows = machine.providers!.where((row) => row.vendor == vendor);
    if (rows.isEmpty) return null;
    final windows = machine.remaining!.where(
      (window) => window.vendor == vendor,
    );
    return [
      [for (final window in windows) (window.kind, window.usedPercent)],
      rows.single.readAt,
    ];
  }

  withServerpod(
    'Every agent\'s last reading, kept',
    (builder, _) {
      group(
        'Given a machine on which Codex\'s account read its five hours 40% used, with 2 resets, the first expiring on December 10 at 18:00, '
        'and Grok\'s its month 25%, and Antigravity\'s its week 60%, each at 10:20, '
        'and Providers read, then stopped,',
        () {
          final expires = DateTime.utc(2026, 12, 10, 18);

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final before = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                codex: [fiveHoursWindow(used: 40, resetsAt: resetsAt)],
                codexResets: 2,
                codexResetExpiresAt: expires,
                grok: [monthWindow(used: 25, resetsAt: resetsAt)],
                antigravity: [weekWindow(used: 60, resetsAt: resetsAt)],
                at: () => readAt,
              ),
            );
            await before.machine.readProviders();
            await until(
              () => [
                AgentKind.codex,
                AgentKind.grok,
                AgentKind.antigravity,
              ].every((kind) => subscriptions.windowsOf(kind, null) != null),
              what: 'the three readings kept',
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again with no chat running, no account answering,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => readAt,
                  subscriptions: await keptAgain(builder, now: () => readAt),
                  accounts: GivenAccounts(at: () => readAt),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Codex shows its five hours 40% used, read at 10:20.',
                () {
                  expect(shownOf(machine, AgentKind.codex), [
                    [(UsageWindowKind.fiveHours, 40.0)],
                    readAt,
                  ]);
                },
              );

              test(
                'then Codex shows its 2 resets, the first expiring on December 10 at 18:00.',
                () {
                  final codex = machine.providers!.singleWhere(
                    (row) => row.vendor == AgentKind.codex,
                  );

                  expect(
                    (codex.resetsLeft, codex.firstResetExpiresAt),
                    (2, expires),
                  );
                },
              );

              test('then Grok shows its month 25% used, read at 10:20.', () {
                expect(shownOf(machine, AgentKind.grok), [
                  [(UsageWindowKind.unknown, 25.0)],
                  readAt,
                ]);
              });

              test(
                'then Antigravity shows its week 60% used, read at 10:20.',
                () {
                  expect(shownOf(machine, AgentKind.antigravity), [
                    [(UsageWindowKind.week, 60.0)],
                    readAt,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Grok\'s account read its month 25% used at 10:20, '
        'and Providers read, then stopped,',
        () {
          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final before = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                grok: [monthWindow(used: 25, resetsAt: resetsAt)],
                at: () => readAt,
              ),
            );
            await before.machine.readProviders();
            await until(
              () => subscriptions.windowsOf(AgentKind.grok, null) != null,
              what: 'Grok\'s reading kept',
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again with no chat running, and Grok\'s account reads its month 30% used at 10:40,',
            () {
              final newer = DateTime.utc(2026, 12, 7, 10, 40);
              late MachineWorld again;
              late Subscriptions kept;
              late Machine machine;

              setUpAll(() async {
                kept = await keptAgain(builder, now: () => newer);
                again = await MachineWorld.start(
                  now: () => newer,
                  subscriptions: kept,
                  accounts: GivenAccounts(
                    grok: [monthWindow(used: 30, resetsAt: resetsAt)],
                    at: () => newer,
                  ),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Grok shows the newer reading, its month 30% used, read at 10:40.',
                () {
                  expect(shownOf(machine, AgentKind.grok), [
                    [(UsageWindowKind.unknown, 30.0)],
                    newer,
                  ]);
                },
              );

              group(
                'and once it kept it, it stops, and a third starts with no chat running, no account answering,',
                () {
                  late Machine third;

                  setUpAll(() async {
                    await until(
                      () => kept.windowsOf(AgentKind.grok, null)?.at == newer,
                      what: 'Grok\'s 10:40 reading kept',
                    );
                    await again.machine.close();
                    final next = await MachineWorld.start(
                      now: () => newer,
                      subscriptions: await keptAgain(builder, now: () => newer),
                      accounts: GivenAccounts(at: () => newer),
                    );
                    await next.machine.readProviders();
                    third = next.machine.machine;
                  });

                  test(
                    'then the third shows Grok\'s newer reading, its month 30% used, read at 10:40.',
                    () {
                      expect(shownOf(third, AgentKind.grok), [
                        [(UsageWindowKind.unknown, 30.0)],
                        newer,
                      ]);
                    },
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account read no window at 10:20, with 2 resets, the first expiring on December 10 at 18:00, '
        'and Providers read, then stopped,',
        () {
          final expires = DateTime.utc(2026, 12, 10, 18);

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final before = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                codexResets: 2,
                codexResetExpiresAt: expires,
                at: () => readAt,
              ),
            );
            await before.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.codex, null)?.resetsLeft ==
                  2,
              what: 'Codex\'s resets kept',
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again with no chat running, no account answering,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => readAt,
                  subscriptions: await keptAgain(builder, now: () => readAt),
                  accounts: GivenAccounts(at: () => readAt),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Codex shows its 2 resets, the first expiring on December 10 at 18:00, read at 10:20.',
                () {
                  final codex = machine.providers!
                      .where((row) => row.vendor == AgentKind.codex)
                      .singleOrNull;

                  expect(
                    (
                      codex?.resetsLeft,
                      codex?.firstResetExpiresAt,
                      codex?.readAt,
                    ),
                    (2, expires, readAt),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account read its five hours 40% used, with 2 resets, at 10:20,',
        () {
          final nextAt = DateTime.utc(2026, 12, 7, 10, 30);
          final windowResetsAt = DateTime.utc(2026, 12, 7, 15);
          var now = readAt;
          late Subscriptions subscriptions;
          late GivenAccounts account;
          late MachineWorld world;

          setUpAll(() async {
            subscriptions = await keptSubscriptions(builder, now: () => now);
            account = GivenAccounts(
              codex: [fiveHoursWindow(used: 40, resetsAt: windowResetsAt)],
              codexResets: 2,
              at: () => now,
            );
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: account,
            );
            await world.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.codex, null)?.resetsLeft ==
                  2,
              what: 'Codex\'s 2 resets kept',
            );
          });

          group(
            'when its account reads its five hours 50% used with no reset count at 10:30, and a machine starts again with no chat running, no account answering,',
            () {
              late ProviderReading live;
              late ProviderReading restored;

              setUpAll(() async {
                now = nextAt;
                account
                  ..codex = [
                    fiveHoursWindow(used: 50, resetsAt: windowResetsAt),
                  ]
                  ..codexResets = null;
                await world.machine.readProviders();
                await until(
                  () =>
                      subscriptions.windowsOf(AgentKind.codex, null)?.at ==
                      nextAt,
                  what: 'the 10:30 window kept',
                );
                live = world.machine.machine.providers!.singleWhere(
                  (row) => row.vendor == AgentKind.codex,
                );
                await world.machine.close();

                final again = await MachineWorld.start(
                  now: () => nextAt,
                  subscriptions: await keptAgain(builder, now: () => nextAt),
                  accounts: GivenAccounts(at: () => nextAt),
                );
                await again.machine.readProviders();
                restored = again.machine.machine.providers!.singleWhere(
                  (row) => row.vendor == AgentKind.codex,
                );
              });

              test(
                'then Providers showed its 2 resets before the restart, read at 10:30, as a read with no count leaves them (S381 round 5\'s ruling).',
                () {
                  expect((live.resetsLeft, live.readAt), (2, nextAt));
                },
              );

              test(
                'then Providers shows its 2 resets after the restart, read at 10:30, as before it (S381 round 5\'s ruling).',
                () {
                  expect((restored.resetsLeft, restored.readAt), (2, nextAt));
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account read its five hours 40% used, with 2 resets, at 10:20, and kept them,',
        () {
          final nextAt = DateTime.utc(2026, 12, 7, 10, 30);
          final windowResetsAt = DateTime.utc(2026, 12, 7, 15);
          var now = readAt;
          late Subscriptions subscriptions;
          late GivenAccounts account;
          late MachineWorld world;

          setUpAll(() async {
            subscriptions = await keptSubscriptions(builder, now: () => now);
            account = GivenAccounts(
              codex: [fiveHoursWindow(used: 40, resetsAt: windowResetsAt)],
              codexResets: 2,
              at: () => now,
            );
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: account,
            );
            await world.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.codex, null)?.resetsLeft ==
                  2,
              what: 'Codex\'s five hours and 2 resets kept',
            );
          });

          group(
            'when its account reads 1 reset and no window at 10:30, and a machine starts again with no chat running, no account answering,',
            () {
              late Machine live;
              late Machine restored;

              setUpAll(() async {
                now = nextAt;
                account
                  ..codex = null
                  ..codexResets = 1;
                await world.machine.readProviders();
                await until(
                  () =>
                      subscriptions
                          .windowsOf(AgentKind.codex, null)
                          ?.resetsLeft ==
                      1,
                  what: 'the 10:30 count kept',
                );
                live = world.machine.machine;
                await world.machine.close();

                final again = await MachineWorld.start(
                  now: () => nextAt,
                  subscriptions: await keptAgain(builder, now: () => nextAt),
                  accounts: GivenAccounts(at: () => nextAt),
                );
                await again.machine.readProviders();
                restored = again.machine.machine;
              });

              test(
                'then Providers showed its five hours 40% used before the restart, read at 10:20, as a read with no window leaves them (S381 round 5\'s ruling).',
                () {
                  expect(shownOf(live, AgentKind.codex), [
                    [(UsageWindowKind.fiveHours, 40.0)],
                    readAt,
                  ]);
                },
              );

              test(
                'then Providers shows its five hours 40% used after the restart, read at 10:20, as before it (S381 round 5\'s ruling).',
                () {
                  expect(shownOf(restored, AgentKind.codex), [
                    [(UsageWindowKind.fiveHours, 40.0)],
                    readAt,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account read 1 reset and no window at 10:30,',
        () {
          final laterAt = DateTime.utc(2026, 12, 7, 10, 30);
          var now = laterAt;
          late GivenAccounts account;
          late MachineWorld world;

          setUpAll(() async {
            account = GivenAccounts(codexResets: 1, at: () => now);
            world = await MachineWorld.start(
              now: () => laterAt,
              subscriptions: await keptSubscriptions(
                builder,
                now: () => laterAt,
              ),
              accounts: account,
            );
            await world.machine.readProviders();
          });

          test(
            'when its account, its clock behind, reads 2 resets at 10:20, '
            'then Providers shows its 1 reset, read at 10:30, as the older count never replaces it (S381 round 5\'s ruling).',
            () async {
              now = readAt;
              account.codexResets = 2;
              await world.machine.readProviders();

              final codex = world.machine.machine.providers!.singleWhere(
                (row) => row.vendor == AgentKind.codex,
              );
              expect((codex.resetsLeft, codex.readAt), (1, laterAt));
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account read 2 resets and no window at 10:20, and Grok\'s its month 25%, then stopped, '
        'and a machine started again at 10:30, on which a Codex rollout read its five hours 40% used at 10:10, then Codex\'s account 1 reset at 10:30, and Grok\'s its month 30%, then stopped,',
        () {
          final rolloutAt = DateTime.utc(2026, 12, 7, 10, 10);
          final laterAt = DateTime.utc(2026, 12, 7, 10, 30);

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final first = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                codexResets: 2,
                grok: [monthWindow(used: 25, resetsAt: resetsAt)],
                at: () => readAt,
              ),
            );
            await first.machine.readProviders();
            await until(
              () => subscriptions.windowsOf(AgentKind.grok, null)?.at == readAt,
              what: 'the first readings kept',
            );
            await first.machine.close();

            final again = await keptAgain(builder, now: () => laterAt);
            final second = await MachineWorld.start(
              now: () => laterAt,
              subscriptions: again,
              accounts: GivenAccounts(
                codexResets: 1,
                grok: [monthWindow(used: 30, resetsAt: resetsAt)],
                at: () => laterAt,
              ),
            );
            await second.rollout('2026/12/07', 'rollout-a.jsonl', [
              tokenCount(rolloutAt, used: 40, minutes: 300, resetsAt: resetsAt),
            ], modified: rolloutAt);
            await until(
              () =>
                  second.machine.machine.remaining?.any(
                    (window) => window.vendor == AgentKind.codex,
                  ) ??
                  false,
              what: 'the rollout\'s window read',
            );
            await second.machine.readProviders();
            // Grok's is kept after Codex's, one at a time.
            await until(
              () => again.windowsOf(AgentKind.grok, null)?.at == laterAt,
              what: 'the second readings kept',
            );
            await second.machine.close();
          });

          group(
            'when a machine starts again with no chat running, no account answering,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => laterAt,
                  subscriptions: await keptAgain(builder, now: () => laterAt),
                  accounts: GivenAccounts(at: () => laterAt),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Codex shows its 1 reset, the newer count, as its window\'s older time doesn\'t hold it back (S381).',
                () {
                  final codex = machine.providers!.singleWhere(
                    (row) => row.vendor == AgentKind.codex,
                  );

                  expect(codex.resetsLeft, 1);
                },
              );

              test(
                'then Codex shows its five hours 40% used, read at 10:10.',
                () {
                  expect(shownOf(machine, AgentKind.codex), [
                    [(UsageWindowKind.fiveHours, 40.0)],
                    rolloutAt,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which a Codex rollout read its five hours 40% used at 10:10, then Codex\'s account 1 reset at 10:30, then stopped, '
        'and a machine started again on which Codex\'s account, its clock behind, read 2 resets at 10:20, then the rollout its five hours 60% used at 10:40, then stopped,',
        () {
          final rolloutAt = DateTime.utc(2026, 12, 7, 10, 10);
          final laterAt = DateTime.utc(2026, 12, 7, 10, 30);
          final newerRolloutAt = DateTime.utc(2026, 12, 7, 10, 40);

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => laterAt,
            );
            final first = await MachineWorld.start(
              now: () => laterAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(codexResets: 1, at: () => laterAt),
            );
            await first.rollout('2026/12/07', 'rollout-a.jsonl', [
              tokenCount(rolloutAt, used: 40, minutes: 300, resetsAt: resetsAt),
            ], modified: rolloutAt);
            await until(
              () =>
                  subscriptions
                      .windowsOf(AgentKind.codex, null)
                      ?.windows
                      .isNotEmpty ??
                  false,
              what: 'the rollout\'s window kept',
            );
            await first.machine.readProviders();
            await until(
              () =>
                  subscriptions.windowsOf(AgentKind.codex, null)?.resetsLeft ==
                  1,
              what: 'Codex\'s 1 reset kept',
            );
            await first.machine.close();

            final again = await keptAgain(builder, now: () => newerRolloutAt);
            final second = await MachineWorld.start(
              now: () => newerRolloutAt,
              subscriptions: again,
              accounts: GivenAccounts(codexResets: 2, at: () => readAt),
            );
            // Its account's read, and the tick after it, before the rollout.
            await second.machine.readProviders();
            await second.rollout('2026/12/07', 'rollout-b.jsonl', [
              tokenCount(
                newerRolloutAt,
                used: 60,
                minutes: 300,
                resetsAt: resetsAt,
              ),
            ], modified: newerRolloutAt);
            // Kept after the account's, one at a time.
            await until(
              () =>
                  again.windowsOf(AgentKind.codex, null)?.at == newerRolloutAt,
              what: 'the newer window kept',
            );
            await second.machine.close();
          });

          group(
            'when a machine starts again with no chat running, no account answering,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => newerRolloutAt,
                  subscriptions: await keptAgain(
                    builder,
                    now: () => newerRolloutAt,
                  ),
                  accounts: GivenAccounts(at: () => newerRolloutAt),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Codex shows its 1 reset, read at 10:30, as the older count of 10:20 never replaced it (S381).',
                () {
                  final codex = machine.providers!.singleWhere(
                    (row) => row.vendor == AgentKind.codex,
                  );

                  expect(codex.resetsLeft, 1);
                },
              );

              test(
                'then Codex shows its five hours 60% used, read at 10:40.',
                () {
                  expect(shownOf(machine, AgentKind.codex), [
                    [(UsageWindowKind.fiveHours, 60.0)],
                    newerRolloutAt,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Codex\'s account alone read, its five hours 40% used at 10:20, '
        'and Providers read, then stopped,',
        () {
          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final before = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                codex: [fiveHoursWindow(used: 40, resetsAt: resetsAt)],
                at: () => readAt,
              ),
            );
            await before.machine.readProviders();
            await until(
              () => subscriptions.windowsOf(AgentKind.codex, null) != null,
              what: 'Codex\'s reading kept',
            );
            await before.machine.close();
          });

          group(
            'when a machine starts again with no chat running, no account answering,',
            () {
              late Machine machine;

              setUpAll(() async {
                final again = await MachineWorld.start(
                  now: () => readAt,
                  subscriptions: await keptAgain(builder, now: () => readAt),
                  accounts: GivenAccounts(at: () => readAt),
                );
                await again.machine.readProviders();
                machine = again.machine.machine;
              });

              test(
                'then Grok, never read, shows no window and no time it was read in Providers.',
                () {
                  expect(shownOf(machine, AgentKind.grok), [<Object?>[], null]);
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
