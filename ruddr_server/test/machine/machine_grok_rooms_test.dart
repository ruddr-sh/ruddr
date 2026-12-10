import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Where a new Grok chat starts (S319; subscriptions.md, One machine for
/// every agent): a Grok subscription has room while its month, its one
/// window, isn't used up, Main's read on Grok's own login and each other's
/// under its login file; new chats start on the one with room whose week
/// resets first, Providers' order on a tie (limits/p2 A), as Claude's do,
/// each agent's subscriptions its own.
void main() {
  final now = DateTime.utc(2026, 12, 6, 9);
  final read = DateTime.utc(2026, 12, 6, 8, 50);
  const login = '/srv/ruddr/logins/second/auth.json';

  withServerpod(
    'Where a new Grok chat starts',
    (builder, _) {
      group(
        'Given Grok\'s Main reading its month all used until Dec 31, and Grok\'s Second, its login file reading its month 20% used,',
        () {
          late MachineWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        monthWindow(
                          used: 100,
                          resetsAt: DateTime.utc(2026, 12, 31),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      monthWindow(
                        used: 20,
                        resetsAt: DateTime.utc(2026, 12, 20),
                      ),
                    ],
            );
          });

          test(
            'when a new Grok chat asks which it starts on, '
            'then it\'s Second, as Main\'s month leaves it no room till Dec 31.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, second);
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its month 60% used, and Grok\'s Second, its login file reading its month 20% used,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        monthWindow(
                          used: 60,
                          resetsAt: DateTime.utc(2026, 12, 31),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      monthWindow(
                        used: 20,
                        resetsAt: DateTime.utc(2026, 12, 20),
                      ),
                    ],
            );
          });

          test(
            'when a new Grok chat asks which it starts on, '
            'then it\'s Main, which has room.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, isNull);
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its week 30% used, resetting Dec 12, and Grok\'s Second, its login file reading its week 60% used, resetting Dec 9, before Main\'s,',
        () {
          late MachineWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        weekWindow(
                          used: 30,
                          resetsAt: DateTime.utc(2026, 12, 12),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      weekWindow(used: 60, resetsAt: DateTime.utc(2026, 12, 9)),
                    ],
            );
          });

          test(
            'when a new Grok chat asks which it starts on, '
            'then it\'s Second, whose week resets first (limits/p2 A).',
            () async {
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, second);
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its month all used until Dec 31, and Grok\'s Second, its login file reading its month all used until Dec 20,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        monthWindow(
                          used: 100,
                          resetsAt: DateTime.utc(2026, 12, 31),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      monthWindow(
                        used: 100,
                        resetsAt: DateTime.utc(2026, 12, 20),
                      ),
                    ],
            );
          });

          test(
            'when a new Grok chat asks which it starts on, '
            'then it\'s Main, as none has room.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, isNull);
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its month all used until Dec 31, read once, and Grok\'s Second added since, its login file reading its month all used until Dec 20,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        monthWindow(
                          used: 100,
                          resetsAt: DateTime.utc(2026, 12, 31),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      monthWindow(
                        used: 100,
                        resetsAt: DateTime.utc(2026, 12, 20),
                      ),
                    ],
            );
            await world.machine.readProviders();
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
          });

          test(
            'when a new Grok chat asks which it starts on, '
            'then it\'s Main, as Second\'s month, read then, leaves it no room either.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, isNull);
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its month all used until Dec 31, and Grok\'s Second, its login file read at 20% used, then all used until Dec 20 since,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            final accounts =
                GivenAccounts(
                    grok: [
                      monthWindow(
                        used: 100,
                        resetsAt: DateTime.utc(2026, 12, 31),
                      ),
                    ],
                    at: () => read,
                  )
                  ..logins[login] = [
                    monthWindow(used: 20, resetsAt: DateTime.utc(2026, 12, 20)),
                  ];
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: accounts,
            );
            await world.machine.startsOn(AgentKind.grok);
            accounts.logins[login] = [
              monthWindow(used: 100, resetsAt: DateTime.utc(2026, 12, 20)),
            ];
          });

          test(
            'when Grok\'s accounts are read again and a new Grok chat asks which it starts on, '
            'then it\'s Main, as Second\'s month read again leaves it no room either.',
            () async {
              await world.machine.readProviders();
              final starts = await world.machine.startsOn(AgentKind.grok);

              expect(starts, isNull);
            },
          );
        },
      );

      group(
        'Given Claude\'s Main reading its week all used until Dec 9, Grok\'s Second added first, its login file reading its month 20% used, and Claude\'s Second added after,',
        () {
          late MachineWorld world;
          late int claudes;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            claudes = (await subscriptions.add(
              'Second',
              'second-token',
            )).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      claude: [
                        weekWindow(
                          used: 100,
                          resetsAt: DateTime.utc(2026, 12, 9),
                        ),
                      ],
                      at: () => read,
                    )
                    ..logins[login] = [
                      monthWindow(
                        used: 20,
                        resetsAt: DateTime.utc(2026, 12, 20),
                      ),
                    ],
            );
          });

          test(
            'when a new Claude chat asks which it starts on, '
            'then it\'s Claude\'s Second, never Grok\'s.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, claudes);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
