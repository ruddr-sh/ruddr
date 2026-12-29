import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../team/support/team_support.dart' show agentError, failureOf, tokenOf;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// A coordinator's pin of its member to a subscription (S777;
/// subscriptions.md, Pin a subscription): `ruddr agent pick` with
/// `--subscription` and `--pin` moves the member there at its next rest and
/// holds it there through every limit, `--no-pin` takes the pin off and
/// moves nothing, and `ruddr agent ls` says where each runs and whose pin
/// holds it. The owner's own pin, and their unpin of a coordinator's,
/// always win.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
  final secondWeekBack = DateTime(2026, 11, 29, 1).toUtc();

  /// Main's account, with room and no five-hour window, so that a limit's
  /// rules move Second's chats there.
  final mainWeekOnly = [weekWindow(used: 50, resetsAt: mainWeekBack)];

  /// An account's both windows with room.
  final bothWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  /// An account whose week ran out.
  final weekOut = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 100, resetsAt: secondWeekBack),
  ];

  /// The token [coordinator]'s agent calls `ruddr` with.
  String tokenIn(LimitWorld world, _Agent coordinator) =>
      tokenOf(world.machine.core, coordinator.chatId);

  /// The pins, unpins and picks among chat [chatId]'s lines, oldest first,
  /// each as what it did, the subscription it names and who chose it.
  List<String> choicesOf(LimitWorld world, int chatId) => [
    for (final line in world.chats.chats.agents.switchLinesOf(chatId))
      if (line.subscriptionLine case final choice?
          when line.kind == ChatItemKind.subscriptionChoice)
        '${switch (choice.pinned) {
          true => 'pinned to',
          false => 'unpinned from',
          null => 'moves to',
        }} ${choice.subscription} by ${choice.by ?? 'the owner'}',
  ];

  /// How chat [chatId] stands now: the subscription it runs on, the one it
  /// moves to at its next rest, and who pinned it, null for no pin.
  List<String?> standsOn(LimitWorld world, int chatId) {
    final agents = world.chats.chats.agents;
    final chat = agents.chat(chatId)!;
    return [
      agents.subscriptionNameOf(chatId),
      agents.subscriptionPickOf(chatId),
      chat.pinnedAt == null ? null : chat.pinnedBy ?? 'the owner',
    ];
  }

  withServerpod(
    'A member its coordinator pins to a subscription',
    (builder, _) {
      group(
        'Given Main and Second with room, and a coordinator with its member implementer on Main, at rest,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead');
            member = await world.memberOn(
              Subscriptions.main,
              's777-rest',
              coordinator: coordinator,
              name: 'implementer',
            );
          });

          test(
            'when its coordinator pins it to Second, '
            'then it is told that the member moves there at its next rest, pinned.',
            () async {
              final line = await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(
                line,
                'implementer moves to Second at its next rest, pinned there, '
                'chat ${member.chatId}',
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and its new process reports in, '
            'then it runs on Second, pinned there from 09:00 by its coordinator.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              await world.movedBy(member.chatId, launches: 2);
              final chat = world.chats.chats.agents.chat(member.chatId);

              expect(
                [
                  world.launchedOn(member.chatId),
                  chat?.pinnedAt,
                  chat?.pinnedBy,
                ],
                ['Second', at, 'coordinator'],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, '
            'then its lines say it moves to Second and is pinned to Second, both by its coordinator.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(choicesOf(world, member.chatId), [
                'moves to Second by coordinator',
                'pinned to Second by coordinator',
              ]);
            },
          );

          test(
            'when its coordinator pins it to Main, '
            'then it is pinned where it runs, its process not restarted.',
            () async {
              final line = await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                Subscriptions.main,
              );

              expect(
                [
                  line,
                  ...choicesOf(world, member.chatId),
                  world.chats.runsFor(member.chatId).length,
                ],
                [
                  'implementer is pinned to Main, chat ${member.chatId}',
                  'pinned to Main by coordinator',
                  1,
                ],
              );
            },
          );

          test(
            'when its coordinator takes off a pin it doesn\'t have, '
            'then it is told so, and the member\'s chat says nothing.',
            () async {
              final line = await world.chats.chats.team.unpinSubscription(
                tokenIn(world, coordinator),
                'implementer',
              );

              expect(
                [line, ...choicesOf(world, member.chatId)],
                ['implementer has no pin, chat ${member.chatId}'],
              );
            },
          );

          test(
            'when the member pins itself, '
            'then it is refused: only its coordinator picks.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, member),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'only your coordinator picks what members run on',
                ),
              );
            },
          );

          test(
            'when the member takes a pin off itself, '
            'then it is refused: only its coordinator picks.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.unpinSubscription(
                  tokenIn(world, member),
                  'implementer',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'only your coordinator picks what members run on',
                ),
              );
            },
          );

          test(
            'when the owner pins it to Main, and its coordinator pins it to Second before that is written, '
            'then the coordinator is refused, and the pin is the owner\'s, on Main.',
            () async {
              final owners = world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: true,
              );
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );
              await owners;

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Main: only they move or '
                    'unpin it',
                  ),
                  'Main',
                  null,
                  'the owner',
                ],
              );
            },
          );

          test(
            'when the owner pins it to Main, and its coordinator moves it to Codex, '
            'then the coordinator is refused, and it stays with Claude, on Main.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: true,
              );
              final refused = await failureOf(
                () => world.chats.chats.team.pickAgent(
                  tokenIn(world, coordinator),
                  'implementer',
                  'codex',
                ),
              );

              expect(
                [
                  refused,
                  world.chats.chats.agents
                      .nextAgentOf(member.chatId)
                      ?.agentKind,
                  ...standsOn(world, member.chatId),
                ],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Main: only they move or '
                    'unpin it',
                  ),
                  null,
                  'Main',
                  null,
                  'the owner',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Main, and then moves it to Codex, '
            'then Codex takes it with its next message.',
            () async {
              final token = tokenIn(world, coordinator);
              await world.chats.chats.team.pinSubscription(
                token,
                'implementer',
                'Main',
              );
              await world.chats.chats.team.pickAgent(
                token,
                'implementer',
                'codex',
              );

              expect(
                world.chats.chats.agents.nextAgentOf(member.chatId)?.agentKind,
                AgentKind.codex,
              );
            },
          );

          test(
            'when the owner pins it to Main, and then moves it to Codex, '
            'then Codex takes it with its next message.',
            () async {
              final agents = world.chats.chats.agents;
              await agents.pinSubscription(member.chatId, pinned: true);
              await agents.pickAgent(
                member.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );

              expect(
                agents.nextAgentOf(member.chatId)?.agentKind,
                AgentKind.codex,
              );
            },
          );
        },
      );

      group(
        'Given Main and Second with room, and a coordinator with its member implementer on Main, at work,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-w');
            member = await world.memberOn(
              Subscriptions.main,
              's777-work',
              coordinator: coordinator,
              name: 'implementer',
            );
            await world.chats.status(member.agentId, 'working');
          });

          test(
            'when its coordinator pins it to Second, '
            'then it works on, on Main, its move and its pin there waiting for its rest.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(
                [
                  ...standsOn(world, member.chatId),
                  world.chats.runsFor(member.chatId).length,
                ],
                ['Main', 'Second', 'coordinator', 1],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and its turn ends, '
            'then it runs on Second, pinned there by its coordinator.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              world.machine.terminals.status(member.agentId, 'idle');
              await world.movedBy(member.chatId, launches: 2);

              expect(
                [
                  world.launchedOn(member.chatId),
                  world.chats.chats.agents.chat(member.chatId)?.pinnedBy,
                ],
                ['Second', 'coordinator'],
              );
            },
          );

          test(
            'when its coordinator moves it to Second, and then pins it there, '
            'then it moves there still, pinned, said once each.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pickSubscription(token, 'implementer', 'Second');
              await team.pinSubscription(token, 'implementer', 'Second');

              expect(
                [
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'Main',
                  'Second',
                  'coordinator',
                  'moves to Second by coordinator',
                  'pinned to Second by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator moves it to Second, and then pins it to Main, '
            'then it stays on Main, pinned there.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pickSubscription(token, 'implementer', 'Second');
              final line = await team.pinSubscription(
                token,
                'implementer',
                Subscriptions.main,
              );

              expect(
                [
                  line,
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'implementer is pinned to Main, chat ${member.chatId}',
                  'Main',
                  null,
                  'coordinator',
                  'moves to Second by coordinator',
                  'pinned to Main by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and then, ten minutes later, to Main, '
            'then it stays on Main, pinned there from then, as its last line says.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(token, 'implementer', 'Second');
              world.clock.moveTo(at.add(const Duration(minutes: 10)));
              await team.pinSubscription(
                token,
                'implementer',
                Subscriptions.main,
              );

              expect(
                [
                  ...standsOn(world, member.chatId),
                  world.chats.chats.agents.chat(member.chatId)!.pinnedAt,
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'Main',
                  null,
                  'coordinator',
                  at.add(const Duration(minutes: 10)),
                  'moves to Second by coordinator',
                  'pinned to Second by coordinator',
                  'pinned to Main by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and then picks Main for it with no pin, '
            'then its pin holds it on Main, as its last line says.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(token, 'implementer', 'Second');
              await team.pickSubscription(
                token,
                'implementer',
                Subscriptions.main,
              );

              expect(
                [
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'Main',
                  null,
                  'coordinator',
                  'moves to Second by coordinator',
                  'pinned to Second by coordinator',
                  'pinned to Main by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and the owner picks Main back for it, '
            'then its coordinator\'s pin holds it on Main, as its last line says.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              await world.chats.chats.agents.pickSubscription(
                member.chatId,
                null,
              );

              expect(
                [
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'Main',
                  null,
                  'coordinator',
                  'moves to Second by coordinator',
                  'pinned to Second by coordinator',
                  'pinned to Main by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, the owner picks Main back for it and takes the pin off, and its coordinator pins it to Second again, '
            'then the coordinator is refused, and the member stays on Main with no pin.',
            () async {
              final agents = world.chats.chats.agents;
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(token, 'implementer', 'Second');
              await agents.pickSubscription(member.chatId, null);
              await agents.pinSubscription(member.chatId, pinned: false);
              final refused = await failureOf(
                () => team.pinSubscription(token, 'implementer', 'Second'),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner unpinned implementer: only they pin it now',
                  ),
                  'Main',
                  null,
                  null,
                ],
              );
            },
          );

          test(
            'when the owner pins it to Main, picks Second for it, and then Main again, '
            'then its pin holds it on Main, said once.',
            () async {
              final agents = world.chats.chats.agents;
              await agents.pinSubscription(member.chatId, pinned: true);
              await agents.pickSubscription(
                member.chatId,
                world.idOf('Second'),
              );
              await agents.pickSubscription(member.chatId, null);

              expect(
                [
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'Main',
                  null,
                  'the owner',
                  'pinned to Main by the owner',
                  'moves to Second by the owner',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and takes the pin off, '
            'then it is unpinned from Second, and moves there at its rest still.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(token, 'implementer', 'Second');
              final line = await team.unpinSubscription(token, 'implementer');

              expect(
                [line, ...standsOn(world, member.chatId)],
                [
                  'implementer is unpinned from Second, chat ${member.chatId}',
                  'Main',
                  'Second',
                  null,
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and the server starts again before its turn ends, '
            'then its move to Second and its pin there wait still.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              await world.chats.close();
              await world.restartChats();

              expect(standsOn(world, member.chatId), [
                'Main',
                'Second',
                'coordinator',
              ]);
            },
          );
        },
      );

      group(
        'Given Main and Second with room, and a coordinator with its member implementer on Main, paused,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-p');
            member = await world.memberOn(
              Subscriptions.main,
              's777-paused',
              coordinator: coordinator,
              name: 'implementer',
            );
            await world.chats.pauses.pause(member.chatId);
          });

          test(
            'when its coordinator pins it to Second, '
            'then nothing starts, and its pin there is its coordinator\'s.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(
                [
                  world.chats.runsFor(member.chatId).length,
                  ...choicesOf(world, member.chatId),
                ],
                [
                  1,
                  'moves to Second by coordinator',
                  'pinned to Second by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and lists its team, '
            'then the member goes on with Second alone, pinned there by its coordinator.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(token, 'implementer', 'Second');
              final [listed] = await team.list(token);

              expect(
                [
                  listed.state,
                  listed.subscription,
                  listed.subscriptionPick,
                  listed.pinnedBy,
                ],
                ['paused', 'Second', null, 'coordinator'],
              );
            },
          );

          test(
            'when its coordinator pins it to Second, and it resumes, '
            'then it runs on Second, pinned there by its coordinator.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              await world.chats.chats.agents.resume(member.chatId);

              expect(
                [
                  world.launchedOn(member.chatId),
                  world.chats.chats.agents.chat(member.chatId)?.pinnedBy,
                ],
                ['Second', 'coordinator'],
              );
            },
          );

          test(
            'when its coordinator pins it to Main, and takes the pin off, '
            'then nothing starts, and it has no pin.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.pinSubscription(
                token,
                'implementer',
                Subscriptions.main,
              );
              await team.unpinSubscription(token, 'implementer');

              expect(
                [
                  world.chats.runsFor(member.chatId).length,
                  ...standsOn(world, member.chatId),
                ],
                [1, 'Main', null, null],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, and a coordinator with its members pinned and free on Second, the first pinned there by its coordinator,',
        () {
          late LimitWorld world;
          late _Agent pinned;
          late _Agent free;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            final coordinator = await world.chatOn(
              Subscriptions.main,
              's777-lead-l',
            );
            pinned = await world.memberOn(
              'Second',
              's777-pinned',
              coordinator: coordinator,
              name: 'pinned',
            );
            free = await world.memberOn(
              'Second',
              's777-free',
              coordinator: coordinator,
              name: 'free',
            );
            await world.chats.chats.team.pinSubscription(
              tokenIn(world, coordinator),
              'pinned',
              'Second',
            );
          });

          group('when Second\'s five hours run out on both,', () {
            late Interruption waiting;

            setUpAll(() async {
              waiting = await world.limitOf(
                pinned,
                id: 'limit-pinned',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await world.limitOf(
                free,
                id: 'limit-free',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await world.movedBy(free.chatId, launches: 2);
            });

            test(
              'then the pinned one waits for Second\'s five hours, going on at 14:00, its process not restarted.',
              () {
                expect(
                  [
                    waiting.switchingTo,
                    waiting.waitsFor,
                    waiting.waitsOn,
                    waiting.goesOnAt,
                    world.chats.runsFor(pinned.chatId).length,
                  ],
                  [null, LimitWait.itsReset, 'Second', fiveHoursBack, 1],
                );
              },
            );

            test('then the other one moves to Main.', () {
              expect(world.launchedOn(free.chatId), Subscriptions.main);
            });
          });
        },
      );

      group(
        'Given Main with room and no five-hour window, and a coordinator\'s member implementer pinned to Second by it, waiting there for the five hours that ran out,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-h');
            member = await world.memberOn(
              'Second',
              's777-held',
              coordinator: coordinator,
              name: 'implementer',
            );
            await world.chats.chats.team.pinSubscription(
              tokenIn(world, coordinator),
              'implementer',
              'Second',
            );
            await world.limitOf(
              member,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          test(
            'when its coordinator takes the pin off, '
            'then the limit\'s rules move it to Main at once.',
            () async {
              await world.chats.chats.team.unpinSubscription(
                tokenIn(world, coordinator),
                'implementer',
              );
              await world.movedBy(member.chatId, launches: 2);

              expect(world.launchedOn(member.chatId), Subscriptions.main);
            },
          );

          test(
            'when its coordinator pins it to Main, '
            'then it moves to Main at once, pinned there by its coordinator.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                Subscriptions.main,
              );
              await world.movedBy(member.chatId, launches: 2);

              expect(
                [
                  world.launchedOn(member.chatId),
                  world.chats.chats.agents.chat(member.chatId)?.pinnedBy,
                  ...choicesOf(world, member.chatId).skip(1),
                ],
                [
                  'Main',
                  'coordinator',
                  'moves to Main by coordinator',
                  'pinned to Main by coordinator',
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main and Second, each with a five-hour window with room, and a coordinator\'s members implementer and reviewer waiting on Second for the five hours that ran out, unpinned,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent implementer;
          late _Agent reviewer;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-r');
            implementer = await world.memberOn(
              'Second',
              's777-reset-1',
              coordinator: coordinator,
              name: 'implementer',
            );
            reviewer = await world.memberOn(
              'Second',
              's777-reset-2',
              coordinator: coordinator,
              name: 'reviewer',
            );
            await world.limitOf(
              implementer,
              id: 'limit-1',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
            await world.limitOf(
              reviewer,
              id: 'limit-2',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          test(
            'when its coordinator pins the implementer to Second, and Main\'s five-hour window goes, the reviewer moving there, '
            'then the implementer waits for Second\'s five hours still, its process not restarted.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );
              await world.readMain(mainWeekOnly);
              await world.movedBy(reviewer.chatId, launches: 2);
              final held = world.chats.interruptionOf(implementer.chatId);

              expect(
                [
                  held?.waitsFor,
                  held?.waitsOn,
                  world.chats.runsFor(implementer.chatId).length,
                ],
                [LimitWait.itsReset, 'Second', 1],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and Second with no week left, and a coordinator with its member implementer on Main,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': weekOut},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-n');
            member = await world.memberOn(
              Subscriptions.main,
              's777-none',
              coordinator: coordinator,
              name: 'implementer',
            );
          });

          test(
            'when its coordinator pins it to Second, '
            'then it is refused with when Second\'s week resets, and the member has no pin.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'Second has no week left until 01:00 on 29 November',
                  ),
                  'Main',
                  null,
                  null,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main and Second with room, and a coordinator\'s member implementer on Main, which the owner pinned there,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-o');
            member = await world.memberOn(
              Subscriptions.main,
              's777-owners',
              coordinator: coordinator,
              name: 'implementer',
            );
            await world.chats.chats.agents.pinSubscription(
              member.chatId,
              pinned: true,
            );
          });

          test(
            'when its coordinator pins it to Second, '
            'then it is refused, as the owner\'s pin is theirs to move, and the member stays on Main.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                [
                  refused,
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Main: only they move or '
                    'unpin it',
                  ),
                  'Main',
                  null,
                  'the owner',
                  'pinned to Main by the owner',
                ],
              );
            },
          );

          test(
            'when its coordinator moves it to Second with no pin, '
            'then it is refused, and the member stays on Main.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.pickSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Main: only they move or '
                    'unpin it',
                  ),
                  'Main',
                  null,
                  'the owner',
                ],
              );
            },
          );

          test(
            'when its coordinator takes the pin off, '
            'then it is refused, and the pin stands.',
            () async {
              final refused = await failureOf(
                () => world.chats.chats.team.unpinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Main: only they move or '
                    'unpin it',
                  ),
                  'Main',
                  null,
                  'the owner',
                ],
              );
            },
          );

          test(
            'when its coordinator pins it to Main, '
            'then it is told the owner pinned it there already, and the pin stays theirs.',
            () async {
              final line = await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                Subscriptions.main,
              );

              expect(
                [
                  line,
                  ...standsOn(world, member.chatId),
                  ...choicesOf(world, member.chatId),
                ],
                [
                  'implementer is pinned to Main already, by the owner, '
                      'chat ${member.chatId}',
                  'Main',
                  null,
                  'the owner',
                  'pinned to Main by the owner',
                ],
              );
            },
          );

          test(
            'when the owner unpins it, and then its coordinator pins it to Second, '
            'then it moves to Second, pinned there by its coordinator.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: false,
              );
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(choicesOf(world, member.chatId), [
                'pinned to Main by the owner',
                'unpinned from Main by the owner',
                'moves to Second by coordinator',
                'pinned to Second by coordinator',
              ]);
            },
          );
        },
      );

      group(
        'Given Main and Second with room, and a coordinator\'s member implementer on Second, which its coordinator pinned there,',
        () {
          late LimitWorld world;
          late _Agent coordinator;
          late _Agent member;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-c');
            member = await world.memberOn(
              'Second',
              's777-coordinators',
              coordinator: coordinator,
              name: 'implementer',
            );
            await world.chats.chats.team.pinSubscription(
              tokenIn(world, coordinator),
              'implementer',
              'Second',
            );
          });

          test(
            'when its coordinator takes the pin off, '
            'then the member has no pin, and stays on Second, its process not restarted.',
            () async {
              final line = await world.chats.chats.team.unpinSubscription(
                tokenIn(world, coordinator),
                'implementer',
              );

              expect(
                [
                  line,
                  ...standsOn(world, member.chatId),
                  world.chats.runsFor(member.chatId).length,
                  choicesOf(world, member.chatId).last,
                ],
                [
                  'implementer is unpinned from Second, chat ${member.chatId}',
                  'Second',
                  null,
                  null,
                  1,
                  'unpinned from Second by coordinator',
                ],
              );
            },
          );

          test(
            'when its coordinator takes the pin off, and pins it again, '
            'then it is pinned to Second by its coordinator.',
            () async {
              final team = world.chats.chats.team;
              final token = tokenIn(world, coordinator);
              await team.unpinSubscription(token, 'implementer');
              await team.pinSubscription(token, 'implementer', 'Second');

              expect(standsOn(world, member.chatId), [
                'Second',
                null,
                'coordinator',
              ]);
            },
          );

          test(
            'when its coordinator pins it there again, '
            'then its chat says nothing more.',
            () async {
              await world.chats.chats.team.pinSubscription(
                tokenIn(world, coordinator),
                'implementer',
                'Second',
              );

              expect(choicesOf(world, member.chatId), [
                'pinned to Second by coordinator',
              ]);
            },
          );

          test(
            'when its coordinator moves it to Main with no pin, and its new process reports in, '
            'then it runs on Main, its coordinator\'s pin holding it there.',
            () async {
              await world.chats.chats.team.pickSubscription(
                tokenIn(world, coordinator),
                'implementer',
                Subscriptions.main,
              );
              await world.movedBy(member.chatId, launches: 2);

              expect(
                [
                  world.launchedOn(member.chatId),
                  world.chats.chats.agents.chat(member.chatId)?.pinnedBy,
                ],
                ['Main', 'coordinator'],
              );
            },
          );

          test(
            'when the owner picks Main for it on its card, and its new process reports in, '
            'then it runs on Main.',
            () async {
              await world.chats.chats.agents.pickSubscription(
                member.chatId,
                null,
              );
              await world.movedBy(member.chatId, launches: 2);

              expect(world.launchedOn(member.chatId), Subscriptions.main);
            },
          );

          test(
            'when the owner unpins it, and its coordinator pins it again, '
            'then the coordinator is refused, and the member has no pin.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: false,
              );
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner unpinned implementer: only they pin it now',
                  ),
                  'Second',
                  null,
                  null,
                ],
              );
            },
          );

          test(
            'when the owner unpins it, and its coordinator pins it to Main, '
            'then the coordinator is refused, and the member stays on Second.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: false,
              );
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  Subscriptions.main,
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner unpinned implementer: only they pin it now',
                  ),
                  'Second',
                  null,
                  null,
                ],
              );
            },
          );

          test(
            'when the owner unpins it, and the server starts again, and its coordinator pins it again, '
            'then the coordinator is refused still.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: false,
              );
              await world.chats.close();
              await world.restartChats();
              final refused = await failureOf(
                () => world.chats.chats.team.pinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                  'Second',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'the owner unpinned implementer: only they pin it now',
                ),
              );
            },
          );

          test(
            'when the owner pins it, and its coordinator takes the pin off, '
            'then the coordinator is refused, as the pin is the owner\'s now.',
            () async {
              await world.chats.chats.agents.pinSubscription(
                member.chatId,
                pinned: true,
              );
              final refused = await failureOf(
                () => world.chats.chats.team.unpinSubscription(
                  tokenIn(world, coordinator),
                  'implementer',
                ),
              );

              expect(
                [refused, ...standsOn(world, member.chatId)],
                [
                  agentError(
                    AgentErrorKind.invalid,
                    'the owner pinned implementer to Second: only they move or '
                    'unpin it',
                  ),
                  'Second',
                  null,
                  'the owner',
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main and Second with room, and a coordinator on Main with its members implementer, on Second and pinned there by it, reviewer, on Main and pinned there by the owner, and scribe, at work on Main and moving to Second at its next rest,',
        () {
          late LimitWorld world;
          late _Agent coordinator;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-s');
            final team = world.chats.chats.team;
            await world.memberOn(
              'Second',
              's777-ls-1',
              coordinator: coordinator,
              name: 'implementer',
            );
            await team.pinSubscription(
              tokenIn(world, coordinator),
              'implementer',
              'Second',
            );
            final reviewer = await world.memberOn(
              Subscriptions.main,
              's777-ls-2',
              coordinator: coordinator,
              name: 'reviewer',
            );
            await world.chats.chats.agents.pinSubscription(
              reviewer.chatId,
              pinned: true,
            );
            final scribe = await world.memberOn(
              Subscriptions.main,
              's777-ls-3',
              coordinator: coordinator,
              name: 'scribe',
            );
            await world.chats.status(scribe.agentId, 'working');
            await team.pickSubscription(
              tokenIn(world, coordinator),
              'scribe',
              'Second',
            );
          });

          test(
            'when the coordinator lists its team, '
            'then each says where it runs, where it moves, and since when it is pinned and by whom.',
            () async {
              final team = await world.chats.chats.team.list(
                tokenIn(world, coordinator),
              );

              expect(
                [
                  for (final member in team) ...[
                    member.name,
                    member.subscription,
                    member.subscriptionPick,
                    member.pinnedAt,
                    member.pinnedBy,
                  ],
                ],
                [
                  ...['implementer', 'Second', null, at, 'coordinator'],
                  ...['reviewer', 'Main', null, at, null],
                  ...['scribe', 'Main', 'Second', null, null],
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main alone, and a coordinator with its member implementer on it,',
        () {
          late LimitWorld world;
          late _Agent coordinator;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
            );
            coordinator = await world.chatOn(Subscriptions.main, 's777-lead-m');
            await world.memberOn(
              Subscriptions.main,
              's777-alone',
              coordinator: coordinator,
              name: 'implementer',
            );
          });

          test(
            'when the coordinator lists its team, '
            'then the member names no subscription.',
            () async {
              final team = await world.chats.chats.team.list(
                tokenIn(world, coordinator),
              );

              expect(
                [
                  for (final member in team) ...[
                    member.name,
                    member.subscription,
                  ],
                ],
                ['implementer', null],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
