import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/pick_fixtures.dart' show listing;

/// A usage limit's wait is a line of its chat's thread (S221; the limits
/// page's `#desk`, from A165's question 5): what its hold waits for, as its
/// rules decided it, the subscription it names, and when its agent resumes, kept
/// beside the limit's and the switch's lines, so it stays once the chat
/// goes on or moves.
/// A subscription line as these tests read it: its kind, the subscription
/// it names, what a wait waits for, its window, and when a wait goes on.
typedef Line = (
  ChatItemKind?,
  String?,
  LimitWait?,
  UsageWindowKind?,
  DateTime?,
);

void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);

  /// Ruddr's try, a minute past the reset [back].
  DateTime tryPast(DateTime back) => back.add(const Duration(minutes: 1));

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

  /// [lines] as their tuples, oldest first: each one's kind, the
  /// subscription it names, what a wait waits for, the window that ran
  /// out or that a wait waits for, and when a wait goes on.
  List<Line> tuplesOf(Iterable<ChatItem> lines) => [
    for (final line in lines)
      (
        line.kind,
        line.subscriptionLine?.subscription,
        line.subscriptionLine?.waitsFor,
        line.subscriptionLine?.window,
        line.subscriptionLine?.goesOnAt,
      ),
  ];

  /// Chat [chatId]'s subscription lines in [world], as [tuplesOf] has them.
  List<Line> linesOf(LimitWorld world, int chatId) =>
      tuplesOf(world.chats.chats.agents.switchLinesOf(chatId));

  withServerpod(
    'A usage limit\'s wait as a line',
    (builder, _) {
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
            agent = await world.chatOn('Second', 's221-wait-at-once');
          });

          test(
            'when its turn stops on Second\'s five hours, resetting at 14:00, '
            'then as soon as its row reads its wait, its wait\'s line is kept after its limit\'s, resuming at 14:01, a minute past the reset (L619).',
            () async {
              await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

              expect(linesOf(world, agent.chatId), [
                (
                  ChatItemKind.limitReached,
                  'Second',
                  null,
                  UsageWindowKind.fiveHours,
                  null,
                ),
                (
                  ChatItemKind.limitWait,
                  'Second',
                  LimitWait.itsReset,
                  UsageWindowKind.fiveHours,
                  tryPast(fiveHoursBack),
                ),
              ]);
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
            agent = await world.chatOn('Second', 's221-wait-goes-on');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          group('when the clock comes to 14:01, and it goes on,', () {
            late List<Line> lines;
            late List<Line> drawn;

            setUpAll(() async {
              world.clock.moveTo(fiveHoursBack.add(const Duration(minutes: 1)));
              await until(
                () => world.chats.typedInto(agent.agentId).contains(resumeNote),
                what: 'its try at the reset',
              );
              lines = linesOf(world, agent.chatId);
              final page = await world.chats.chats.transcripts.page(
                agent.chatId,
              );
              drawn = tuplesOf(
                page.items.where((item) => item.kind == ChatItemKind.limitWait),
              );
            });

            test(
              'then its lines keep its wait for Second\'s five hours, resuming at 14:01, after its limit\'s.',
              () {
                expect(lines, [
                  (
                    ChatItemKind.limitReached,
                    'Second',
                    null,
                    UsageWindowKind.fiveHours,
                    null,
                  ),
                  (
                    ChatItemKind.limitWait,
                    'Second',
                    LimitWait.itsReset,
                    UsageWindowKind.fiveHours,
                    tryPast(fiveHoursBack),
                  ),
                ]);
              },
            );

            test(
              'then its page draws its wait\'s line, for Second\'s five hours.',
              () {
                expect(drawn, [
                  (
                    ChatItemKind.limitWait,
                    'Second',
                    LimitWait.itsReset,
                    UsageWindowKind.fiveHours,
                    tryPast(fiveHoursBack),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Main with room and a five-hour window of its own, and a Claude chat on Second whose screen asks what to do at its limit,',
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
            agent = await world.chatOn('Second', 'l619-wait-answered');
            final terminals = world.chats.chats.terminals;
            terminals.screens[agent.agentId] = claudeLimitScreen([
              stopAndWait,
              waitHere,
            ]);
            terminals.onKeys = (terminal, keys) {
              if (terminal != agent.agentId) return;
              terminals.screens[terminal] = claudeHeldScreen();
            };
          });

          test(
            'when its turn stops on Second\'s five hours, resetting at 14:00, and Ruddr answers for you, '
            'then its one wait\'s line says it resumes at 14:00, as Claude goes on by itself then (L619).',
            () async {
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
                what: 'the answer\'s line',
              );

              final page = await world.chats.chats.transcripts.page(
                agent.chatId,
              );
              expect(
                tuplesOf(
                  page.items.where(
                    (item) => item.kind == ChatItemKind.limitWait,
                  ),
                ),
                [
                  (
                    ChatItemKind.limitWait,
                    'Second',
                    LimitWait.itsReset,
                    UsageWindowKind.fiveHours,
                    fiveHoursBack,
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, and a Claude chat on Second, which you pinned there,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's221-wait-week');
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          test(
            'when its turn stops on Second\'s week, resetting Nov 29 at 04:00, '
            'then its page draws its wait for Second\'s week, resuming Nov 29 at 04:01.',
            () async {
              await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: secondWeekBack,
                rateLimitType: 'seven_day',
              );

              final page = await world.chats.chats.transcripts.page(
                agent.chatId,
              );
              expect(
                tuplesOf(
                  page.items.where(
                    (item) => item.kind == ChatItemKind.limitWait,
                  ),
                ),
                [
                  (
                    ChatItemKind.limitWait,
                    'Second',
                    LimitWait.itsReset,
                    UsageWindowKind.week,
                    tryPast(secondWeekBack),
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, and two Claude chats on Second, the second pinned there, the first\'s turn stopped on Second\'s week, resetting Nov 29 at 04:00,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) pinned;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
              others: {'Second': bothWithRoom},
            );
            final first = await world.chatOn('Second', 's221-week-first');
            pinned = await world.chatOn('Second', 's221-wait-longest');
            await world.chats.chats.agents.pinSubscription(
              pinned.chatId,
              pinned: true,
            );
            await world.limitOf(
              first,
              id: 'week',
              at: at,
              resetsAt: secondWeekBack,
              rateLimitType: 'seven_day',
            );
          });

          test(
            'when the pinned chat\'s turn stops on Second\'s five hours, resetting at 14:00, '
            'then its page draws its wait for Second\'s week, resuming Nov 29 at 04:01, which holds it out longest.',
            () async {
              await world.limitOf(
                pinned,
                id: 'five-hours',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

              final page = await world.chats.chats.transcripts.page(
                pinned.chatId,
              );
              expect(
                tuplesOf(
                  page.items.where(
                    (item) => item.kind == ChatItemKind.limitWait,
                  ),
                ),
                [
                  (
                    ChatItemKind.limitWait,
                    'Second',
                    LimitWait.itsReset,
                    UsageWindowKind.week,
                    tryPast(secondWeekBack),
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        'Given Second with its five hours all used until 14:00 and its week with room, and a Claude chat on Main whose turn stopped on Main\'s week, waiting to move to Second as Second\'s five hours reset (rule 2),',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
              others: {
                'Second': [
                  fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
                  weekWindow(used: 20, resetsAt: secondWeekBack),
                ],
              },
            );
            agent = await world.chatOn('Main', 's221-wait-moves');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: mainWeekBack,
              rateLimitType: 'seven_day',
            );
          });

          group(
            'when the clock comes to 14:01, and it moves to Second, its new process reporting in,',
            () {
              late List<Line> lines;

              setUpAll(() async {
                world.clock.moveTo(
                  fiveHoursBack.add(const Duration(minutes: 1)),
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its move\'s run',
                );
                await world.chats.status(
                  latestTerminalOf(world, agent.chatId),
                  'idle',
                );
                await until(
                  () => linesOf(world, agent.chatId).any(
                    (line) => line.$1 == ChatItemKind.switchedSubscription,
                  ),
                  what: 'its switch\'s line',
                );
                lines = linesOf(world, agent.chatId);
              });

              test(
                'then its lines keep its wait to move to Second, resuming at 14:01, between its limit\'s and its switch\'s.',
                () {
                  expect(lines, [
                    (
                      ChatItemKind.limitReached,
                      Subscriptions.main,
                      null,
                      UsageWindowKind.week,
                      null,
                    ),
                    (
                      ChatItemKind.limitWait,
                      'Second',
                      LimitWait.moveAt,
                      UsageWindowKind.fiveHours,
                      tryPast(fiveHoursBack),
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      'Second',
                      null,
                      null,
                      null,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        "Given Main alone, its account reading its week 20% used until Nov 30 at 14:00 and its Fable week 90% used until Nov 29 at 12:00, models.yaml naming Opus and Fable, and a Fable chat on Main, which you pinned there,",
        () {
          final fableBack = DateTime.utc(2026, 11, 29, 12);
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [
                weekWindow(used: 20, resetsAt: mainWeekBack),
                modelWindow('Fable', used: 90, resetsAt: fableBack),
              ],
              models: await listing(
                'claude:\n'
                '  models:\n'
                '    Opus: claude-opus-5-5\n'
                '    Fable: claude-fable-5-2\n',
              ),
            );
            agent = await world.chatOn(
              Subscriptions.main,
              's502-fable-week',
              model: 'Fable',
            );
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          group(
            'when its turn stops on its usage limit, which Claude says resets Nov 29 at 12:00, as its Fable week does,',
            () {
              late Interruption held;

              setUpAll(() async {
                await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: fableBack,
                  rateLimitType: null,
                );
                await until(
                  () =>
                      world.chats.interruptionOf(agent.chatId)?.waitsFor !=
                      null,
                  what: 'its wait',
                );
                held = world.chats.interruptionOf(agent.chatId)!;
              });

              test(
                "then its limit's line and its wait's line name Main's Fable week, the wait resuming Nov 29 at 12:01 (S502).",
                () {
                  expect(
                    [
                      for (final line in world.chats.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        (
                          line.kind,
                          line.subscriptionLine?.subscription,
                          line.subscriptionLine?.waitsFor,
                          line.subscriptionLine?.window,
                          line.subscriptionLine?.model,
                          line.subscriptionLine?.goesOnAt,
                        ),
                    ],
                    [
                      (
                        ChatItemKind.subscriptionChoice,
                        Subscriptions.main,
                        null,
                        null,
                        null,
                        null,
                      ),
                      (
                        ChatItemKind.limitReached,
                        Subscriptions.main,
                        null,
                        UsageWindowKind.model,
                        'Fable',
                        null,
                      ),
                      (
                        ChatItemKind.limitWait,
                        Subscriptions.main,
                        LimitWait.itsReset,
                        UsageWindowKind.model,
                        'Fable',
                        tryPast(fableBack),
                      ),
                    ],
                  );
                },
              );

              test(
                "then its row's wait names Fable's own week, as Interrupted and its team read it (S502).",
                () {
                  expect(
                    (held.window, held.waitsWindow, held.model, held.waitsFor),
                    (
                      UsageWindowKind.model,
                      UsageWindowKind.model,
                      'Fable',
                      LimitWait.itsReset,
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        "Given Main alone, its account reading its week 20% used until Nov 30 at 14:00 and its Fable week 90% used until Nov 29 at 12:00, models.yaml naming Opus and Fable, and a Fable chat on Main,",
        () {
          final fableBack = DateTime.utc(2026, 11, 29, 12);
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [
                weekWindow(used: 20, resetsAt: mainWeekBack),
                modelWindow('Fable', used: 90, resetsAt: fableBack),
              ],
              models: await listing(
                'claude:\n'
                '  models:\n'
                '    Opus: claude-opus-5-5\n'
                '    Fable: claude-fable-5-2\n',
              ),
            );
            agent = await world.chatOn(
              Subscriptions.main,
              's502-fable-room',
              model: 'Fable',
            );
          });

          test(
            'when its turn stops on its usage limit, which Claude says resets Nov 29 at 12:00, as its Fable week does, '
            "then its row's limit names Fable's own week, while its wait is for room, which no subscription has until Nov 29 at 12:00 (S502).",
            () async {
              await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fableBack,
                rateLimitType: null,
              );
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor != null,
                what: 'its wait',
              );
              final held = world.chats.interruptionOf(agent.chatId)!;

              expect(
                (
                  held.window,
                  held.model,
                  held.waitsFor,
                  held.waitsWindow,
                  held.goesOnAt,
                ),
                (
                  UsageWindowKind.model,
                  'Fable',
                  LimitWait.room,
                  null,
                  fableBack,
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
