import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show TokenCheck;
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart';

/// A chat whose subscription goes from under it (S779; subscriptions.md, Pin
/// a subscription): one you remove takes the pin of each chat pinned there
/// with it, and one whose token Claude refuses after it was added goes the
/// same; one line of the chat says so, and where it runs next. One a usage
/// limit holds moves by its rules at once, the pin that held it gone.
void main() {
  final at = DateTime.utc(2026, 12, 25, 18);
  final fiveHoursBack = DateTime.utc(2026, 12, 25, 23);
  final mainWeekBack = DateTime.utc(2026, 12, 28, 14);
  final secondWeekBack = DateTime.utc(2026, 12, 27, 4);

  /// Main's account: its week 50% used, and no five-hour window.
  final mainWithRoom = [weekWindow(used: 50, resetsAt: mainWeekBack)];

  /// Second's: both its windows with room.
  final secondWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  /// The `terminal.run`s [world]'s hc was asked for chat [chatId].
  int runsFor(LimitWorld world, int chatId) => [
    for (final (method, params) in world.machine.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        method,
  ].length;

  /// What chat [chatId]'s lines of a subscription that went say in [world]:
  /// its name, whether Claude refused it, and where the chat runs next.
  List<(String?, bool?, String?)> goneIn(LimitWorld world, int chatId) => [
    for (final line in world.chats.chats.agents.switchLinesOf(chatId))
      if (line.subscriptionLine case final says? when says.removed ?? false)
        (says.subscription, says.refused, says.goesOnWith),
  ];

  /// When chat [chatId] was pinned in [world]; null for no pin.
  DateTime? pinOf(LimitWorld world, int chatId) =>
      world.chats.chats.agents.chat(chatId)?.pinnedAt;

  withServerpod(
    'A chat whose subscription goes',
    (builder, _) {
      late LimitWorld world;
      late ({String agentId, int chatId, String path}) agent;

      /// Starts Main and Second, both with room, and a Claude chat on
      /// [on], pinned there.
      Future<void> pinnedOn(String on) async {
        world = await LimitWorld.start(
          builder,
          clock: FakeClock(at),
          main: mainWithRoom,
          others: {'Second': secondWithRoom},
        );
        agent = await world.chatOn(on, 's779-pinned');
        await world.chats.chats.agents.pinSubscription(
          agent.chatId,
          pinned: true,
        );
      }

      group('Given a Claude chat at rest, pinned to Second,', () {
        setUp(() => pinnedOn('Second'));

        test(
          'when you remove Second, '
          'then its one line says Second is removed and that it runs on Main from its next launch, its pin gone and its process left as it is.',
          () async {
            await world.subscriptions.remove(world.idOf('Second')!);
            await until(
              () => pinOf(world, agent.chatId) == null,
              what: 'its pin gone',
            );

            expect(
              [
                goneIn(world, agent.chatId),
                pinOf(world, agent.chatId),
                runsFor(world, agent.chatId),
              ],
              [
                [('Second', null, Subscriptions.main)],
                null,
                1,
              ],
            );
          },
        );
      });

      group('Given a Claude chat whose turn runs, pinned to Second,', () {
        setUp(() async {
          await pinnedOn('Second');
          await world.chats.status(agent.agentId, 'working');
        });

        test(
          'when you remove Second, '
          'then its line says so and its pin goes, its turn going on in its process.',
          () async {
            await world.subscriptions.remove(world.idOf('Second')!);
            await until(
              () => pinOf(world, agent.chatId) == null,
              what: 'its pin gone',
            );

            expect(
              [
                goneIn(world, agent.chatId),
                pinOf(world, agent.chatId),
                runsFor(world, agent.chatId),
                world.chats.chats.agents
                    .recordOf(agent.chatId)
                    ?.liveTerminal
                    ?.status
                    .name,
              ],
              [
                [('Second', null, Subscriptions.main)],
                null,
                1,
                'working',
              ],
            );
          },
        );
      });

      group(
        'Given a Claude chat pinned to Second, held there by Second\'s five hours until 23:00,',
        () {
          setUp(() async {
            await pinnedOn('Second');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          group('when you remove Second, and its new process reports in,', () {
            late List<ChatItem> lines;

            setUp(() async {
              await world.subscriptions.remove(world.idOf('Second')!);
              await until(
                () => runsFor(world, agent.chatId) == 2,
                what: 'its restart\'s run',
              );
              await world.chats.status(
                world.chats.latestTerminalOf(agent.chatId),
                'idle',
              );
              final agents = world.chats.chats.agents;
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
              'then it goes on with Main at once, not waiting for 23:00.',
              () {
                expect(world.subscriptionOf(agent.chatId), Subscriptions.main);
              },
            );

            test(
              'then its last lines say Second is removed, naming nowhere it runs next, then that it switched to Main.',
              () {
                expect(
                  [
                    for (final line in lines.skip(lines.length - 2))
                      (
                        line.kind,
                        line.subscriptionLine?.subscription,
                        line.subscriptionLine?.removed,
                        line.subscriptionLine?.goesOnWith,
                      ),
                  ],
                  [
                    (ChatItemKind.subscriptionChoice, 'Second', true, null),
                    (
                      ChatItemKind.switchedSubscription,
                      Subscriptions.main,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat on Second, stopped there on a limit that names neither its window nor its reset,',
        () {
          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWithRoom,
              others: {'Second': secondWithRoom},
            );
            agent = await world.chatOn('Second', 's779-bare');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: null,
              rateLimitType: null,
            );
          });

          test(
            'when you remove Second, '
            'then it goes on with Main at once.',
            () async {
              await world.subscriptions.remove(world.idOf('Second')!);
              await until(
                () => runsFor(world, agent.chatId) == 2,
                what: 'its restart\'s run',
              );

              expect(world.subscriptionOf(agent.chatId), Subscriptions.main);
            },
          );
        },
      );

      /// A chat of [kind]'s at rest, pinned to that agent's own Second, whose
      /// login file stands in a scratch folder: its services, its
      /// subscriptions and its id.
      Future<({ResumeWorld chats, Subscriptions subscriptions, int chatId})>
      pinnedToLogin(AgentKind kind) async {
        final folder = await LoginFolders(
          '${(await scratchFolder()).path}/logins',
        ).make(kind);
        await File('$folder/auth.json').writeAsString('{"made":"up"}');
        final subscriptions = await keptSubscriptions(builder);
        final second = await subscriptions.addLogin(
          kind,
          'Second',
          '$folder/auth.json',
        );
        final chats = await ResumeWorld.start(
          builder,
          clock: FakeClock(at),
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          startsOn: () async => second.id,
          homes: {kind: (await scratchFolder()).path},
        );
        final agent = await chats.idleAgent('s779-login', kind: kind);
        await chats.chats.agents.pinSubscription(agent.chatId, pinned: true);
        return (
          chats: chats,
          subscriptions: subscriptions,
          chatId: agent.chatId,
        );
      }

      /// What the lines of [chatId] say in [chats] of a subscription that
      /// went, and when it's pinned since.
      List<Object?> saidOf(ResumeWorld chats, int chatId) => [
        for (final line in chats.chats.agents.switchLinesOf(chatId))
          if (line.subscriptionLine case final says? when says.removed ?? false)
            (says.subscription, says.goesOnWith),
        chats.chats.agents.chat(chatId)?.pinnedAt,
      ];

      group('Given a Codex chat at rest, pinned to Codex\'s Second,', () {
        late ({ResumeWorld chats, Subscriptions subscriptions, int chatId}) on;

        setUp(() async => on = await pinnedToLogin(AgentKind.codex));

        test(
          'when you remove Second, '
          'then its one line says Second is removed and that it runs on Main from its next launch, its pin gone.',
          () async {
            await on.subscriptions.remove(on.subscriptions.all.single.id!);
            // Its line comes first, then its pin goes.
            await until(
              () => on.chats.chats.agents.chat(on.chatId)?.pinnedAt == null,
              what: 'its pin to go',
            );

            expect(saidOf(on.chats, on.chatId), [
              ('Second', Subscriptions.main),
              null,
            ]);
          },
        );
      });

      group('Given a Grok chat at rest, pinned to Grok\'s Second,', () {
        late ({ResumeWorld chats, Subscriptions subscriptions, int chatId}) on;

        setUp(() async => on = await pinnedToLogin(AgentKind.grok));

        test(
          'when you remove Second, '
          'then its one line says Second is removed and that it runs on Main from its next launch, its pin gone.',
          () async {
            await on.subscriptions.remove(on.subscriptions.all.single.id!);
            // Its line comes first, then its pin goes.
            await until(
              () => on.chats.chats.agents.chat(on.chatId)?.pinnedAt == null,
              what: 'its pin to go',
            );

            expect(saidOf(on.chats, on.chatId), [
              ('Second', Subscriptions.main),
              null,
            ]);
          },
        );
      });

      group(
        'Given a Claude chat pinned to Second, whose turn runs, with Main picked for it,',
        () {
          setUp(() async {
            await pinnedOn('Second');
            await world.chats.status(agent.agentId, 'working');
            await world.chats.chats.agents.pickSubscription(agent.chatId, null);
          });

          /// Ends its turn, and has its new process, on Main, report in.
          Future<void> moves() async {
            await world.chats.status(agent.agentId, 'idle');
            await until(
              () => runsFor(world, agent.chatId) == 2,
              what: 'its restart\'s run',
            );
            await world.chats.status(
              world.chats.latestTerminalOf(agent.chatId),
              'idle',
            );
            await until(
              () =>
                  world.chats.chats.agents.subscriptionPickWaiting(
                    agent.chatId,
                  ) ==
                  null,
              what: 'its pick taken',
            );
          }

          test(
            'when you remove Second, and its turn then ends, '
            'then it\'s pinned still, on Main as you picked, with no line of Second\'s removal (S221: a pin goes with your pick).',
            () async {
              await world.subscriptions.remove(world.idOf('Second')!);
              await world.chats.chats.agents.leaveGoneSubscriptions();
              await moves();

              expect(
                [
                  pinOf(world, agent.chatId),
                  world.subscriptionOf(agent.chatId),
                  goneIn(world, agent.chatId),
                ],
                [at, Subscriptions.main, isEmpty],
              );
            },
          );

          test(
            'when its turn ends, and you then remove Second, '
            'then it\'s pinned still, on Main as you picked, with no line of Second\'s removal.',
            () async {
              await moves();
              await world.subscriptions.remove(world.idOf('Second')!);
              await world.chats.chats.agents.leaveGoneSubscriptions();

              expect(
                [
                  pinOf(world, agent.chatId),
                  world.subscriptionOf(agent.chatId),
                  goneIn(world, agent.chatId),
                ],
                [at, Subscriptions.main, isEmpty],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat pinned to Second, whose turn runs, with Third picked for it,',
        () {
          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWithRoom,
              others: {'Second': secondWithRoom, 'Third': secondWithRoom},
            );
            agent = await world.chatOn('Second', 's779-third');
            final agents = world.chats.chats.agents;
            await agents.pinSubscription(agent.chatId, pinned: true);
            await world.chats.status(agent.agentId, 'working');
            await agents.pickSubscription(agent.chatId, world.idOf('Third'));
          });

          test(
            'when you remove Second, '
            'then it\'s pinned still, Third its pick, with no line of Second\'s removal.',
            () async {
              await world.subscriptions.remove(world.idOf('Second')!);
              await world.chats.chats.agents.leaveGoneSubscriptions();

              expect(
                [
                  pinOf(world, agent.chatId),
                  world.chats.chats.agents
                      .subscriptionPickWaiting(agent.chatId)
                      ?.name,
                  goneIn(world, agent.chatId),
                ],
                [at, 'Third', isEmpty],
              );
            },
          );
        },
      );

      group('Given a Claude chat pinned to Main, and Second kept,', () {
        setUp(() => pinnedOn(Subscriptions.main));

        test(
          'when you remove Second, '
          'then its pin stays, and no line says anything went.',
          () async {
            await world.subscriptions.remove(world.idOf('Second')!);
            await world.chats.chats.agents.leaveGoneSubscriptions();

            expect(
              [pinOf(world, agent.chatId), goneIn(world, agent.chatId)],
              [at, isEmpty],
            );
          },
        );
      });

      group(
        'Given a Claude chat pinned to Second, which you removed with the server stopped before it told the chat,',
        () {
          setUp(() async {
            await pinnedOn('Second');
            await world.chats.close();
            await world.subscriptions.remove(world.idOf('Second')!);
          });

          test(
            'when the server starts, '
            'then its line says so, and its pin is gone.',
            () async {
              await world.restartChats();
              await until(
                () => pinOf(world, agent.chatId) == null,
                what: 'its pin gone',
              );

              expect(
                [goneIn(world, agent.chatId), pinOf(world, agent.chatId)],
                [
                  [('Second', null, Subscriptions.main)],
                  null,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat pinned to Second, which you removed, the server stopped once it wrote the chat\'s line and before its pin went,',
        () {
          setUp(() async {
            await pinnedOn('Second');
            await world.chats.close();
            await world.subscriptions.remove(world.idOf('Second')!);
            await ChatSwitch.db.insertRow(
              builder.build(),
              ChatSwitch(
                chatId: agent.chatId,
                at: at,
                ranOut: false,
                subscription: 'Second',
                pinned: false,
                removed: true,
                goesOnWith: Subscriptions.main,
              ),
            );
          });

          test(
            'when the server starts, '
            'then its pin is gone, its one line the one it had.',
            () async {
              await world.restartChats();
              await until(
                () => pinOf(world, agent.chatId) == null,
                what: 'its pin gone',
              );

              expect(goneIn(world, agent.chatId), [
                ('Second', null, Subscriptions.main),
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat pinned to Second, which you removed as the database failed to keep the chat\'s line,',
        () {
          setUp(() async {
            var fails = false;
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWithRoom,
              others: {'Second': secondWithRoom},
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (fails) {
                  fails = false;
                  throw StateError('the database is away');
                }
                return action(builder.build());
              },
            );
            agent = await world.chatOn('Second', 's779-unkept');
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
            fails = true;
            await world.subscriptions.remove(world.idOf('Second')!);
            await until(() => !fails, what: 'its line\'s failed write');
          });

          test(
            'when the server starts again, '
            'then its line says so, and its pin is gone.',
            () async {
              await world.chats.close();
              await world.restartChats();
              await until(
                () => pinOf(world, agent.chatId) == null,
                what: 'its pin gone',
              );

              expect(goneIn(world, agent.chatId), [
                ('Second', null, Subscriptions.main),
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat pinned to Second, whose turn runs, which you removed, and which you pinned again a minute later,',
        () {
          final pinnedAgain = at.add(const Duration(minutes: 1));

          setUp(() async {
            await pinnedOn('Second');
            await world.chats.status(agent.agentId, 'working');
            await world.subscriptions.remove(world.idOf('Second')!);
            await until(
              () => pinOf(world, agent.chatId) == null,
              what: 'its pin gone',
            );
            world.clock.moveTo(pinnedAgain);
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          test(
            'when the server starts again, '
            'then the pin you made since stays, and its one line is the one it had.',
            () async {
              await world.chats.close();
              await world.restartChats();
              await world.chats.chats.agents.leaveGoneSubscriptions();

              expect(
                [pinOf(world, agent.chatId), goneIn(world, agent.chatId)],
                [
                  pinnedAgain,
                  [('Second', null, Subscriptions.main)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat pinned to Third, whose turn runs, with Second picked for it, which you then removed,',
        () {
          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWithRoom,
              others: {'Second': secondWithRoom, 'Third': secondWithRoom},
            );
            agent = await world.chatOn('Third', 's779-pick-gone');
            final agents = world.chats.chats.agents;
            await agents.pinSubscription(agent.chatId, pinned: true);
            await world.chats.status(agent.agentId, 'working');
            await agents.pickSubscription(agent.chatId, world.idOf('Second'));
            await world.subscriptions.remove(world.idOf('Second')!);
            await until(
              () => pinOf(world, agent.chatId) == null,
              what: 'its pin gone',
            );
          });

          /// Ends its turn, and has its new process, on Main, report in.
          Future<void> moves() async {
            await world.chats.status(agent.agentId, 'idle');
            await until(
              () => runsFor(world, agent.chatId) == 2,
              what: 'its restart\'s run',
            );
            await world.chats.status(
              world.chats.latestTerminalOf(agent.chatId),
              'idle',
            );
            await until(
              () =>
                  world.chats.chats.agents.subscriptionPickWaiting(
                    agent.chatId,
                  ) ==
                  null,
              what: 'its pick taken',
            );
          }

          test(
            'when nothing more happens, '
            'then what waits is Main, where it runs from its next launch.',
            () {
              final pick = world.chats.chats.agents.subscriptionPickWaiting(
                agent.chatId,
              );

              expect(
                [pick?.id, pick?.name],
                [null, Subscriptions.main],
              );
            },
          );

          test(
            'when its turn ends, '
            'then it runs on Main, no pick waiting, with one line of Second\'s removal.',
            () async {
              await moves();

              expect(
                [
                  world.subscriptionOf(agent.chatId),
                  world.chats.chats.agents.subscriptionPickOf(agent.chatId),
                  goneIn(world, agent.chatId),
                ],
                [
                  Subscriptions.main,
                  null,
                  [('Second', null, Subscriptions.main)],
                ],
              );
            },
          );

          test(
            'when its turn ends, you pin it to Main a minute later, and the server starts again, '
            'then it\'s pinned still, with one line of Second\'s removal.',
            () async {
              await moves();
              final pinnedAt = at.add(const Duration(minutes: 1));
              world.clock.moveTo(pinnedAt);
              await world.chats.chats.agents.pinSubscription(
                agent.chatId,
                pinned: true,
              );
              await world.chats.close();
              await world.restartChats();
              await world.chats.chats.agents.leaveGoneSubscriptions();

              expect(
                [pinOf(world, agent.chatId), goneIn(world, agent.chatId)],
                [
                  pinnedAt,
                  [('Second', null, Subscriptions.main)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on Second, not pinned, Second added while Claude couldn\'t be reached,',
        () {
          late TokenCheck says;

          setUp(() async {
            says = const TokenCheck.untold();
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWithRoom,
              others: {'Second': const []},
              readWait: const Duration(milliseconds: 100),
              check: (_) async => says,
            );
            agent = await world.chatOn('Second', 's779-refused');
          });

          /// Has Claude, asked again, refuse Second's token with 401.
          Future<void> refuses() async {
            says = const TokenCheck(refused: 401);
            await world.subscriptions.askAgain();
            await until(
              () => goneIn(world, agent.chatId).isNotEmpty,
              what: 'its line',
            );
          }

          test(
            'when Claude refuses Second\'s token, '
            'then its line says so, and that it runs on Main from its next launch.',
            () async {
              await refuses();

              expect(goneIn(world, agent.chatId), [
                ('Second', true, Subscriptions.main),
              ]);
            },
          );

          test(
            'when Claude refuses Second\'s token, and the server starts again, '
            'then its one line of it is the one it had.',
            () async {
              await refuses();
              await world.chats.close();
              await world.restartChats();
              await world.chats.chats.agents.leaveGoneSubscriptions();

              expect(goneIn(world, agent.chatId), [
                ('Second', true, Subscriptions.main),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
