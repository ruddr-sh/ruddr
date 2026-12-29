import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import 'support/fake_clock.dart';
import 'support/limit_world.dart';

/// A chat pinned to its subscription (S221; subscriptions.md, Pin a
/// subscription; the limits page's `#pin`, limits/p1 B): the pin holds it
/// where it runs through every limit, each waiting for that limit's own
/// reset, and no rule moves it; an unpin lets the rules decide again at
/// once, and a restart keeps the pin. Main reads no five-hour window, as
/// the owner's account does, so a chat on Second the pin didn't hold would
/// move to Main at Second's five hours or its week (rule 3).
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

  /// Chat [chatId]'s subscription lines in [world], oldest first.
  List<ChatItem> linesOf(LimitWorld world, int chatId) =>
      world.chats.chats.agents.switchLinesOf(chatId);

  withServerpod(
    'A chat pinned to its subscription',
    (builder, _) {
      group(
        'Given Main with room and no five-hour window, and an idle Claude chat on Second, its row in the chat list,',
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
            agent = await world.chatOn('Second', 's221-pin-row');
            await until(
              () =>
                  world.chats.chats.list.rowOf(agent.chatId)?.subscription ==
                  'Second',
              what: 'its row on Second',
            );
          });

          test(
            'when you pin it, '
            'then its row\'s next change reads its pin, from 09:00.',
            () async {
              final list = world.chats.chats.list;
              final changed = list.changes
                  .map((event) => event.row)
                  .firstWhere((row) => row?.chatId == agent.chatId);

              await world.chats.chats.agents.pinSubscription(
                agent.chatId,
                pinned: true,
              );
              final row = await changed;

              expect(row?.pinnedAt, at);
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, and a Claude chat on Second, which you pinned there,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: mainWeekOnly,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's221-pinned');
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          test(
            'when its turn stops on Second\'s five hours, resetting at 14:00, '
            'then it waits for Second\'s five hours, going on at 14:00 where it runs, its process not restarted.',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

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
            'when its turn stops on Second\'s week, resetting Nov 29 at 04:00, '
            'then it waits for Second\'s week, going on Nov 29 at 04:00 where it runs, its process not restarted.',
            () async {
              final told = await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: secondWeekBack,
                rateLimitType: 'seven_day',
              );

              expect(
                [
                  told.switchingTo,
                  told.waitsFor,
                  told.waitsOn,
                  told.goesOnAt,
                  runsFor(world, agent.chatId).length,
                ],
                [null, LimitWait.itsReset, 'Second', secondWeekBack, 1],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and no five-hour window, and a Claude chat on Second, which you pinned there, whose turn stopped on Second\'s five hours, resetting at 14:00,',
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
            agent = await world.chatOn('Second', 's221-unpinned');
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );
          });

          group('when you unpin it, and its new process reports in,', () {
            late Interruption? switching;
            late List<ChatItem> lines;

            setUpAll(() async {
              world.machine.terminals.onRun = (_) {
                switching = world.chats.interruptionOf(agent.chatId);
              };
              await world.chats.chats.agents.pinSubscription(
                agent.chatId,
                pinned: false,
              );
              await until(
                () => runsFor(world, agent.chatId).length == 2,
                what: 'its restart\'s run',
              );
              await world.chats.status(
                latestTerminalOf(world, agent.chatId),
                'idle',
              );
              await until(
                () => linesOf(world, agent.chatId).any(
                  (line) => line.kind == ChatItemKind.switchedSubscription,
                ),
                what: 'its switch\'s line',
              );
              lines = linesOf(world, agent.chatId);
            });

            test(
              'then it moves to Main at once, its process restarted on Main\'s login (rule 3).',
              () {
                expect(
                  [switching?.switchingTo, launchedOn(world, agent.chatId)],
                  ['Main', null],
                );
              },
            );

            test(
              'then its lines say you pinned it to Second, Second\'s five hours ran out, it waited for them to resume at 14:01, you unpinned it from Second, then it switched to Main.',
              () {
                expect(
                  [
                    for (final line in lines)
                      (
                        line.kind,
                        line.subscriptionLine?.subscription,
                        line.subscriptionLine?.pinned,
                        line.subscriptionLine?.by,
                        line.subscriptionLine?.waitsFor,
                        line.subscriptionLine?.goesOnAt,
                      ),
                  ],
                  [
                    (
                      ChatItemKind.subscriptionChoice,
                      'Second',
                      true,
                      null,
                      null,
                      null,
                    ),
                    (
                      ChatItemKind.limitReached,
                      'Second',
                      null,
                      null,
                      null,
                      null,
                    ),
                    (
                      ChatItemKind.limitWait,
                      'Second',
                      null,
                      null,
                      LimitWait.itsReset,
                      fiveHoursBack.add(const Duration(minutes: 1)),
                    ),
                    (
                      ChatItemKind.subscriptionChoice,
                      'Second',
                      false,
                      null,
                      null,
                      null,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      Subscriptions.main,
                      null,
                      null,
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
        'Given Main with room and no five-hour window, and a Claude chat on Second, which you pinned there at 09:00,',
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
            agent = await world.chatOn('Second', 's221-restart');
            await world.chats.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          group(
            'when the server starts again, and its turn stops on Second\'s five hours, resetting at 14:00,',
            () {
              late Interruption told;
              late Chat? row;

              setUpAll(() async {
                await world.chats.close();
                await world.restartChats();
                told = await world.limitOf(
                  agent,
                  id: 'limit',
                  at: at,
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                row = world.chats.chats.agents.chat(agent.chatId);
              });

              test(
                'then it waits for Second\'s five hours where it runs, its process not restarted.',
                () {
                  expect(
                    [
                      told.switchingTo,
                      told.waitsFor,
                      told.waitsOn,
                      runsFor(world, agent.chatId).length,
                    ],
                    [null, LimitWait.itsReset, 'Second', 1],
                  );
                },
              );

              test('then its row keeps its pin, from 09:00, by you.', () {
                expect((row?.pinnedAt, row?.pinnedBy), (at, null));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
