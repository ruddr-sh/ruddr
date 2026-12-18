import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Grok's subscriptions in Providers (S383; other-agents.md, The contract):
/// every agent's that takes them shows as Claude's do, its Main first, then
/// each other one, each with its own windows and when they were read; and
/// each one's last windows are kept across a restart (S381), so Providers
/// shows them until a newer reading. Grok's are login files, sent apart
/// from Claude's tokens (ProviderReading.loginSubscriptions), as an app
/// from before S383 reads every row of those as Claude's. One added is
/// read as it's added, its week with its plan (S411), and the machine's
/// own windows, the status bar's, carry the subscription they're of.
void main() {
  final readAt = DateTime.utc(2026, 12, 8, 10, 20);
  final resetsAt = DateTime.utc(2026, 12, 20);
  const login = '/srv/ruddr/logins/second/auth.json';

  /// [vendor]'s row in [machine]'s Providers; null for none.
  ProviderReading? rowOf(Machine machine, AgentKind vendor) =>
      machine.providers!.where((row) => row.vendor == vendor).singleOrNull;

  /// [vendor]'s login files' subscriptions in [machine]'s Providers, each
  /// its name, its windows' kinds and used shares, and when they were
  /// read; null for an agent whose row lists none.
  List<List<Object?>>? rowsOf(Machine machine, AgentKind vendor) =>
      switch (rowOf(machine, vendor)?.loginSubscriptions) {
        final rows? => [
          for (final row in rows)
            [
              row.name,
              [
                for (final window in row.windows ?? const <UsageWindow>[])
                  (window.kind, window.usedPercent),
              ],
              row.readAt,
            ],
        ],
        null => null,
      };

  withServerpod(
    'Grok\'s subscriptions in Providers',
    (builder, _) {
      group(
        'Given Grok\'s Main reading its month 60% used, and Grok\'s Second, its login file reading its month 20% used, both at 10:20,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            world = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [monthWindow(used: 60, resetsAt: resetsAt)],
                      at: () => readAt,
                    )
                    ..logins[login] = [
                      monthWindow(used: 20, resetsAt: resetsAt),
                    ],
            );
          });

          test(
            'when Providers reads, '
            'then Grok\'s row lists Main with its month 60% used, then Second with its own 20% used, each read at 10:20.',
            () async {
              await world.machine.readProviders();

              expect(rowsOf(world.machine.machine, AgentKind.grok), [
                [
                  'Main',
                  [(UsageWindowKind.unknown, 60.0)],
                  readAt,
                ],
                [
                  'Second',
                  [(UsageWindowKind.unknown, 20.0)],
                  readAt,
                ],
              ]);
            },
          );

          test(
            'when Providers reads, '
            'then Grok\'s row lists none in the subscriptions an app from before S383 reads as Claude\'s.',
            () async {
              await world.machine.readProviders();

              expect(
                rowOf(world.machine.machine, AgentKind.grok)?.subscriptions,
                isNull,
              );
            },
          );
        },
      );

      group(
        'Given a machine on which Grok\'s Second, its login file, read its month 20% used at 10:20, '
        'and Providers read, then stopped,',
        () {
          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            final second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            final before = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(at: () => readAt)
                ..logins[login] = [monthWindow(used: 20, resetsAt: resetsAt)],
            );
            await before.machine.readProviders();
            await until(
              () => subscriptions.windowsOf(AgentKind.grok, second) != null,
              what: 'Second\'s reading kept',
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
                'then Grok\'s row lists Main with no reading, then Second with its month 20% used, read at 10:20.',
                () {
                  expect(rowsOf(machine, AgentKind.grok), [
                    ['Main', <Object?>[], null],
                    [
                      'Second',
                      [(UsageWindowKind.unknown, 20.0)],
                      readAt,
                    ],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a machine started with none of Grok\'s kept but Main, '
        'and Grok\'s Third\'s login file reading its week 100% left, its plan Plus,',
        () {
          late MachineWorld world;
          late Subscriptions subscriptions;
          late GivenAccounts accounts;

          setUp(() async {
            subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            accounts = GivenAccounts(at: () => readAt)
              ..logins[login] = [
                weekWindow(used: 0, resetsAt: resetsAt).copyWith(plan: 'Plus'),
              ];
            world = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: accounts,
            );
          });

          group('when Third is added, and nothing else reads,', () {
            setUp(() async {
              await subscriptions.addLogin(AgentKind.grok, 'Third', login);
              await until(() {
                final third = rowOf(
                  world.machine.machine,
                  AgentKind.grok,
                )?.loginSubscriptions?.where((row) => row.name == 'Third');
                return third?.singleOrNull?.windows?.isNotEmpty ?? false;
              }, what: 'Third\'s week in Providers');
            });

            test(
              'then Third\'s week is read as it\'s added, 100% left, read at 10:20 (grok-subs/p2 A).',
              () {
                expect(rowsOf(world.machine.machine, AgentKind.grok)!.last, [
                  'Third',
                  [(UsageWindowKind.week, 0.0)],
                  readAt,
                ]);
              },
            );

            test('then its week carries its plan, Plus (S411).', () {
              final third = rowOf(
                world.machine.machine,
                AgentKind.grok,
              )!.loginSubscriptions!.last;

              expect(
                [for (final window in third.windows!) window.plan],
                ['Plus'],
              );
            });
          });
        },
      );

      group(
        'Given Grok\'s Main reading its week all used, and Grok\'s Second, its login file reading its week 20% used, both at 10:20,',
        () {
          late MachineWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => readAt,
            );
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                grok: [weekWindow(used: 100, resetsAt: resetsAt)],
                at: () => readAt,
              )..logins[login] = [weekWindow(used: 20, resetsAt: resetsAt)],
            );
          });

          test(
            'when Providers reads, '
            'then the machine\'s windows of Grok\'s, the status bar\'s, are Second\'s, where new chats start, each carrying its id (S411; S383 round 3).',
            () async {
              await world.machine.readProviders();

              expect(
                [
                  for (final window in world.machine.machine.remaining!)
                    if (window.vendor == AgentKind.grok)
                      (window.usedPercent, window.subscriptionId),
                ],
                [(20.0, second)],
              );
            },
          );

          test(
            'when Providers reads, '
            'then each of Grok\'s subscriptions in Providers carries its week with its own id, Main\'s none (S383 round 3).',
            () async {
              await world.machine.readProviders();

              expect(
                [
                  for (final row in rowOf(
                    world.machine.machine,
                    AgentKind.grok,
                  )!.loginSubscriptions!)
                    for (final window in row.windows!)
                      (row.name, window.usedPercent, window.subscriptionId),
                ],
                [('Main', 100.0, null), ('Second', 20.0, second)],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
