import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';

/// Codex's logins' windows (S572; subscriptions.md, *Codex's
/// subscriptions*): each login's come from its own account, read under
/// its home, and a rollout, which names no account and lands in the one
/// sessions folder all of them share, is read for Main's windows only
/// while Main is Codex's only login, so one login's turn never moves
/// another's figure.
void main() {
  final readAt = DateTime.utc(2026, 12, 23, 8, 50);
  final resetsAt = DateTime.utc(2026, 12, 26, 20, 55);
  const login = '/srv/ruddr/logins/codex/0123456789abcdef/auth.json';

  /// Codex's subscriptions in [machine]'s Providers, each its name and its
  /// windows' kinds and used shares.
  List<List<Object?>> codexRowsOf(Machine machine) => [
    for (final row
        in machine.providers!
                .singleWhere((row) => row.vendor == AgentKind.codex)
                .loginSubscriptions ??
            const <ProviderSubscription>[])
      [
        row.name,
        [
          for (final window in row.windows ?? const <UsageWindow>[])
            [window.kind, window.usedPercent],
        ],
      ],
  ];

  withServerpod(
    'Codex\'s logins\' windows',
    (builder, _) {
      group(
        'Given Codex\'s Main reading its week 30% used, and Codex\'s Second, its account read under its home reading its week 60% used, both at 08:50,',
        () {
          late MachineWorld world;
          late List<MachineEvent> events;
          late Subscriptions subscriptions;
          late int second;

          setUp(() async {
            subscriptions = await keptSubscriptions(builder, now: () => readAt);
            second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              login,
            )).id!;
            world = await MachineWorld.start(
              now: () => readAt,
              subscriptions: subscriptions,
              meminfo: meminfoOf(total: 60, available: 47),
              accounts:
                  GivenAccounts(
                      codex: [weekWindow(used: 30, resetsAt: resetsAt)],
                      at: () => readAt,
                    )
                    ..logins[login] = [
                      weekWindow(used: 60, resetsAt: resetsAt),
                    ],
            );
            events = world.watching();
          });

          test(
            'when Providers reads, '
            'then Codex\'s row lists Main with its week 30% used, then Second with its own 60%.',
            () async {
              await world.machine.readProviders();

              expect(codexRowsOf(world.machine.machine), [
                [
                  'Main',
                  [
                    [UsageWindowKind.week, 30.0],
                  ],
                ],
                [
                  'Second',
                  [
                    [UsageWindowKind.week, 60.0],
                  ],
                ],
              ]);
            },
          );

          group(
            'when Providers reads, a rollout written at 09:00 after it reads its week 90% used, and the machine reads again,',
            () {
              setUp(() async {
                await world.machine.readProviders();
                await world.rollout('2026/12/23', 'rollout-a.jsonl', [
                  tokenCount(
                    DateTime.utc(2026, 12, 23, 9),
                    used: 90,
                    minutes: 10080,
                    resetsAt: resetsAt,
                  ),
                ], modified: DateTime.utc(2026, 12, 23, 9));
                // A reading after the rollout was there: its files are read
                // after its memory is.
                final before = world.machine.machine.wslUses;
                await File(
                  world.meminfo,
                ).writeAsString(meminfoOf(total: 60, available: 40));
                await until(
                  () => events.any(
                    (event) =>
                        event.machine?.wslUses != null &&
                        event.machine?.wslUses != before,
                  ),
                  what: 'a reading of the machine after the rollout',
                );
              });

              test(
                'then Main\'s week still reads 30% used, and Second\'s 60%.',
                () {
                  expect(codexRowsOf(world.machine.machine), [
                    [
                      'Main',
                      [
                        [UsageWindowKind.week, 30.0],
                      ],
                    ],
                    [
                      'Second',
                      [
                        [UsageWindowKind.week, 60.0],
                      ],
                    ],
                  ]);
                },
              );
            },
          );

          group(
            'when Providers reads, a rollout written at 09:00 reads its week all used, as a chat on Second wrote it, Second is removed, and the machine reads again,',
            () {
              setUp(() async {
                await world.machine.readProviders();
                await world.rollout('2026/12/23', 'rollout-a.jsonl', [
                  tokenCount(
                    DateTime.utc(2026, 12, 23, 9),
                    used: 100,
                    minutes: 10080,
                    resetsAt: resetsAt,
                  ),
                ], modified: DateTime.utc(2026, 12, 23, 9));
                await subscriptions.remove(second);
                // A reading after the rollout was there and Second went.
                final before = world.machine.machine.wslUses;
                await File(
                  world.meminfo,
                ).writeAsString(meminfoOf(total: 60, available: 40));
                await until(
                  () => events.any(
                    (event) =>
                        event.machine?.wslUses != null &&
                        event.machine?.wslUses != before,
                  ),
                  what: 'a reading of the machine after Second went',
                );
              });

              test(
                'then Main\'s week still reads its own 30% used, as a removed login\'s rollout is none of Main\'s (S572\'s round 1).',
                () {
                  expect(
                    [
                      for (final window
                          in world.machine.machine.remaining ??
                              const <UsageWindow>[])
                        if (window.vendor == AgentKind.codex)
                          window.usedPercent,
                    ],
                    [30.0],
                  );
                },
              );

              test('then Main has room for Codex\'s chats.', () {
                expect(
                  world.machine.of(AgentKind.codex)?.roomOf(null).hasRoom,
                  isTrue,
                );
              });
            },
          );
        },
      );

      group(
        'Given Codex\'s Main alone, reading its week 30% used at 08:50, read by Providers,',
        () {
          late MachineWorld world;
          late List<MachineEvent> events;

          setUp(() async {
            world = await MachineWorld.start(
              now: () => readAt,
              subscriptions: await keptSubscriptions(
                builder,
                now: () => readAt,
              ),
              meminfo: meminfoOf(total: 60, available: 47),
              accounts: GivenAccounts(
                codex: [weekWindow(used: 30, resetsAt: resetsAt)],
                at: () => readAt,
              ),
            );
            events = world.watching();
            await world.machine.readProviders();
          });

          test(
            'when a rollout written at 09:00 reads its week 90% used, '
            'then Codex\'s week reads the rollout\'s 90%, as Main\'s.',
            () async {
              await world.rollout('2026/12/23', 'rollout-a.jsonl', [
                tokenCount(
                  DateTime.utc(2026, 12, 23, 9),
                  used: 90,
                  minutes: 10080,
                  resetsAt: resetsAt,
                ),
              ], modified: DateTime.utc(2026, 12, 23, 9));
              await until(
                () =>
                    events.lastOrNull?.machine?.remaining?.any(
                      (window) =>
                          window.vendor == AgentKind.codex &&
                          window.usedPercent == 90,
                    ) ??
                    false,
                what: 'the rollout\'s week',
              );

              expect(
                [
                  for (final window
                      in world.machine.machine.remaining ??
                          const <UsageWindow>[])
                    if (window.vendor == AgentKind.codex)
                      (window.kind, window.usedPercent),
                ],
                [(UsageWindowKind.week, 90.0)],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
