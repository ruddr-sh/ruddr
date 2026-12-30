import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_program.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Each of Claude's subscriptions' windows (S203; subscriptions.md,
/// Providers): Main's from its account's read and its chats' status lines,
/// another's from its chats' status lines alone, with when they were read;
/// how many chats run on each, its token's end, until when it's out of its
/// week, and the one new chats start on, whose windows the status bar
/// shows.
void main() {
  final now = DateTime.utc(2026, 11, 25, 9);
  final added = DateTime.utc(2026, 11, 25, 8);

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

  withServerpod(
    'Claude\'s subscriptions in Providers',
    (builder, _) {
      test(
        'Given a chat on Main whose agent runs in its next terminal, the one before it running still, its end under way, '
        'when the app watches the machine as Providers opens, '
        'then Main counts one chat.',
        () async {
          final subscriptions = await keptSubscriptions(
            builder,
            now: () => added,
          );
          final world = await MachineWorld.start(
            now: () => now,
            subscriptions: subscriptions,
          );
          final before = await world.agent(AgentKind.claude, chatId: 1);
          await world.agent(AgentKind.claude, chatId: 1);
          world.machine.isAgentOf = (_, address) => address != before;

          final events = world.watching();
          await world.machine.readProviders();
          await until(
            () => events.lastOrNull?.machine?.providers != null,
            what: 'Providers',
          );
          final main = claudeIn(events.last.machine!).first;

          expect(main.chats, 1);
        },
      );

      group(
        'Given Main\'s account reading its week 40% used at 08:50, a chat on Main, and Second, added at 08:00, whose one chat\'s status line labelled its five hours 12% used and its week 30% at 08:59,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            final second = await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
            await world.agent(AgentKind.claude, chatId: 1);
            final onSecond = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(onSecond, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 8, 59)),
              'five_hour': {
                'used_percentage': 12,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 25, 12)),
              },
              'seven_day': {
                'used_percentage': 30,
                'resets_at': secondsOf(DateTime.utc(2026, 12, 1)),
              },
            });
          });

          group('when the app watches the machine as Providers opens,', () {
            late Machine machine;

            setUpAll(() async {
              final events = world.watching();
              await world.machine.readProviders();
              await until(
                () =>
                    events.lastOrNull?.machine?.providers?.any(
                      (provider) =>
                          provider.subscriptions?.any(
                            (each) => each.readAt != null && each.id != null,
                          ) ??
                          false,
                    ) ??
                    false,
                what: 'Second\'s windows',
              );
              machine = events.last.machine!;
            });

            test('then Claude\'s subscriptions are Main, then Second.', () {
              expect(
                [for (final each in claudeIn(machine)) each.name],
                [Subscriptions.main, 'Second'],
              );
            });

            test(
              'then Main\'s windows are its account\'s, read at 08:50, and Second\'s its chat\'s, read at 08:59.',
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      [windowsOf(each), each.readAt],
                  ],
                  [
                    [
                      [
                        (
                          UsageWindowKind.week,
                          40.0,
                          DateTime.utc(2026, 11, 25, 8, 50),
                        ),
                      ],
                      DateTime.utc(2026, 11, 25, 8, 50),
                    ],
                    [
                      [
                        (
                          UsageWindowKind.fiveHours,
                          12.0,
                          DateTime.utc(2026, 11, 25, 8, 59),
                        ),
                        (
                          UsageWindowKind.week,
                          30.0,
                          DateTime.utc(2026, 11, 25, 8, 59),
                        ),
                      ],
                      DateTime.utc(2026, 11, 25, 8, 59),
                    ],
                  ],
                );
              },
            );

            test(
              'then each counts its one chat, Second\'s token ends a year after it was added, and Main\'s none.',
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      (each.chats, each.tokenEndsAt),
                  ],
                  [
                    (1, null),
                    (1, DateTime.utc(2027, 11, 25, 8)),
                  ],
                );
              },
            );

            test(
              'then neither is out of its week, and new chats start on Main.',
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      (each.outUntil, each.startsNew),
                  ],
                  [(null, true), (null, false)],
                );
              },
            );

            test('then the status bar\'s Claude windows are Main\'s.', () {
              expect(
                [
                  for (final window in machine.remaining!)
                    if (window.vendor == AgentKind.claude)
                      (window.kind, window.usedPercent),
                ],
                [(UsageWindowKind.week, 40.0)],
              );
            });
          });
        },
      );

      group(
        'Given Second, added at 08:00 by a check whose Claude\'s turn reported its week 64% used until Dec 1, which no chat ran on,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final accounts = checkReportingWeek(
              usedPercent: 64,
              weekEnds: DateTime.utc(2026, 12, 1),
              now: () => added,
            );
            final subscriptions = await keptSubscriptions(
              builder,
              check: (token) => accounts.checkToken(AgentKind.claude, token),
              now: () => added,
            );
            await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
            );
          });

          test(
            'when the app watches the machine as Providers opens, '
            'then Second has no windows and no reading, as its check\'s turn is no source of them (S223).',
            () async {
              await world.machine.readProviders();

              final second = claudeIn(world.machine.machine).last;

              expect(
                [second.name, windowsOf(second), second.readAt],
                ['Second', isEmpty, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week all used until Nov 27, and Second, added with no Claude to check its token and read its week, which no chat ran on yet,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
          });

          group('when the app watches the machine as Providers opens,', () {
            late Machine machine;

            setUpAll(() async {
              final events = world.watching();
              await world.machine.readProviders();
              await until(
                () => claudeIn(events.last.machine!).first.outUntil != null,
                what: 'Main out of its week',
              );
              machine = events.last.machine!;
            });

            test(
              'then Main is out until Nov 27, and new chats start on Second.',
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      (each.name, each.outUntil, each.startsNew),
                  ],
                  [
                    (Subscriptions.main, DateTime.utc(2026, 11, 27), false),
                    ('Second', null, true),
                  ],
                );
              },
            );

            test('then Second has no windows and no reading yet.', () {
              final second = claudeIn(machine).last;

              expect([second.windows, second.readAt], [isEmpty, isNull]);
            });

            test(
              'then the status bar shows no Claude window, as Second has none yet.',
              () {
                expect(
                  [
                    for (final window in machine.remaining!)
                      if (window.vendor == AgentKind.claude) window.kind,
                  ],
                  isEmpty,
                );
              },
            );
          });
        },
      );

      group(
        'Given Main\'s account reading its week all used until Nov 27, nothing of it read yet as the server just started with no Claude chat, and Second, which no chat ran on yet,',
        () {
          late MachineWorld world;
          late int secondId;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            secondId = (await subscriptions.add('Second', 'second-token')).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Second, as Main\'s account read first says it has no room.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, secondId);
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week 40% used and its five hours all used until 12:00, and Second, which no chat ran on yet,',
        () {
          late MachineWorld world;
          late int secondId;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            secondId = (await subscriptions.add('Second', 'second-token')).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 27)),
                  fiveHoursWindow(
                    used: 100,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Second, as Main\'s five hours out leave it no room till 12:00.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, secondId);
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week 40% used, a usage limit a chat of Main\'s met holding it out until 12:00, and Second, which no chat ran on yet,',
        () {
          late MachineWorld world;
          late int secondId;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            secondId = (await subscriptions.add('Second', 'second-token')).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
            await world.machine.readProviders();
            await world.machine.room.ranOut(
              null,
              UsageWindowKind.week,
              DateTime.utc(2026, 11, 25, 12),
              chatId: null,
              at: DateTime.utc(2026, 11, 25, 9),
            );
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Second, as the limit holds Main out till 12:00 whatever its windows read.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, secondId);
            },
          );
        },
      );

      group(
        'Given Second, which no chat ran on yet, Providers opened while Main\'s account answered no window, and Main\'s account reading its week all used until Nov 27 since,',
        () {
          late MachineWorld world;
          late int secondId;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            secondId = (await subscriptions.add('Second', 'second-token')).id!;
            final accounts = GivenAccounts(
              at: () => DateTime.utc(2026, 11, 25, 8, 50),
            );
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: accounts,
            );
            await world.machine.readProviders();
            accounts.claude = [
              weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 27)),
            ];
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Second, as Main\'s account read again says it has no room.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, secondId);
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week all used until Nov 27, and Second, whose chat\'s status line labelled its week all used until Nov 30 at 08:59,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            final second = await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
            final onSecond = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(onSecond, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 8, 59)),
              'seven_day': {
                'used_percentage': 100,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 30)),
              },
            });
            await until(
              () => claudeIn(world.machine.machine).last.outUntil != null,
              what: 'Second\'s week out',
            );
          });

          test(
            'when a new chat asks which it starts on, '
            'then it\'s Main, as none has room.',
            () async {
              final starts = await world.machine.startsOn(AgentKind.claude);

              expect(starts, isNull);
            },
          );

          test(
            'when the app reads the machine, '
            'then Second\'s week is out until Nov 30, as is its whole room.',
            () {
              final second = claudeIn(world.machine.machine).last;

              expect(
                (second.weekOutUntil, second.outUntil),
                (DateTime.utc(2026, 11, 30), DateTime.utc(2026, 11, 30)),
              );
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week 40% used at 08:50, and Second, whose chat\'s status line labelled its five hours all used until 13:00 and its week 31% used at 08:59,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            final second = await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
            final onSecond = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(onSecond, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 8, 59)),
              'five_hour': {
                'used_percentage': 100,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 25, 13)),
              },
              'seven_day': {
                'used_percentage': 31,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 30)),
              },
            });
            await until(
              () => claudeIn(world.machine.machine).last.outUntil != null,
              what: 'Second\'s five hours out',
            );
          });

          test(
            'when the app reads the machine, '
            'then Second is out until 13:00 with its week\'s room, and Main has both.',
            () {
              final machine = world.machine.machine;

              expect(
                [
                  for (final each in claudeIn(machine))
                    (each.name, each.outUntil, each.weekOutUntil),
                ],
                [
                  (Subscriptions.main, null, null),
                  ('Second', DateTime.utc(2026, 11, 25, 13), null),
                ],
              );
            },
          );

          test(
            'when the app reads the machine, '
            'then Second names no window out of its week, its five hours apart (S421).',
            () {
              final second = claudeIn(world.machine.machine).last;

              expect((second.name, second.weekOutWindow), ('Second', null));
            },
          );
        },
      );

      group(
        'Given Second, whose one chat runs on it and labelled its week all used until Nov 30 at 08:59, removed, and Third added since,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            final second = await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
            );
            final onSecond = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(onSecond, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 8, 59)),
              'seven_day': {
                'used_percentage': 100,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 30)),
              },
            });
            await until(
              () => claudeIn(world.machine.machine).last.outUntil != null,
              what: 'Second\'s week out',
            );
            await subscriptions.remove(second.id!);
            await subscriptions.add('Third', 'third-token');
          });

          group('when the app watches the machine,', () {
            late Machine machine;

            setUpAll(() async {
              final events = world.watching();
              await until(
                () => switch (events.lastOrNull?.machine) {
                  final machine? => [
                    for (final each in claudeIn(machine)) each.name,
                  ].contains('Third'),
                  null => false,
                },
                what: 'Third in Providers',
              );
              machine = events.last.machine!;
            });

            test('then Claude\'s subscriptions are Main, then Third.', () {
              expect(
                [for (final each in claudeIn(machine)) each.name],
                [Subscriptions.main, 'Third'],
              );
            });

            test(
              'then Third counts no chat, has no reading, and isn\'t out of its week, none of them Second\'s.',
              () {
                final third = claudeIn(machine).last;

                expect(
                  (third.chats, third.readAt, third.outUntil),
                  (0, null, null),
                );
              },
            );
          });
        },
      );

      group(
        'Given Main\'s login naming its plan Ultra in Claude\'s config, and Second, added on Max,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final config = await Directory.systemTemp.createTemp('config.');
            addTearDown(() => config.delete(recursive: true));
            await File('${config.path}/.claude.json').writeAsString(
              jsonEncode({
                'oauthAccount': {
                  'planDisplayName': 'Ultra',
                  'organizationRateLimitTier': 'default_claude_max_20x',
                  'emailAddress': 'main@example.com',
                },
                'projects': <String, Object?>{},
              }),
            );
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            await subscriptions.add(
              'Second',
              'second-token',
              plan: SubscriptionPlan.max,
            );
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              loginPlan: () => const ClaudeProgram().loginPlanIn({
                'CLAUDE_CONFIG_DIR': config.path,
              }, null),
            );
          });

          test('when the app watches the machine as Providers opens, '
              'then Main is on Ultra, and Second on Max.', () async {
            final events = world.watching();
            await world.machine.readProviders();
            await until(
              () => events.isNotEmpty,
              what: 'the machine',
            );

            expect(
              [
                for (final each in claudeIn(events.last.machine!))
                  (each.name, each.plan),
              ],
              [
                (Subscriptions.main, SubscriptionPlan.ultra),
                ('Second', SubscriptionPlan.max),
              ],
            );
          });
        },
      );

      group(
        'Given Second, whose one chat\'s status line labelled its week 60% used at 09:00, as on Pro,',
        () {
          final weekEnds = DateTime.utc(2026, 11, 29, 4);
          late MachineWorld world;
          late int secondId;

          setUp(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            secondId = (await subscriptions.add('Second', 'second-token')).id!;
            world = await MachineWorld.start(
              now: () => DateTime.utc(2026, 11, 25, 9, 20),
              subscriptions: subscriptions,
            );
            final onPro = await world.agent(
              AgentKind.claude,
              chatId: 1,
              subscription: secondId,
            );
            world.limits(onPro, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 9)),
              'seven_day': {
                'used_percentage': 60,
                'resets_at': secondsOf(weekEnds),
              },
            });
          });

          test(
            'when another chat on it labels its week 12% used with the same reset at 09:10, as a plan raised to Max within the week gives, '
            'then Second reads 12% used at once: the newest change, not the least left.',
            () async {
              final events = world.watching();
              final raised = await world.agent(
                AgentKind.claude,
                chatId: 2,
                subscription: secondId,
              );
              world.limits(raised, {
                'at': secondsOf(DateTime.utc(2026, 11, 25, 9, 10)),
                'seven_day': {
                  'used_percentage': 12,
                  'resets_at': secondsOf(weekEnds),
                },
              });
              await until(
                () =>
                    events.lastOrNull?.machine?.providers?.any(
                      (provider) =>
                          provider.subscriptions?.any(
                            (each) =>
                                each.id == secondId &&
                                each.readAt ==
                                    DateTime.utc(2026, 11, 25, 9, 10),
                          ) ??
                          false,
                    ) ??
                    false,
                what: 'Second read at 09:10',
              );

              expect(
                windowsOf(
                  claudeIn(
                    events.last.machine!,
                  ).singleWhere((each) => each.id == secondId),
                ),
                [
                  (
                    UsageWindowKind.week,
                    12.0,
                    DateTime.utc(2026, 11, 25, 9, 10),
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        "Given Main's account reading its week all used until 11:00 and its Fable week 1% used at 08:50, and Second, a Fable chat's limit there at 08:58 holding Fable's week out until Nov 27 at 09:00, its chat's status line labelling its week 26% used at 08:59 and no Fable week,",
        () {
          final fableBack = DateTime.utc(2026, 11, 27, 9);
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            final second = await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(
                    used: 100,
                    resetsAt: DateTime.utc(2026, 11, 25, 11),
                  ),
                  modelWindow(
                    'Fable',
                    used: 1,
                    resetsAt: DateTime.utc(2026, 11, 28, 11),
                  ),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
            await world.machine.room.ranOut(
              second.id,
              UsageWindowKind.model,
              fableBack,
              chatId: null,
              at: DateTime.utc(2026, 11, 25, 8, 58),
              model: 'Fable',
            );
            final onSecond = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(onSecond, {
              'at': secondsOf(DateTime.utc(2026, 11, 25, 8, 59)),
              'seven_day': {
                'used_percentage': 26,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 30)),
              },
            });
          });

          group('when the app watches the machine as Providers opens,', () {
            late Machine machine;

            setUpAll(() async {
              final events = world.watching();
              await world.machine.readProviders();
              await until(
                () =>
                    events.lastOrNull?.machine?.providers?.any(
                      (provider) =>
                          provider.subscriptions?.every(
                            (each) => each.readAt != null,
                          ) ??
                          false,
                    ) ??
                    false,
                what: "Main's and Second's windows",
              );
              machine = events.last.machine!;
            });

            test(
              "then Second's row says Fable's own week holds it out until Nov 27 at 09:00, as its limit named, and Main's says none, its Fable week 1% used, its week out apart (A378).",
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      [each.name, each.modelsOutUntil],
                  ],
                  [
                    [Subscriptions.main, <String, DateTime>{}],
                    [
                      'Second',
                      {'Fable': fableBack},
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        "Given Main's account reading its week 40% used and its Fable week all used until Nov 28 at 11:00 at 08:50, and Second, which nothing read yet,",
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(
              builder,
              now: () => added,
            );
            await subscriptions.add('Second', 'second-token');
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
                  modelWindow(
                    'Fable',
                    used: 100,
                    resetsAt: DateTime.utc(2026, 11, 28, 11),
                  ),
                ],
                at: () => DateTime.utc(2026, 11, 25, 8, 50),
              ),
            );
          });

          group('when the app watches the machine as Providers opens,', () {
            late Machine machine;

            setUpAll(() async {
              final events = world.watching();
              await world.machine.readProviders();
              await until(
                () =>
                    events.lastOrNull?.machine?.providers?.any(
                      (provider) =>
                          provider.subscriptions?.any(
                            (each) => each.id == null && each.readAt != null,
                          ) ??
                          false,
                    ) ??
                    false,
                what: "Main's windows",
              );
              machine = events.last.machine!;
            });

            test(
              "then Main's row says Fable's own week holds it out until Nov 28 at 11:00, its reading's reset, and Second's says none, as no reading nor limit of its holds Fable out (A378).",
              () {
                expect(
                  [
                    for (final each in claudeIn(machine))
                      [each.name, each.modelsOutUntil],
                  ],
                  [
                    [
                      Subscriptions.main,
                      {'Fable': DateTime.utc(2026, 11, 28, 11)},
                    ],
                    ['Second', <String, DateTime>{}],
                  ],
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
