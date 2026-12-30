import 'dart:async';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart' show SubscribedRoom;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart' show claudeApiError;

/// A usage limit waits or moves by the owner's rules (S219; subscriptions.md,
/// The switch, at the limit; the limits page's `#rules`, limits/p1 B): X is
/// where a chat runs, Y the first other subscription that takes it, the one
/// whose week resets first first (limits/p2 A), Providers' order on a tie.
/// Main reads no five-hour window, as the owner's account
/// does; Second reads both, as on 2026-11-27. Claude's lines label the
/// window that ran out, as 2.1.332 writes them.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);
  final thirdWeekBack = DateTime.utc(2026, 11, 28, 4);

  /// Main's account: its week 50% used, and no five-hour window.
  final mainWeekOnly = [weekWindow(used: 50, resetsAt: mainWeekBack)];

  /// An account's both windows with room.
  final bothWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  /// The `terminal.run`s [world]'s hc was asked for chat [chatId], in order.
  List<Map<String, Object?>> runsFor(LimitWorld world, int chatId) => [
    for (final (method, params) in world.machine.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        params,
  ];

  /// The subscription chat [chatId]'s latest run in [world] was launched
  /// on, by its id's label: null for Main's.
  String? launchedOn(LimitWorld world, int chatId) =>
      (runsFor(world, chatId).last['labels']!
              as Map)[LaunchRecipe.subscriptionLabel]
          as String?;

  /// Waits for chat [chatId]'s move's new process in [world]: its
  /// [count]th run.
  Future<void> untilRun(LimitWorld world, int chatId, int count) => until(
    () => runsFor(world, chatId).length == count,
    what: 'its run $count',
  );

  withServerpod(
    'A usage limit\'s rules',
    (builder, _) {
      group(
        'Given Main with room and no five-hour window, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-rule3');
          });

          group(
            'when its turn stops on Second\'s five hours, resetting at 14:00,',
            () {
              late Interruption told;
              late List<AgentStop?> stops;

              setUpAll(() async {
                stops = world.stopsOf(agent.chatId);
                told = await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await untilRun(world, agent.chatId, 2);
              });

              test(
                'then its row reads no stop through its move, hc\'s error included.',
                () {
                  expect(stops.whereType<AgentStop>(), isEmpty);
                },
              );

              test(
                'then it moves to Main at once, its process restarted on Main\'s login (rule 3).',
                () {
                  expect(
                    [told.switchingTo, launchedOn(world, agent.chatId)],
                    ['Main', null],
                  );
                },
              );

              test(
                'then its limit\'s line says Second\'s five hours ran out, resetting at 14:00.',
                () {
                  final line = world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .first;

                  expect(
                    [
                      line.kind,
                      line.subscriptionLine?.subscription,
                      line.subscriptionLine?.window,
                      line.subscriptionLine?.resetsAt,
                    ],
                    [
                      ChatItemKind.limitReached,
                      'Second',
                      UsageWindowKind.fiveHours,
                      fiveHoursBack,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main with room and a five-hour window of its own, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-rule1');
          });

          group(
            'when its turn stops on Second\'s five hours, resetting at 14:00,',
            () {
              late Interruption told;

              setUpAll(() async {
                told = await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
              });

              test(
                'then it waits for Second\'s five hours, going on at 14:00 where it runs (rule 1).',
                () {
                  expect(
                    [
                      told.switchingTo,
                      told.waitsFor,
                      told.waitsOn,
                      told.goesOnAt,
                      runsFor(world, agent.chatId).length,
                    ],
                    [null, LimitWait.itsReset, 'Second', fiveHoursBack, 1],
                  );
                },
              );

              test(
                'then its row reads no stop: neither hc\'s error nor its question is one.',
                () {
                  final row = world.chats.chats.list.rowOf(agent.chatId)!;

                  expect(
                    [row.stopped, world.chats.chats.list.stopNeedingYou(row)],
                    [null, null],
                  );
                },
              );
            },
          );

          group(
            'when another chat\'s turn stops on Second\'s five hours, and Third is added, reading a five-hour window of its own, then Fourth, reading none,',
            () {
              late Interruption told;

              setUpAll(() async {
                final waiting = await world.chatOn('Second', 's219-added-5h');
                await world.limitOf(
                  waiting,
                  id: 'limit-added',
                  at: at,
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await world.add('Third', bothWithRoom);
                await world.add('Fourth', [
                  weekWindow(used: 10, resetsAt: secondWeekBack),
                ]);
                await until(
                  () =>
                      world.chats.interruptionOf(waiting.chatId)?.switchingTo !=
                      null,
                  what: 'its move',
                );
                told = world.chats.interruptionOf(waiting.chatId)!;
              });

              test(
                'then Fourth takes it, Third, with five hours of its own, skipped.',
                () {
                  expect(told.switchingTo, 'Fourth');
                },
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, Third, added after Second, with room and no five-hour window, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {
                'Second': bothWithRoom,
                'Third': [weekWindow(used: 10, resetsAt: secondWeekBack)],
              },
            );
            agent = await world.chatOn('Second', 's219-third');
          });

          test(
            'when its turn stops on Second\'s five hours, '
            'then it moves to Third, Main skipped for its five-hour window.',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

              expect(told.switchingTo, 'Third');
            },
          );
        },
      );

      group('Given Second with room, and a Claude chat on Main,', () {
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await LimitWorld.start(
            builder,
            clock: FakeClock(at),
            main: mainWeekOnly,
            others: {'Second': bothWithRoom},
          );
          agent = await world.chatOn('Main', 's219-rule2');
        });

        group(
          'when its turn stops on Main\'s week, resetting Nov 30 at 14:00,',
          () {
            late Interruption told;

            setUpAll(() async {
              told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );
              await untilRun(world, agent.chatId, 2);
            });

            test(
              'then it moves to Second at once, its process restarted on Second\'s token (rule 2).',
              () {
                expect(
                  [told.switchingTo, launchedOn(world, agent.chatId)],
                  ['Second', '${world.idOf('Second')}'],
                );
              },
            );

            test(
              'then Main\'s week is kept out until Nov 30 at 14:00, for every chat.',
              () {
                expect(
                  world.machine.machine.room.roomOf(null).weekOutUntil,
                  mainWeekBack,
                );
              },
            );
          },
        );
      });

      group(
        'Given Second with its week left and its five hours all used until 14:00, and a Claude chat on Main,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': [
                  fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: secondWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Main', 's219-move-at');
          });

          group('when its turn stops on Main\'s week,', () {
            late Interruption told;

            setUpAll(() async {
              told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );
            });

            test(
              'then it waits to move to Second as Second\'s five hours reset, at 14:00 (rule 2).',
              () {
                expect(
                  [
                    told.switchingTo,
                    told.waitsFor,
                    told.waitsOn,
                    told.goesOnAt,
                  ],
                  [null, LimitWait.moveAt, 'Second', fiveHoursBack],
                );
              },
            );
          });

          group('when the clock comes to 14:01,', () {
            setUpAll(() async {
              world.clock.moveTo(fiveHoursBack.add(const Duration(minutes: 1)));
              await untilRun(world, agent.chatId, 2);
            });

            test('then it moves to Second, its process restarted there.', () {
              expect(
                launchedOn(world, agent.chatId),
                '${world.idOf('Second')}',
              );
            });
          });
        },
      );

      group(
        'Given Second and Third with room, Third\'s week resetting Nov 28 at 04:00, before Second\'s, and a Claude chat on Main,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': bothWithRoom,
                'Third': [
                  fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: thirdWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Main', 's420-week-third');
          });

          test(
            'when its turn stops on Main\'s week, '
            'then it moves to Third at once, its process restarted on Third\'s token (limits/p2 A).',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );
              await untilRun(world, agent.chatId, 2);

              expect(
                [told.switchingTo, launchedOn(world, agent.chatId)],
                ['Third', '${world.idOf('Third')}'],
              );
            },
          );
        },
      );

      group(
        'Given Second and Third with their weeks left and their five hours all used, Second\'s until 14:00 and Third\'s until 15:00, Third\'s week resetting Nov 28 at 04:00, before Second\'s, and a Claude chat on Main,',
        () {
          final thirdFiveHoursBack = DateTime.utc(2026, 11, 27, 15);
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': [
                  fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: secondWeekBack),
                ],
                'Third': [
                  fiveHoursWindow(used: 100, resetsAt: thirdFiveHoursBack),
                  weekWindow(used: 20, resetsAt: thirdWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Main', 's420-move-at-third');
          });

          test(
            'when its turn stops on Main\'s week, '
            'then it waits to move to Third as Third\'s five hours reset, at 15:00, though Second\'s reset sooner (limits/p2 A).',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );

              expect(
                [
                  told.switchingTo,
                  told.waitsFor,
                  told.waitsOn,
                  told.goesOnAt,
                ],
                [null, LimitWait.moveAt, 'Third', thirdFiveHoursBack],
              );
            },
          );

          test(
            'when its turn stops on Main\'s week and the clock comes to 15:01, '
            'then it moves to Third, its process restarted on Third\'s token (limits/p2 A).',
            () async {
              await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );
              world.clock.moveTo(
                thirdFiveHoursBack.add(const Duration(minutes: 1)),
              );
              await untilRun(world, agent.chatId, 2);

              expect(launchedOn(world, agent.chatId), '${world.idOf('Third')}');
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, its week resetting Nov 30 at 14:00, Third with room and a five-hour window, its week resetting Nov 28 at 04:00, before Main\'s, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': bothWithRoom,
                'Third': [
                  fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: thirdWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Second', 's420-five-hours-main');
          });

          test(
            'when its turn stops on Second\'s five hours, '
            'then it moves to Main at once, Third skipped for its five-hour window (rule 3; limits/p2 A).',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await untilRun(world, agent.chatId, 2);

              expect(
                [told.switchingTo, launchedOn(world, agent.chatId)],
                ['Main', null],
              );
            },
          );
        },
      );

      group(
        'Given Main and Third with room and no five-hour window, Third\'s week resetting Nov 28 at 04:00, before Main\'s on Nov 30 at 14:00, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': bothWithRoom,
                'Third': [weekWindow(used: 20, resetsAt: thirdWeekBack)],
              },
            );
            agent = await world.chatOn('Second', 's420-five-hours-third');
          });

          test(
            'when its turn stops on Second\'s five hours, '
            'then it moves to Third at once, ahead of Main in Providers (rule 3; limits/p2 A).',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await untilRun(world, agent.chatId, 2);

              expect(
                [told.switchingTo, launchedOn(world, agent.chatId)],
                ['Third', '${world.idOf('Third')}'],
              );
            },
          );
        },
      );

      group(
        'Given Main and Third out of their five hours, until 13:00 and 14:00, Third\'s week resetting Nov 29 at 04:00 and Main\'s not read, and a Claude chat on Second whose week ran out, waiting to move to Third as its five hours reset,',
        () {
          final mainFiveHoursBack = DateTime.utc(2026, 11, 27, 13);
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late Interruption waiting;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [fiveHoursWindow(used: 100, resetsAt: mainFiveHoursBack)],
              others: {
                'Second': [weekWindow(used: 50, resetsAt: mainWeekBack)],
                'Third': [
                  fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: secondWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Second', 's420-reordered');
            waiting = await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: mainWeekBack,
              rateLimitType: 'seven_day',
            );
          });

          test(
            'when Providers reads Main\'s week, 20% used and resetting Nov 28 at 04:00, before Third\'s, '
            'then its wait is decided again, to move to Main as Main\'s five hours reset, at 13:00 (limits/p2 A).',
            () async {
              await world.readMain([
                fiveHoursWindow(used: 100, resetsAt: mainFiveHoursBack),
                weekWindow(used: 20, resetsAt: thirdWeekBack),
              ]);
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsOn !=
                    waiting.waitsOn,
                what: 'its wait decided again',
              );
              final told = world.chats.interruptionOf(agent.chatId)!;

              expect(
                [
                  waiting.waitsOn,
                  told.waitsFor,
                  told.waitsOn,
                  told.goesOnAt,
                ],
                ['Third', LimitWait.moveAt, 'Main', mainFiveHoursBack],
              );
            },
          );
        },
      );

      group(
        'Given Main with room, its week resetting Nov 30 at 14:00, Second with its week all used until Nov 28 at 04:00, and a Claude chat on Main,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          final secondBack = DateTime.utc(2026, 11, 28, 4);

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': [weekWindow(used: 100, resetsAt: secondBack)],
              },
            );
            agent = await world.chatOn('Main', 's420-reset-stays');
          });

          test(
            'when the clock comes to Nov 28 at 04:01 and Second has its week again, '
            'then the chat stays on Main, its process never restarted (limits/p2 A).',
            () async {
              world.clock.moveTo(secondBack.add(const Duration(minutes: 1)));
              await until(
                () =>
                    world.machine.machine.machine.providers
                        ?.singleWhere(
                          (provider) => provider.vendor == AgentKind.claude,
                        )
                        .subscriptions
                        ?.any(
                          (row) =>
                              row.id == world.idOf('Second') &&
                              row.weekOutUntil == null,
                        ) ??
                    false,
                what: 'Second\'s week again',
              );

              expect(
                [
                  world.subscriptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                ],
                ['Main', 1],
              );
            },
          );
        },
      );

      group(
        'Given Second with its week all used until Nov 29 at 04:00, and three Claude chats on Main,',
        () {
          late LimitWorld world;
          late List<({String agentId, int chatId, String path})> agents;
          late List<Interruption> told;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': [
                  fiveHoursWindow(used: 10, resetsAt: fiveHoursBack),
                  weekWindow(used: 100, resetsAt: secondWeekBack),
                ],
              },
            );
            agents = [
              for (final session in [
                's219-room-a',
                's219-room-b',
                's219-room-c',
              ])
                await world.chatOn('Main', session),
            ];
            told = [
              for (final (index, agent) in agents.indexed)
                await world.limitOf(
                  agent,
                  id: 'limit-$index',
                  at: at,
                  resetsAt: mainWeekBack,
                  rateLimitType: 'seven_day',
                ),
            ];
          });

          test(
            'when their turns stop on Main\'s week, '
            'then each waits for room until the first week known to reset, Second\'s, naming none (rule 4).',
            () {
              expect(
                [
                  for (final each in told)
                    (each.waitsFor, each.waitsOn, each.goesOnAt),
                ],
                [
                  for (final _ in told) (LimitWait.room, null, secondWeekBack),
                ],
              );
            },
          );

          group(
            'when their turns stopped on Main\'s week, and the clock comes past Nov 29 at 04:00, Second\'s reset,',
            () {
              setUpAll(() async {
                world.clock.moveTo(
                  secondWeekBack.add(const Duration(minutes: 5)),
                );
                for (final agent in agents) {
                  await untilRun(world, agent.chatId, 2);
                }
              });

              test(
                'then all three move to Second, the first room that came (rule 5).',
                () {
                  expect(
                    [
                      for (final agent in agents)
                        launchedOn(world, agent.chatId),
                    ],
                    [for (final _ in agents) '${world.idOf('Second')}'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second with its week all used until Nov 29 at 04:00, and two Claude chats on Main whose turns stopped on Main\'s week,',
        () {
          late LimitWorld world;
          late List<({String agentId, int chatId, String path})> agents;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {
                'Second': [weekWindow(used: 100, resetsAt: secondWeekBack)],
              },
            );
            agents = [
              for (final session in ['s219-added-a', 's219-added-b'])
                await world.chatOn('Main', session),
            ];
            for (final (index, agent) in agents.indexed) {
              await world.limitOf(
                agent,
                id: 'limit-$index',
                at: at,
                resetsAt: mainWeekBack,
                rateLimitType: 'seven_day',
              );
            }
          });

          group('when you add Third, with room,', () {
            setUpAll(() async {
              await world.add('Third', bothWithRoom);
              for (final agent in agents) {
                await untilRun(world, agent.chatId, 2);
              }
            });

            test('then both move to Third (limits n4).', () {
              expect(
                [for (final agent in agents) launchedOn(world, agent.chatId)],
                [for (final _ in agents) '${world.idOf('Third')}'],
              );
            });
          });
        },
      );

      group(
        'Given Main\'s week kept out until Nov 30 at 14:00 by a limit a server before a restart met at 09:00, Main\'s account read since only at that second, its week half used, and a Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
              kept: [
                SubscriptionLimit(
                  vendor: AgentKind.claude,
                  subscriptionId: null,
                  window: UsageWindowKind.week,
                  until: mainWeekBack,
                  // No figures since: an account read at that second never
                  // reads as room again (S539).
                  at: at,
                ),
              ],
            );
            agent = await world.chatOn('Second', 's219-restart');
          });

          test(
            'when its turn stops on Second\'s five hours, '
            'then it waits for Second\'s five hours, moving onto no week that is out (06:26).',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

              expect(
                [told.switchingTo, told.waitsFor, runsFor(world, agent.chatId)],
                [null, LimitWait.itsReset, hasLength(1)],
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and two Claude chats on Second, its five hours 99% used until 13:00, one\'s turn stopped on a line of Second\'s five hours resetting at 13:00, the other\'s question showing "You\'ve hit your 5-hour limit" first,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) other;
          var run = 0;

          setUp(() async {
            run++;
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {
                'Second': [
                  fiveHoursWindow(
                    used: 99,
                    resetsAt: DateTime.utc(2026, 11, 27, 13),
                  ),
                  weekWindow(used: 20, resetsAt: secondWeekBack),
                ],
              },
            );
            final first = await world.chatOn('Second', 's219-first-$run');
            other = await world.chatOn('Second', 's219-other-$run');
            await world.limitOf(
              first,
              id: 'limit',
              at: at,
              resetsAt: DateTime.utc(2026, 11, 27, 13),
              rateLimitType: 'five_hour',
            );
            final terminals = world.chats.chats.terminals;
            terminals.onKeys = (terminal, keys) {
              if (terminal == other.agentId) {
                terminals.screens[terminal] = claudeHeldScreen();
              }
            };
            terminals.screens[other.agentId] = claudeLimitScreen(
              [stopAndWait, waitHere],
              said: '● You\'ve hit your 5-hour limit · resets 1pm',
            );
            await world.chats.status(other.agentId, 'blocked');
            await until(
              () => world.chats.interruptionOf(other.chatId)?.waitsFor != null,
              what: 'the other\'s limit from its question',
            );
          });

          test(
            'when the other\'s line then says its five hours reset at 11:00, and the server starts again at 11:01, '
            'then Second\'s five hours read out until 13:00, the first chat\'s limit still holding them.',
            () async {
              await world.chats.writes(other.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your 5-hour limit',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: DateTime.utc(2026, 11, 27, 11),
                  rateLimitType: 'five_hour',
                ),
              ]);
              // Its report, not its row, which says when Second is back
              // (S855): at 13:00, as the first chat's limit holds it.
              await until(
                () async =>
                    (await SubscriptionLimit.db.find(
                      builder.build(),
                      where: (t) => t.chatId.equals(other.chatId),
                    )).any(
                      (report) =>
                          report.until == DateTime.utc(2026, 11, 27, 11),
                    ),
                what: 'the other\'s line correcting its limit',
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 11, 1));
              final again = await world.machineAgain();

              expect(
                again.machine.room
                    .roomOf(world.idOf('Second'))
                    .fiveHoursOutUntil,
                DateTime.utc(2026, 11, 27, 13),
              );
            },
          );

          test(
            'when the other\'s line then says its five hours reset at 13:30, the other chat is deleted, and the server starts again at 11:01, '
            'then Second\'s five hours read out until 13:30, the deleted chat\'s corrected report still holding them.',
            () async {
              await world.chats.writes(other.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your 5-hour limit',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: DateTime.utc(2026, 11, 27, 13, 30),
                  rateLimitType: 'five_hour',
                ),
              ]);
              await until(
                () =>
                    world.chats.interruptionOf(other.chatId)?.resetsAt ==
                    DateTime.utc(2026, 11, 27, 13, 30),
                what: 'the other\'s line correcting its limit',
              );
              await world.chats.chats.agents.forget([other.chatId]);
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 11, 1));
              final again = await world.machineAgain();

              expect(
                again.machine.room
                    .roomOf(world.idOf('Second'))
                    .fiveHoursOutUntil,
                DateTime.utc(2026, 11, 27, 13, 30),
              );
            },
          );
        },
      );

      group(
        'Given Second with its week left, and a Claude chat on Main, its five hours 99% used until 13:00,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;
          final firstReset = DateTime.utc(2026, 11, 27, 13);

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [fiveHoursWindow(used: 99, resetsAt: firstReset)],
              others: {
                'Second': [fiveHoursWindow(used: 10, resetsAt: fiveHoursBack)],
              },
            );
            agent = await world.chatOn('Main', 's219-later-reading');
          });

          group(
            'when its turn stops on Main\'s five hours, its limit naming 13:00, Main\'s account then reads them all used until 14:00, and the clock comes to 13:01,',
            () {
              late Interruption? told;
              late List<String> typed;

              setUpAll(() async {
                await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: firstReset,
                  rateLimitType: 'five_hour',
                );
                await world.chats.status(agent.agentId, 'idle');
                world.clock.moveTo(at.add(const Duration(minutes: 1)));
                await world.readMain([
                  fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
                ]);
                world.clock.moveTo(firstReset.add(const Duration(minutes: 1)));
                await until(
                  () =>
                      world.chats.interruptionOf(agent.chatId)?.goesOnAt ==
                          fiveHoursBack ||
                      world.chats.typedInto(agent.agentId).isNotEmpty,
                  what: 'its longer wait or a resume',
                );
                told = world.chats.interruptionOf(agent.chatId);
                typed = [...world.chats.typedInto(agent.agentId)];
              });

              test(
                'then it waits for Main\'s five hours until 14:00, as Main\'s account reads them.',
                () {
                  expect(
                    [told?.waitsFor, told?.goesOnAt],
                    [LimitWait.itsReset, fiveHoursBack],
                  );
                },
              );

              test('then nothing is typed into it at 13:01.', () {
                expect(typed, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given Main and Second, each with its week left, and a Claude chat on Main,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 99, resetsAt: mainWeekBack)],
              others: {
                'Second': [weekWindow(used: 99, resetsAt: secondWeekBack)],
              },
            );
            agent = await world.chatOn('Main', 's219-move-holds');
          });

          group(
            'when its turn stops on Main\'s week, its question\'s wait option taken slowly, and Second\'s week runs out before its move is claimed,',
            () {
              late Interruption told;

              setUpAll(() async {
                final terminals = world.chats.chats.terminals;
                terminals.screens[agent.agentId] = claudeLimitScreen(
                  [stopAndWait, waitHere],
                  said: '● You\'ve hit your weekly limit',
                );
                final keyCame = Completer<void>();
                final keyTakes = Completer<void>();
                addTearDown(() {
                  if (!keyTakes.isCompleted) keyTakes.complete();
                });
                terminals.onKeys = (terminal, keys) async {
                  if (terminal != agent.agentId || keyCame.isCompleted) return;
                  keyCame.complete();
                  await keyTakes.future;
                  terminals.screens[terminal] = claudeHeldScreen();
                };
                await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: mainWeekBack,
                  rateLimitType: 'seven_day',
                );
                await untilDone(
                  keyCame.future,
                  'the wait option\'s key pressed',
                );
                // Another chat's report of Second's week, as a teammate's.
                await world.machine.machine.room.ranOut(
                  world.idOf('Second'),
                  UsageWindowKind.week,
                  secondWeekBack,
                  chatId: null,
                  at: at,
                );
                keyTakes.complete();
                await until(
                  () =>
                      world.chats.interruptionOf(agent.chatId)?.waitsFor ==
                      LimitWait.room,
                  what: 'its move held as a wait for room',
                );
                await until(
                  () => world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .any((line) => line.id.startsWith('answer:')),
                  what: 'its answer\'s line',
                );
                told = world.chats.interruptionOf(agent.chatId)!;
              });

              test('then it stays on Main.', () {
                expect(world.subscriptionOf(agent.chatId), 'Main');
              });

              test(
                'then its answer is kept, and its next try comes as long past the first week known to reset as Claude takes to go on by itself.',
                () {
                  expect(
                    [told.answeredAt, told.nextTryAt],
                    [
                      isNotNull,
                      told.goesOnAt!.add(world.chats.resume.goesOnWithin),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week all used, and a Claude chat on Second, its five hours reading a reset at 13:00 and its week all used until Nov 29,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
              others: {
                'Second': [
                  fiveHoursWindow(
                    used: 99,
                    resetsAt: DateTime.utc(2026, 11, 27, 13),
                  ),
                  weekWindow(used: 100, resetsAt: secondWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Second', 's219-labelled-reset');
          });

          test(
            'when its turn stops on a line labelling its five hours with no reset, '
            'then its limit line resets at 13:00, as its five hours read, not as its week.',
            () async {
              await world.chats.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your 5-hour limit',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  rateLimitType: 'five_hour',
                ),
              ]);
              await world.chats.status(agent.agentId, 'error');
              await until(
                () => world.chats.interruptionOf(agent.chatId) != null,
                what: 'its limit',
              );

              expect(
                world.chats.chats.agents
                    .switchLinesOf(agent.chatId)
                    .where((line) => line.kind == ChatItemKind.limitReached)
                    .single
                    .subscriptionLine
                    ?.resetsAt,
                DateTime.utc(2026, 11, 27, 13),
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week all used, and a Claude chat on Second, its five hours 99% used until 09:01,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;
          final soon = DateTime.utc(2026, 11, 27, 9, 1);

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
              others: {
                'Second': [fiveHoursWindow(used: 99, resetsAt: soon)],
              },
            );
            agent = await world.chatOn('Second', 's219-corrected-hold');
          });

          test(
            'when its question shows first, naming no window, its line then says its five hours reset at 09:01, and the clock comes past 09:01, '
            'then new chats start on Second again: the hold its question gave went with its line.',
            () async {
              final terminals = world.chats.chats.terminals;
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor != null,
                what: 'its limit from its question',
              );
              await world.chats.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your 5-hour limit',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: soon,
                  rateLimitType: 'five_hour',
                ),
              ]);
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.window ==
                    UsageWindowKind.fiveHours,
                what: 'its line\'s window',
              );
              world.clock.moveTo(soon.add(const Duration(seconds: 1)));

              expect(
                await world.machine.machine.startsOn(AgentKind.claude),
                world.idOf('Second'),
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and a Claude chat on Second whose turn stopped on Second\'s five hours,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-held');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          test(
            'when you resume all now, '
            'then it is left out: its limit holds it (the page\'s `#wait`, rule 4).',
            () async {
              final tried = await world.chats.resume.resumeAll();

              expect(
                [tried, world.chats.typedInto(agent.agentId)],
                [isEmpty, isEmpty],
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and a Claude chat on Second whose turn stopped on Second\'s five hours, its question answered,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-resume');
            final terminals = world.chats.chats.terminals;
            terminals.onKeys = (terminal, keys) {
              if (terminal == agent.agentId && keys.single == '2') {
                terminals.screens[terminal] = claudeHeldScreen();
              }
            };
            terminals.screens[agent.agentId] = claudeLimitScreen([
              stopAndWait,
              waitHere,
              upgradePlan,
            ]);
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
            await until(
              () => world.chats.chats.agents
                  .switchLinesOf(agent.chatId)
                  .any((line) => line.id.startsWith('answer:')),
              what: 'its answer',
            );
            await world.chats.status(agent.agentId, 'idle');
          });

          test(
            'when you resume it, '
            'then it is tried at once, as you may know better (S219).',
            () async {
              await world.chats.resume.resumeNow(agent.chatId);
              await until(
                () => world.chats.typedInto(agent.agentId).isNotEmpty,
                what: 'its resume',
              );

              expect(world.chats.typedInto(agent.agentId), [resumeNote]);
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and a Claude chat on Second whose turn stopped at 09:00 on a line of Second\'s five hours resetting at 11:00, its question answered,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;
          final firstReset = DateTime.utc(2026, 11, 27, 11);
          var run = 0;

          /// The first limit's line, as Claude wrote it at 09:00.
          String firstLine() => claudeApiError(
            'limit',
            'You\'ve hit your limit · resets ${firstReset.toIso8601String()}',
            at,
            error: 'rate_limit',
            apiError: 'usage_limit_reached',
            resetsAt: firstReset,
            rateLimitType: 'five_hour',
          );

          /// Whether chat [chatId]'s limit took an earlier limit's line read
          /// again, or its reset was rewritten from [reset].
          bool earlierRead(int chatId, DateTime reset) =>
              world.chats.logLines.any(
                (line) => line.contains('reads an earlier usage limit again'),
              ) ||
              world.chats.interruptionOf(chatId)?.resetsAt != reset;

          setUp(() async {
            run++;
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 'l239-replay-$run');
            final terminals = world.chats.chats.terminals;
            terminals.onKeys = (terminal, keys) {
              if (terminal == agent.agentId && keys.single == '2') {
                terminals.screens[terminal] = claudeHeldScreen();
              }
            };
            terminals.screens[agent.agentId] = claudeLimitScreen([
              stopAndWait,
              waitHere,
            ]);
            await world.chats.writes(agent.path, [firstLine()]);
            await world.chats.status(agent.agentId, 'error');
            await until(
              () => world.chats.chats.agents
                  .switchLinesOf(agent.chatId)
                  .any((line) => line.id.startsWith('answer:')),
              what: 'its answer',
            );
            await world.chats.status(agent.agentId, 'idle');
          });

          test(
            'when you resume it at 10:00, its turn stops again at 10:01 on a line of Second\'s five hours resetting at 13:00, and its first line is read again, '
            'then it holds its limit of 10:01 still, and Second\'s five hours read out until 13:00 (server-reviewer\'s probe, S219 round 4).',
            () async {
              final terminals = world.chats.chats.terminals;
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 10));
              await world.chats.resume.resumeNow(agent.chatId);
              await until(
                () => world.chats.typedInto(agent.agentId).isNotEmpty,
                what: 'its resume',
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 10, 1));
              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              await world.limitOf(
                agent,
                id: 'limit-again',
                at: DateTime.utc(2026, 11, 27, 10, 1),
                resetsAt: DateTime.utc(2026, 11, 27, 13),
                rateLimitType: 'five_hour',
              );
              await world.chats.writes(agent.path, [firstLine()]);
              await until(
                () => earlierRead(agent.chatId, DateTime.utc(2026, 11, 27, 13)),
                what: 'its first line read again',
              );

              final held = world.chats.interruptionOf(agent.chatId)!;
              expect(
                [
                  held.lastAt,
                  held.resetsAt,
                  world.machine.machine.room
                      .roomOf(world.idOf('Second'))
                      .fiveHoursOutUntil,
                ],
                [
                  DateTime.utc(2026, 11, 27, 10, 1),
                  DateTime.utc(2026, 11, 27, 13),
                  DateTime.utc(2026, 11, 27, 13),
                ],
              );
            },
          );

          test(
            'when you resume it at 10:00 and its turn gets through, its question then shows at 12:00 naming its 5-hour limit, and its first line is read again, '
            'then it holds its limit of 12:00 still, and Second\'s five hours read out until 14:00, as their reading resets.',
            () async {
              final terminals = world.chats.chats.terminals;
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 10));
              await world.chats.resume.resumeNow(agent.chatId);
              await until(
                () => world.chats.typedInto(agent.agentId).isNotEmpty,
                what: 'its resume',
              );
              await world.chats.writes(agent.path, [
                claudePrompt('p2', resumeNote, DateTime.utc(2026, 11, 27, 10)),
                claudeReply(
                  'r2',
                  'Done.',
                  DateTime.utc(2026, 11, 27, 10, 0, 5),
                  tokens: 10,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 27, 10, 0, 6)),
              ]);
              await until(
                () => world.chats.interruptionOf(agent.chatId) == null,
                what: 'its turn through',
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 12));
              terminals.screens[agent.agentId] = claudeLimitScreen(
                [stopAndWait, waitHere],
                said: '● You\'ve hit your 5-hour limit · resets 2pm',
              );
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 27, 12),
                what: 'its limit from its question',
              );
              await world.chats.writes(agent.path, [firstLine()]);
              await until(
                () => earlierRead(agent.chatId, fiveHoursBack),
                what: 'its first line read again',
              );

              final held = world.chats.interruptionOf(agent.chatId)!;
              expect(
                [
                  held.lastAt,
                  held.resetsAt,
                  world.machine.machine.room
                      .roomOf(world.idOf('Second'))
                      .fiveHoursOutUntil,
                ],
                [DateTime.utc(2026, 11, 27, 12), fiveHoursBack, fiveHoursBack],
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and an idle Claude chat on Second,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-compact');
          });

          group(
            'when Ruddr\'s `/compact` goes in, and Claude\'s screen shows its question over "Error during compaction: You\'ve hit your 5-hour limit", hc saying it is blocked, and its wait option is taken,',
            () {
              late Interruption told;
              late List<String> typed;
              late AgentStop? stopWhileAsked;

              setUpAll(() async {
                final terminals = world.chats.chats.terminals;
                terminals.onKeys = (terminal, keys) {
                  if (terminal == agent.agentId && keys.single == '2') {
                    terminals.screens[terminal] = claudeHeldScreen();
                  }
                };
                await world.chats.compact(agent.chatId);
                await until(
                  () =>
                      world.chats.typedInto(agent.agentId).contains('/compact'),
                  what: 'its /compact',
                );
                terminals.screens[agent.agentId] = claudeLimitScreen(
                  [stopAndWait, waitHere, upgradePlan],
                  said:
                      '  ⎿  Error during compaction: You\'ve hit your 5-hour '
                      'limit · resets 2pm',
                );
                await world.chats.status(agent.agentId, 'blocked');
                await until(
                  () => world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .any((line) => line.id.startsWith('answer:')),
                  what: 'its answer',
                );
                told = world.chats.interruptionOf(agent.chatId)!;
                stopWhileAsked = world.chats.chats.list
                    .rowOf(agent.chatId)
                    ?.stopped;
                await world.chats.status(agent.agentId, 'idle');
                typed = [...world.chats.typedInto(agent.agentId)];
              });

              test(
                'then its limit is Second\'s five hours, waited for where it runs.',
                () {
                  expect(
                    [told.window, told.waitsFor, told.waitsOn, told.goesOnAt],
                    [
                      UsageWindowKind.fiveHours,
                      LimitWait.itsReset,
                      'Second',
                      fiveHoursBack,
                    ],
                  );
                },
              );

              test(
                'then no `/compact` goes in again while Second\'s five hours are out.',
                () {
                  expect(
                    typed.where((text) => text == '/compact'),
                    hasLength(1),
                  );
                },
              );

              test(
                'then its row read no stop while its question showed.',
                () {
                  expect(stopWhileAsked, isNull);
                },
              );

              group(
                'and the clock then comes past 14:00, Second\'s five hours back,',
                () {
                  setUpAll(() async {
                    world.clock.moveTo(
                      fiveHoursBack.add(const Duration(seconds: 30)),
                    );
                    await until(
                      () =>
                          world.chats
                              .typedInto(agent.agentId)
                              .where((text) => text == '/compact')
                              .length ==
                          2,
                      what: 'its /compact again',
                    );
                  });

                  test(
                    'then its `/compact` goes in again, as Claude\'s wait went on without it.',
                    () {
                      expect(
                        world.chats
                            .typedInto(agent.agentId)
                            .where((text) => text == '/compact'),
                        hasLength(2),
                      );
                    },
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
