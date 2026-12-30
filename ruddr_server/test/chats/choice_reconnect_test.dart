import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/compaction_world.dart' show claudePermissionMode;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

void main() {
  withServerpod(
    'Relaunch choice reads across reconnect',
    (builder, _) {
      group(
        'Given an idle Claude chat being relaunched for your "Go on.", with its first choices read still waiting on its transcript,',
        () {
          late PauseWorld world;
          late AgentView old;
          final release = Completer<void>();

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(
              world,
              session: 'choices-reconnect',
              model: 'haiku',
              effort: 'low',
              state: 'idle',
              replyModel: 'claude-sonnet-5-5',
              lines: [claudePermissionMode('plan')],
            );
            final read = world.agents.launchInTranscript!;
            final reading = Completer<void>();
            var first = true;
            world.agents.launchInTranscript = (chatId, {after, since}) async {
              if (first) {
                first = false;
                reading.complete();
                await untilDone(release.future, 'the read let go');
              }
              return read(chatId, after: after, since: since);
            };
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            await world.agents.owe(old.chatId, m.OwedLaunch.behind);
            await world.agents.sendToChat(old.chatId, 'Go on.');
            await reading.future.timeout(hangAfter);
          });

          // Its launch waits for that read (S216): it builds on what the
          // read keeps.
          group(
            'when hc reconnects while that read waits, and the read then returns,',
            () {
              late AgentView? replacement;
              late Chat stored;

              setUpAll(() async {
                final connections = world.core.connections;
                for (final client in world.core.subscribers) {
                  client.drop();
                }
                await until(
                  () =>
                      world.core.connections > connections &&
                      world.agents.gateway.connected,
                );
                release.complete();
                await backAgain(world, old);
                final resumed = world.resumedAgentOf(old)!;
                await until(
                  () => world.stateOf(old.chatId).hcAddress == resumed.id,
                  what: 'its row on the agent that came back',
                );
                replacement = world.agents.agentOf(old.chatId);
                stored = (await Chat.db.findById(builder.build(), old.chatId))!;
              });

              test('then the replacement stays alive on the chat.', () {
                expect(
                  (replacement?.live, stored.agentState.endedAt == null),
                  (true, true),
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
