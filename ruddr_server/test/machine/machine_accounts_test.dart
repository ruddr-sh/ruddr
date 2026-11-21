import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fake_accounts.dart';
import 'support/machine_world.dart';

/// Each vendor's windows with their lengths, and each vendor's account
/// (S145; machine.md, Providers): Claude's read through a headless Claude,
/// with each model's own week, Codex's through its app server, with its
/// resets; read while an agent of their vendor runs and as Providers opens;
/// the newest reading of a vendor's taken, each model's own week from the
/// newest that has one; and Reset now.
void main() {
  final now = DateTime.utc(2026, 11, 10, 9);

  /// [windows]' kinds, names, used shares, lengths and readings.
  List<List<Object?>> lengthsOf(List<UsageWindow> windows) => [
    for (final window in windows)
      [
        window.vendor,
        window.kind,
        window.name,
        window.usedPercent,
        window.minutes,
        window.readAt,
      ],
  ];

  /// [providers]' vendors, readings and resets.
  List<List<Object?>> readingsOf(List<ProviderReading> providers) => [
    for (final provider in providers)
      [provider.vendor, provider.readAt, provider.resetsLeft],
  ];

  group(
    'Given a Claude agent whose status line labelled its five hours 12% used and its week 36% at 08:59,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          labelled: [
            (
              AgentKind.claude,
              {
                'at': secondsOf(DateTime.utc(2026, 11, 10, 8, 59)),
                'five_hour': {
                  'used_percentage': 12,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 10, 11)),
                },
                'seven_day': {
                  'used_percentage': 36,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
                },
              },
            ),
          ],
          now: () => now,
        );
      });

      test(
        'when the app watches the machine, '
        'then the five hours run 300 minutes and the week 10,080, read at 08:59.',
        () async {
          final events = world.watching();
          await until(() => events.isNotEmpty);

          expect(lengthsOf(events.last.machine!.remaining!), [
            [
              AgentKind.claude,
              UsageWindowKind.fiveHours,
              null,
              12.0,
              300,
              DateTime.utc(2026, 11, 10, 8, 59),
            ],
            [
              AgentKind.claude,
              UsageWindowKind.week,
              null,
              36.0,
              10080,
              DateTime.utc(2026, 11, 10, 8, 59),
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout reading, at 08:30, a window of 1,440 minutes 20% used,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(now: () => now);
        await world.rollout('2026/11/10', 'rollout-a.jsonl', [
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            minutes: 1440,
            resetsAt: DateTime.utc(2026, 11, 11),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
      });

      test(
        'when the app watches the machine, '
        'then the window runs 1,440 minutes, as Codex says, of no kind the app knows.',
        () async {
          final events = world.watching();
          await until(
            () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
          );

          expect(lengthsOf(events.last.machine!.remaining!), [
            [
              AgentKind.codex,
              UsageWindowKind.unknown,
              null,
              20.0,
              1440,
              DateTime.utc(2026, 11, 10, 8, 30),
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout of Nov 10 reading its week 20% used at 08:30, '
    'and Codex\'s account reading, at 08:50, its five hours 60% used and its week 25%, with 2 resets left,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 60,
              minutes: 300,
              resetsAt: DateTime.utc(2026, 11, 10, 11),
            ),
            'secondary': codexWindow(
              used: 25,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 2,
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            codex: accounts.codex,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.rollout('2026/11/10', 'rollout-a.jsonl', [
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            minutes: 10080,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
        events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group('when Providers opens,', () {
        setUpAll(() async {
          await world.machine.readProviders();
        });

        test(
          'then Codex\'s windows are its account\'s, read at 08:50: its five hours 60% used of 300 minutes, and its week 25% of 10,080.',
          () {
            expect(lengthsOf(events.last.machine!.remaining!), [
              [
                AgentKind.codex,
                UsageWindowKind.fiveHours,
                null,
                60.0,
                300,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
              [
                AgentKind.codex,
                UsageWindowKind.week,
                null,
                25.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
            ]);
          },
        );

        test('then Codex was last read at 08:50, with 2 resets left.', () {
          expect(readingsOf(events.last.machine!.providers!), [
            [AgentKind.codex, DateTime.utc(2026, 11, 10, 8, 50), 2],
          ]);
        });
      });
    },
  );

  group(
    'Given Codex\'s rollout of Nov 10 reading its week 20% used at 08:30, '
    'and Codex\'s app server ending before it answers its account\'s read,',
    () {
      late FakeAccounts accounts;
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexFails('exit');
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            codex: accounts.codex,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.rollout('2026/11/10', 'rollout-a.jsonl', [
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            minutes: 10080,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
        events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group('when Providers opens,', () {
        late List<String> calls;

        setUpAll(() async {
          await world.machine.readProviders();
          calls = accounts.codexCalls();
        });

        test('then its app server was asked for the account\'s windows.', () {
          expect(calls, contains('account/rateLimits/read'));
        });

        test(
          'then Codex\'s week is still its rollout\'s: 20% used, read at 08:30.',
          () {
            expect(lengthsOf(events.last.machine!.remaining!), [
              [
                AgentKind.codex,
                UsageWindowKind.week,
                null,
                20.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 30),
              ],
            ]);
          },
        );

        test('then Codex was last read at 08:30, with no resets known.', () {
          expect(readingsOf(events.last.machine!.providers!), [
            [AgentKind.codex, DateTime.utc(2026, 11, 10, 8, 30), null],
          ]);
        });
      });
    },
  );

  group(
    'Given Claude\'s account reading, at 08:50, its five hours 12% used, its week 36% and Fable\'s own week 29%, '
    'and no Claude agent\'s status line,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.claudeHolds({
          'five_hour': claudeWindow(
            used: 12,
            resetsAt: DateTime.utc(2026, 11, 10, 11),
          ),
          'seven_day': claudeWindow(
            used: 36,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
          'model_scoped': [
            claudeModel(
              'Fable',
              used: 29,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          ],
        });
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            claude: accounts.claude,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        events = world.watching();
        await until(() => events.isNotEmpty);
      });

      group('when Providers opens,', () {
        setUpAll(() async {
          await world.machine.readProviders();
        });

        test(
          'then the app is told each window with its length, read at 08:50: the five hours of 300 minutes, the week of 10,080, and Fable\'s own week of 10,080.',
          () {
            expect(lengthsOf(events.last.machine!.remaining!), [
              [
                AgentKind.claude,
                UsageWindowKind.fiveHours,
                null,
                12.0,
                300,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
              [
                AgentKind.claude,
                UsageWindowKind.week,
                null,
                36.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
              [
                AgentKind.claude,
                UsageWindowKind.model,
                'Fable',
                29.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
            ]);
          },
        );

        test('then Claude was last read at 08:50.', () {
          expect(readingsOf(events.last.machine!.providers!), [
            [AgentKind.claude, DateTime.utc(2026, 11, 10, 8, 50), null],
          ]);
        });
      });
    },
  );

  group(
    'Given a Claude agent whose status line labelled its week 36% used at 08:59, with no model\'s own window, '
    'and Claude\'s account reading its week 35% and Fable\'s own week 29% at 08:50,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.claudeHolds({
          'seven_day': claudeWindow(
            used: 35,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
          'model_scoped': [
            claudeModel(
              'Fable',
              used: 29,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          ],
        });
        world = await MachineWorld.start(
          labelled: [
            (
              AgentKind.claude,
              {
                'at': secondsOf(DateTime.utc(2026, 11, 10, 8, 59)),
                'seven_day': {
                  'used_percentage': 36,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
                },
              },
            ),
          ],
          accounts: ProviderAccounts(
            claude: accounts.claude,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group('when Providers opens,', () {
        setUpAll(() async {
          await world.machine.readProviders();
        });

        test(
          'then Claude\'s week is its status line\'s, the newer: 36% used, read at 08:59, and Fable\'s own week its account\'s: 29% used of 10,080 minutes, read at 08:50.',
          () {
            expect(lengthsOf(events.last.machine!.remaining!), [
              [
                AgentKind.claude,
                UsageWindowKind.week,
                null,
                36.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 59),
              ],
              [
                AgentKind.claude,
                UsageWindowKind.model,
                'Fable',
                29.0,
                10080,
                DateTime.utc(2026, 11, 10, 8, 50),
              ],
            ]);
          },
        );

        test('then Claude was last read at 08:59.', () {
          expect(readingsOf(events.last.machine!.providers!), [
            [AgentKind.claude, DateTime.utc(2026, 11, 10, 8, 59), null],
          ]);
        });
      });
    },
  );

  group(
    'Given a Codex agent running, Codex\'s account reading its week 25% used at 08:50, '
    'and the accounts read every 50 ms while an agent of their vendor runs,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 25,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 0,
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            codex: accounts.codex,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          accountsEvery: const Duration(milliseconds: 50),
          now: () => now,
        );
        await world.agent(AgentKind.codex, chatId: 1);
      });

      test(
        'when the app watches the machine, with Providers never opened, '
        'then it is told Codex\'s week from its account: 25% used, read at 08:50.',
        () async {
          final events = world.watching();
          await until(
            () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
            within: const Duration(seconds: 30),
            what: 'Codex\'s account to be read',
          );

          expect(lengthsOf(events.last.machine!.remaining!), [
            [
              AgentKind.codex,
              UsageWindowKind.week,
              null,
              25.0,
              10080,
              DateTime.utc(2026, 11, 10, 8, 50),
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given a Claude agent running and no Codex agent, both accounts readable, '
    'and the accounts read every 50 ms while an agent of their vendor runs,',
    () {
      late FakeAccounts accounts;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.claudeHolds({
          'seven_day': claudeWindow(
            used: 35,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
        });
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 25,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 0,
        );
        final world = await MachineWorld.start(
          accounts: ProviderAccounts(
            claude: accounts.claude,
            codex: accounts.codex,
          ),
          accountsEvery: const Duration(milliseconds: 50),
          now: () => now,
        );
        await world.agent(AgentKind.claude, chatId: 1);
      });

      test(
        'when Claude\'s account has been read twice, '
        'then Codex\'s app server was never started.',
        () async {
          await until(
            () =>
                accounts
                    .claudeCalls()
                    .where((call) => call == 'get_usage')
                    .length >=
                2,
            within: const Duration(seconds: 30),
            what: 'Claude\'s account to be read twice',
          );

          expect(accounts.codexCalls(), isEmpty);
        },
      );
    },
  );

  group(
    'Given Codex\'s account with 2 resets left and its week 80% used, read at 08:50,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 80,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 2,
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            codex: accounts.codex,
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        events = world.watching();
        await world.machine.readProviders();
      });

      group('when the owner resets it,', () {
        setUpAll(() async {
          await world.machine.resetCodex();
        });

        test('then Codex counts 1 reset left.', () {
          expect(
            events.last.machine!.providers!.single.resetsLeft,
            1,
          );
        });

        test(
          'then its week reads as its account read again: 0% used.',
          () {
            expect(
              events.last.machine!.remaining!.single.usedPercent,
              0.0,
            );
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s account with no resets left, and its week 80% used,',
    () {
      late FakeAccounts accounts;
      late MachineWorld world;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 80,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 0,
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(codex: accounts.codex),
          now: () => now,
        );
      });

      group('when the owner resets it,', () {
        Object? refusal;
        late List<String> calls;

        setUpAll(() async {
          try {
            await world.machine.resetCodex();
          } on AgentException catch (error) {
            refusal = error;
          }
          calls = accounts.codexCalls();
        });

        test(
          'then it is refused as invalid: the account has no resets left.',
          () {
            expect(
              refusal,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (error) => error.message,
                    'message',
                    'Codex\'s account has no resets left',
                  ),
            );
          },
        );

        test('then Codex is never asked to use one.', () {
          expect(
            calls,
            isNot(contains('account/rateLimitResetCredit/consume')),
          );
        });
      });
    },
  );

  group(
    'Given Codex\'s account with 2 resets left, and no window it can reset now,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 0,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 2,
          consume: 'nothingToReset',
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(codex: accounts.codex),
          now: () => now,
        );
        events = world.watching();
      });

      group('when the owner resets it,', () {
        Object? refusal;

        setUpAll(() async {
          try {
            await world.machine.resetCodex();
          } on AgentException catch (error) {
            refusal = error;
          }
        });

        test(
          'then it is refused as invalid: Codex has no window to reset, and no reset was used.',
          () {
            expect(
              refusal,
              isA<AgentException>()
                  .having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.invalid,
                  )
                  .having(
                    (error) => error.message,
                    'message',
                    'Codex has no window to reset now: no reset was used',
                  ),
            );
          },
        );

        test('then Codex still counts 2 resets left.', () {
          expect(
            events.last.machine!.providers!.single.resetsLeft,
            2,
          );
        });
      });
    },
  );
}
