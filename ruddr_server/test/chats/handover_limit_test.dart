import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import 'support/fake_clock.dart';
import 'support/handover_fixtures.dart';
import 'support/limit_world.dart';
import 'support/pick_fixtures.dart';

/// A chat a usage limit holds moves to another agent without waiting for
/// its reset (S650, item 6): its hold ends with the agent it held, and the
/// next agent runs at once on your message.
void main() {
  final at = DateTime.utc(2026, 12, 23, 9);
  final mainWeekBack = DateTime.utc(2026, 12, 27, 14);

  withServerpod(
    'A chat a usage limit holds moves to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given Claude on Main, its turn stopped on Main\'s week, resetting Dec 27 at 14:00, with no other subscription, and Codex picked to take it over,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
              models: await listing(handoverModels),
            );
            agent = await world.chatOn('Main', 's650-l');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: mainWeekBack,
              rateLimitType: 'seven_day',
            );
            await world.chats.chats.agents.pickAgent(
              agent.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          group('when your message "Go on with Codex." goes,', () {
            setUpAll(() async {
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                'Go on with Codex.',
              );
              await until(
                () => world.chats
                    .runsFor(agent.chatId)
                    .any((argv) => argv.contains('codex')),
                what: 'Codex\'s run',
              );
              await until(
                () => world.chats.interruptionOf(agent.chatId) == null,
                what: 'its hold\'s end',
              );
            });

            test(
              'then Codex runs at once, before the reset, and no limit holds the chat any more.',
              () {
                expect(
                  [
                    world.chats.runsFor(agent.chatId).last,
                    world.chats.interruptionOf(agent.chatId),
                    world.clock.now().isBefore(mainWeekBack),
                  ],
                  [contains('codex'), null, true],
                );
              },
            );
          });
        },
      );
    },
  );
}
