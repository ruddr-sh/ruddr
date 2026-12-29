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

      test(
        'Given Claude on Main, its turn stopped on Main\'s week, and its chat moved to Codex by your message, '
        'when hc says Codex\'s process is in error before any turn of its own, '
        'then its chat reads that error, and no limit.',
        () async {
          final world = await LimitWorld.start(
            builder,
            clock: FakeClock(at),
            main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
            models: await listing(handoverModels),
          );
          final agent = await world.chatOn('Main', 's701-moved');
          await world.limitOf(
            agent,
            id: 'limit',
            at: at,
            resetsAt: mainWeekBack,
            rateLimitType: 'seven_day',
          );
          final agents = world.chats.chats.agents;
          await agents.pickAgent(
            agent.chatId,
            NextAgent(agentKind: AgentKind.codex),
          );
          await agents.sendToChat(agent.chatId, 'Go on with Codex.');
          await until(
            () =>
                world.chats.runsFor(agent.chatId).last.contains('codex') &&
                world.chats.interruptionOf(agent.chatId) == null,
            what: 'Codex\'s run, its chat held no more',
          );
          final codex = world.chats.latestTerminalOf(agent.chatId);
          await world.chats.chats.labelSession(
            codex,
            sessionId: 's701-codex',
            path: await newTranscript('s701-codex'),
          );

          await world.chats.status(codex, 'error');
          await until(
            () =>
                world.chats.interruptionOf(agent.chatId) != null ||
                world.chats.chats.list.rowOf(agent.chatId)?.stopped != null,
            what: 'its stop, or a limit',
          );

          expect(
            (
              stopped: world.chats.chats.list.rowOf(agent.chatId)?.stopped,
              limit: world.chats.interruptionOf(agent.chatId)?.cause,
            ),
            (stopped: AgentStop.error, limit: null),
          );
        },
      );

      group(
        'Given Claude on Main, its turn stopped on Main\'s week, resetting Dec 27 at 14:00, with Codex picked to take it over, your message "Go on with Codex." gone, and Codex up at its sign-in,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late Interruption held;
          late String codex;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: mainWeekBack)],
              models: await listing(handoverModels),
            );
            agent = await world.chatOn('Main', 's738-l');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: mainWeekBack,
              rateLimitType: 'seven_day',
            );
            held = world.chats.interruptionOf(agent.chatId)!;
            await world.chats.chats.agents.pickAgent(
              agent.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
            await world.chats.chats.agents.sendToChat(
              agent.chatId,
              'Go on with Codex.',
              sendId: 's738-l-send',
            );
            await until(
              () => world.chats.runsFor(agent.chatId).last.contains('codex'),
              what: 'Codex\'s run',
            );
            codex = world.chats.latestTerminalOf(agent.chatId);
          });

          group('when Codex\'s process ends there, and the week resets,', () {
            late Interruption? after;
            late int runsBefore;

            setUpAll(() async {
              world.chats.chats.terminals.exit(codex);
              await until(
                () =>
                    world.chats.chats.agents.chat(agent.chatId)?.agentKind ==
                    AgentKind.claude,
                what: 'the chat back on Claude',
              );
              after = world.chats.interruptionOf(agent.chatId);
              runsBefore = world.chats.runsFor(agent.chatId).length;
              world.clock.moveTo(
                mainWeekBack.add(const Duration(minutes: 5)),
              );
              await until(
                () => world.chats.runsFor(agent.chatId).length > runsBefore,
                what: 'Claude\'s run at its reset',
              );
            });

            test(
              'then that limit holds Claude again, until the same reset, nothing run before it (S738).',
              () {
                expect(
                  [after?.cause, after?.resetsAt, after?.nextTryAt, runsBefore],
                  [
                    InterruptionCause.usageLimit,
                    held.resetsAt,
                    held.nextTryAt,
                    2,
                  ],
                );
              },
            );

            test(
              'then Claude goes on at the reset, on session "s738-l" (S738).',
              () {
                expect(
                  world.chats.runsFor(agent.chatId).last,
                  containsAllInOrder(['claude', '--resume', 's738-l']),
                );
              },
            );
          });
        },
      );
    },
  );
}
