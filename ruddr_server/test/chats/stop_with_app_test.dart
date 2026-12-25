import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_clock.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// The agents of a Ruddr that's gone from its Mac (A539; platform.md,
/// *macOS*): each ends as Pause all ends it, its session kept for the day
/// Ruddr is back, one that waits for your answer too.
void main() {
  withServerpod(
    'The agents of a Ruddr that is gone',
    (builder, _) {
      group(
        'Given an idle Claude chat reporting session "gone-idle", and another reporting "gone-asks", blocked on a question,',
        () {
          late FakeClock clock;
          late PauseWorld world;
          late AgentView idle;
          late AgentView asks;

          setUpAll(() async {
            clock = FakeClock(DateTime.now().toUtc());
            world = await PauseWorld.start(builder, pullClock: clock);
            (idle, _) = await idleChat(world, 'gone-idle');
            (asks, _) = await idleChat(world, 'gone-asks');
            world.terminals.status(asks.id, 'blocked', kind: 'question');
            await until(
              () =>
                  world.agents.agents[asks.id]?.status?.state ==
                  AgentState.blocked,
              what: 'the second to be blocked',
            );
          });

          group(
            "when the server stops them as its app is gone, and the pull's minute passes with no answer,",
            () {
              late List<Chat> stored;

              setUpAll(() async {
                final stopped = world.pauses.stopAll();
                await until(
                  () => world.agents.recordOf(idle.chatId)?.stand is m.Paused,
                  what: 'the idle one to be paused',
                );
                clock.moveTo(clock.now().add(world.pauses.stopWithin));
                await stopped;
                stored = [
                  for (final agent in [idle, asks])
                    (await Chat.db.findById(builder.build(), agent.chatId))!,
                ];
              });

              test('then the terminal of each has ended.', () {
                expect(
                  [
                    for (final agent in [idle, asks])
                      world.callsTo(agent.id).contains('terminal.kill'),
                  ],
                  [true, true],
                );
              });

              test('then both are paused on disk, held for Resume all.', () {
                expect(
                  [
                    for (final chat in stored)
                      (
                        chat.agentState.pausedAt != null,
                        chat.agentState.inPauseAll,
                      ),
                  ],
                  [(true, true), (true, true)],
                );
              });

              test('then each keeps its session.', () {
                expect(
                  [for (final chat in stored) chat.sessionId],
                  ['gone-idle', 'gone-asks'],
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
