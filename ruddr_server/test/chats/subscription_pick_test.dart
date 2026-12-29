import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show MoveKind;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/restart_words.dart' show clockWords;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/subscriptions.dart';
import '../team/support/team_support.dart'
    show agentError, failureOf, runOf, teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A chat moved to another subscription by your pick (S221;
/// subscriptions.md, Pin a subscription; the limits page's `#pin`): it
/// moves at its next rest, its session, model and effort as they ran,
/// through the same restart a limit's switch takes; one a usage limit
/// holds moves at once, its hold ended. A subscription with no week left
/// is refused with its reset. A coordinator moves its member with
/// `ruddr agent pick <name> --subscription <name>`.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);

  /// Main's account: its week 50% used, and no five-hour window.
  final mainWeekOnly = [weekWindow(used: 50, resetsAt: mainWeekBack)];

  /// An account's both windows with room.
  final bothWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  /// Claude's subscriptions in [world]'s Providers, Main first.
  List<ProviderSubscription> claudeRowOf(LimitWorld world) => world
      .machine
      .machine
      .machine
      .providers!
      .singleWhere((row) => row.vendor == AgentKind.claude)
      .subscriptions!;

  /// The `terminal.run`s [world]'s hc was asked for chat [chatId], in order.
  List<Map<String, Object?>> runsFor(LimitWorld world, int chatId) => [
    for (final (method, params) in world.machine.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        params,
  ];

  /// The terminal [world]'s hc made for chat [chatId]'s latest run.
  String latestTerminalOf(LimitWorld world, int chatId) => world
      .machine
      .terminals
      .records
      .entries
      .lastWhere(
        (entry) => (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
      )
      .key;

  /// The values [argv] gives [flags], in order.
  List<String> flagsOf(List<String> argv, List<String> flags) => [
    for (final flag in flags) argv[argv.indexOf(flag) + 1],
  ];

  /// Chat [chatId]'s subscription lines in [agents], oldest first: each
  /// one's kind, the subscription it names, whether a pick's, by whom,
  /// and the model and effort a switch's came back on.
  List<(ChatItemKind?, String?, bool?, String?, String?, String?)> linesOf(
    List<ChatItem> lines,
  ) => [
    for (final line in lines)
      (
        line.kind,
        line.subscriptionLine?.subscription,
        line.subscriptionLine?.picked,
        line.subscriptionLine?.by,
        line.subscriptionLine?.runsOn?.model,
        line.subscriptionLine?.runsOn?.effort,
      ),
  ];

  withServerpod(
    'A chat moved to another subscription by a pick',
    (builder, _) {
      group(
        'Given Main with room and no five-hour window, and a Claude chat on Second, on opus at high effort, whose turn runs,',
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
            agent = await world.chatOn(
              'Second',
              's221-pick',
              model: 'opus',
              effort: 'high',
            );
            await world.chats.status(agent.agentId, 'working');
          });

          group(
            'when you pick Main for it, and then its turn ends, its new process reporting in,',
            () {
              late (int, MoveKind?, String?, String?) meanwhile;
              late ChatListRow? relaunching;
              late Map<String, Object?> restart;
              late List<ChatItem> lines;
              late ChatListRow? row;

              setUpAll(() async {
                final agents = world.chats.chats.agents;
                await agents.pickSubscription(agent.chatId, null);
                await until(
                  () =>
                      world.chats.chats.list
                          .rowOf(agent.chatId)
                          ?.subscriptionPick ==
                      Subscriptions.main,
                  what: 'its row\'s pick',
                );
                final waiting = world.chats.chats.list.rowOf(agent.chatId);
                meanwhile = (
                  runsFor(world, agent.chatId).length,
                  agents.recordOf(agent.chatId)?.openMove?.kind,
                  waiting?.subscription,
                  waiting?.subscriptionPick,
                );
                world.machine.terminals.onRun = (_) {
                  relaunching = world.chats.chats.list.rowOf(agent.chatId);
                };
                world.machine.terminals.status(agent.agentId, 'idle');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its relaunch\'s run',
                );
                restart = runsFor(world, agent.chatId).last;
                await world.chats.status(
                  latestTerminalOf(world, agent.chatId),
                  'idle',
                );
                await until(
                  () => agents
                      .switchLinesOf(agent.chatId)
                      .any(
                        (line) =>
                            line.kind == ChatItemKind.switchedSubscription,
                      ),
                  what: 'its switch\'s line',
                );
                lines = agents.switchLinesOf(agent.chatId);
                await until(
                  () => agents.chat(agent.chatId)?.subscriptionPickedAt == null,
                  what: 'its pick taken',
                );
                await until(
                  () =>
                      world.chats.chats.list
                          .rowOf(agent.chatId)
                          ?.subscriptionPick ==
                      null,
                  what: 'its row told',
                );
                row = world.chats.chats.list.rowOf(agent.chatId);
              });

              test(
                'then while its turn ran, it ran on Second, not relaunched, its row naming Main as its pick.',
                () {
                  expect(meanwhile, (1, null, 'Second', Subscriptions.main));
                },
              );

              test(
                'then as its new process starts, its row still names Main as its pick, its switch under way.',
                () {
                  expect(relaunching?.subscriptionPick, Subscriptions.main);
                },
              );

              test(
                'then once its turn ends, its process restarts on Main\'s login, resuming its session on opus at high effort.',
                () {
                  final argv = (restart['argv']! as List).cast<String>();

                  expect(
                    [
                      (restart['labels']!
                          as Map)[LaunchRecipe.subscriptionLabel],
                      flagsOf(argv, ['--resume', '--model', '--effort']),
                    ],
                    [
                      null,
                      ['s221-pick', 'opus', 'high'],
                    ],
                  );
                },
              );

              test(
                'then its lines say it moves to Main at its next rest, by you, then that it switched to Main, on opus at high effort.',
                () {
                  expect(linesOf(lines), [
                    (
                      ChatItemKind.subscriptionChoice,
                      Subscriptions.main,
                      true,
                      null,
                      null,
                      null,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      Subscriptions.main,
                      null,
                      null,
                      'opus',
                      'high',
                    ),
                  ]);
                },
              );

              test('then its row runs on Main, no pick waiting.', () {
                expect(
                  (row?.subscription, row?.subscriptionPick),
                  (Subscriptions.main, null),
                );
              });
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, Third kept with room, and a Claude chat on Second whose turn runs, with Third picked for it,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom, 'Third': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's221-pick-then-limit');
            await world.chats.status(agent.agentId, 'working');
            await world.chats.chats.agents.pickSubscription(
              agent.chatId,
              world.idOf('Third'),
            );
          });

          group(
            'when its turn stops on Second\'s week, resetting Nov 29 at 04:00, and its new process reports in,',
            () {
              late List<String> switching;
              late Map<String, Object?> restart;
              late List<ChatItem> lines;

              setUpAll(() async {
                final told = <String>[];
                final watch = world.chats.chats.list.changes.listen((event) {
                  if (event.row case final row?
                      when row.chatId == agent.chatId) {
                    if (row.interruption?.switchingTo case final to?) {
                      told.add(to);
                    }
                  }
                });
                addTearDown(watch.cancel);
                await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: secondWeekBack,
                  rateLimitType: 'seven_day',
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its move\'s run',
                );
                restart = runsFor(world, agent.chatId).last;
                await world.chats.status(
                  latestTerminalOf(world, agent.chatId),
                  'idle',
                );
                final agents = world.chats.chats.agents;
                await until(
                  () => agents
                      .switchLinesOf(agent.chatId)
                      .any(
                        (line) =>
                            line.kind == ChatItemKind.switchedSubscription,
                      ),
                  what: 'its switch\'s line',
                );
                lines = agents.switchLinesOf(agent.chatId);
                switching = List.of(told);
              });

              test(
                'then it moves to Third at once, as picked, its process restarted on Third\'s token.',
                () {
                  expect(
                    (restart['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                    '${world.idOf('Third')}',
                  );
                },
              );

              test(
                'then its row says it switches to Third alone, never to Main, which its rules would take.',
                () {
                  expect(switching.toSet(), {'Third'});
                },
              );

              test(
                'then its lines say you picked Third, Second\'s week ran out, then it switched to Third.',
                () {
                  expect(
                    [
                      for (final line in lines)
                        (line.kind, line.subscriptionLine?.subscription),
                    ],
                    [
                      (ChatItemKind.subscriptionChoice, 'Third'),
                      (ChatItemKind.limitReached, 'Second'),
                      (ChatItemKind.switchedSubscription, 'Third'),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second with its week all used until Nov 29 at 04:00, and a Claude chat on Main,',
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
                  fiveHoursWindow(used: 10, resetsAt: fiveHoursBack),
                  weekWindow(used: 100, resetsAt: secondWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Main', 's221-no-week');
          });

          test(
            'when you pick Second for it, '
            'then it\'s refused with Second\'s reset, its chat staying on Main with no line.',
            () async {
              final agents = world.chats.chats.agents;

              final failure = await failureOf(
                () => agents.pickSubscription(
                  agent.chatId,
                  world.idOf('Second'),
                ),
              );

              expect(
                [
                  failure,
                  world.subscriptionOf(agent.chatId),
                  agents.switchLinesOf(agent.chatId),
                ],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'Second has no week left until '
                    '${clockWords(secondWeekBack.toLocal(), now: at.toLocal())}',
                  ),
                  Subscriptions.main,
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when you pick Second for it, '
            'then the refusal\'s words for you hold Second\'s reset as its instant, for your own clock to write.',
            () async {
              final failure = await failureOf(
                () => world.chats.chats.agents.pickSubscription(
                  agent.chatId,
                  world.idOf('Second'),
                ),
              );

              expect(
                failure,
                isA<AgentException>()
                    .having(
                      (error) => error.says,
                      'says',
                      'Second has no week left until {at}.',
                    )
                    .having((error) => error.at, 'at', secondWeekBack),
              );
            },
          );

          test(
            'when Providers reads, '
            'then it has Second out of its week until Nov 29 at 04:00, as its refused pick names it (S421).',
            () async {
              await world.machine.machine.readProviders();

              final second = claudeRowOf(world).last;
              expect(
                (second.name, second.weekOutUntil, second.weekOutWindow),
                ('Second', secondWeekBack, RoomWindow.week),
              );
            },
          );
        },
      );

      group(
        'Given Main and Second with room, a Claude chat on Second whose turn stopped at 09:00 on a usage limit naming neither its window nor its reset, and a Claude chat on Main,',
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
            final onSecond = await world.chatOn('Second', 's421-stopped');
            agent = await world.chatOn('Main', 's421-picks');
            await world.limitOf(
              onSecond,
              id: 'limit',
              at: at,
              resetsAt: null,
              rateLimitType: null,
            );
          });

          test(
            'when you pick Second for the chat on Main, '
            'then it\'s refused naming Second\'s week, out until 09:15, its chat staying on Main (S421).',
            () async {
              final failure = await failureOf(
                () => world.chats.chats.agents.pickSubscription(
                  agent.chatId,
                  world.idOf('Second'),
                ),
              );

              expect(
                [failure, world.subscriptionOf(agent.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'Second has no week left until '
                    '${clockWords(DateTime.utc(2026, 11, 27, 9, 15).toLocal(), now: at.toLocal())}',
                  ),
                  Subscriptions.main,
                ],
              );
            },
          );

          test(
            'when Providers reads, '
            'then it has Second out of its week until 09:15, as its refused pick names it (S421).',
            () async {
              await world.machine.machine.readProviders();

              final second = claudeRowOf(world).last;
              expect(
                (second.name, second.weekOutUntil, second.weekOutWindow),
                ('Second', DateTime.utc(2026, 11, 27, 9, 15), RoomWindow.week),
              );
            },
          );
        },
      );

      group(
        'Given Main with room and a five-hour window of its own, and a Claude chat on Second whose turn stopped on Second\'s five hours, resetting at 14:00, waiting for them where it runs (rule 1),',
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
            agent = await world.chatOn('Second', 's221-pick-held');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          group('when you pick Main for it, its new process reporting in,', () {
            late Interruption? switching;
            late List<ChatItem> lines;

            setUpAll(() async {
              world.machine.terminals.onRun = (_) {
                switching = world.chats.interruptionOf(agent.chatId);
              };
              final agents = world.chats.chats.agents;
              await agents.pickSubscription(agent.chatId, null);
              await until(
                () => runsFor(world, agent.chatId).length == 2,
                what: 'its move\'s run',
              );
              await world.chats.status(
                latestTerminalOf(world, agent.chatId),
                'idle',
              );
              await until(
                () => agents
                    .switchLinesOf(agent.chatId)
                    .any(
                      (line) => line.kind == ChatItemKind.switchedSubscription,
                    ),
                what: 'its switch\'s line',
              );
              lines = agents.switchLinesOf(agent.chatId);
            });

            test(
              'then it moves to Main at once, its hold ended as a limit\'s switch ends it, its process restarted on Main\'s login.',
              () {
                expect(
                  [
                    switching?.switchingTo,
                    (runsFor(world, agent.chatId).last['labels']!
                        as Map)[LaunchRecipe.subscriptionLabel],
                  ],
                  [Subscriptions.main, null],
                );
              },
            );

            test(
              'then its lines say Second\'s five hours ran out, it waited for them, you picked Main, then it switched to Main, once.',
              () {
                expect(
                  [for (final line in lines) line.kind],
                  [
                    ChatItemKind.limitReached,
                    ChatItemKind.limitWait,
                    ChatItemKind.subscriptionChoice,
                    ChatItemKind.switchedSubscription,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer on Claude, its turn ended, idle, on Main, and Second kept,',
        () {
          late PauseWorld world;
          late int second;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add(
              'Second',
              'sk-ant-oat01-second-made-up',
            )).id!;
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            coordinator = await claudeIn(
              world,
              session: 's221-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's221-member',
            );
          });

          group(
            'when its coordinator moves it to Second with `ruddr agent pick implementer --subscription Second`,',
            () {
              late String line;
              late List<String> argv;
              late Map<String, Object?> run;
              late List<ChatItem> lines;

              setUpAll(() async {
                line = await world.team.pickSubscription(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Second',
                );
                await until(
                  () => world.runsOf(member.chatId).length == 2,
                  what: 'its relaunch\'s run',
                );
                argv = world.runsOf(member.chatId).last;
                run = runOf(world.core, member.chatId);
                lines = world.agents.switchLinesOf(member.chatId);
              });

              test(
                'then its line says the implementer moves to Second at its next rest.',
                () {
                  expect(
                    line,
                    'implementer moves to Second at its next rest, '
                    'chat ${member.chatId}',
                  );
                },
              );

              test(
                'then, resting, it relaunches at once on Second\'s token, resuming its session.',
                () {
                  final shell = LoginShell.bash.credential(
                    LaunchRecipe.credentialVariable,
                  );

                  expect(
                    [
                      (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                      File(argv[shell.length]).readAsStringSync(),
                      flagsOf(argv, ['--resume']),
                    ],
                    [
                      '$second',
                      'sk-ant-oat01-second-made-up',
                      ['s221-member'],
                    ],
                  );
                },
              );

              test(
                'then its pick\'s line says it moves to Second, by its coordinator.',
                () {
                  expect(linesOf(lines).first, (
                    ChatItemKind.subscriptionChoice,
                    'Second',
                    true,
                    'coordinator',
                    null,
                    null,
                  ));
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
