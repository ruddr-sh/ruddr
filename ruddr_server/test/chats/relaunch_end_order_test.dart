import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A relaunch ends its agent's terminal and resumes its session at once
/// (SPEC §8.6): the old terminal's end pauses the chat, and the resume
/// takes it back. The old terminal may go from hc only after the new one
/// is back, as when hc is slow to answer its removal: its end is the
/// pause's, never the chat's (the owner's chat 5, K4, 2026-11-09).
void main() {
  withServerpod(
    'A relaunch whose old terminal goes after its new one is back',
    (builder, _) {
      group(
        'Given Claude launched under launch 1, reporting session "s-k4", in a turn, on a server whose launch is newer, '
        'and hc answering its old terminal\'s removal only once its new one is back,',
        () {
          late PauseWorld after;
          late AgentView old;

          setUpAll(() async {
            final before = await PauseWorld.start(builder);
            old = await claudeIn(before, session: 's-k4', state: 'working');
            asLaunchedUnder(before, old, 1);
            await before.close();
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            final answer = after.core.onCall;
            after.core.onCall = (method, params) async {
              if (method == 'terminal.rm' && params['terminal'] == old.id) {
                await until(
                  () =>
                      after.resumedAgentOf(old) != null &&
                      after.stateOf(old.chatId).hcAddress ==
                          after.resumedAgentOf(old)!.id,
                );
              }
              return answer(method, params);
            };
          });

          group(
            'when its turn ends, your "Go on." has it follow the launch, and you send it "Still there?" once it is ready,',
            () {
              late AgentView resumed;
              late Chat stored;
              late Object? refusal;

              setUpAll(() async {
                await after.status(old.id, 'done');
                await workFor(after, old);
                await until(
                  () =>
                      after.resumedAgentOf(old) != null &&
                      after.stateOf(old.chatId).hcAddress ==
                          after.resumedAgentOf(old)!.id,
                  what: 'its agent back',
                );
                resumed = after.resumedAgentOf(old)!;
                await after.status(resumed.id, 'idle');
                await until(
                  () => after.typedInto(resumed.id).isNotEmpty,
                  what: 'your first message in',
                );
                stored = (await Chat.db.findById(
                  builder.build(),
                  old.chatId,
                ))!;
                refusal = await failureOf(
                  () => after.agents.sendToChat(old.chatId, 'Still there?'),
                );
              });

              test(
                'then its chat is not ended, on disk or in the server, and keeps its new terminal.',
                () {
                  expect(
                    [
                      stored.agentState.endedAt,
                      after.stateOf(old.chatId).endedAt,
                      stored.agentState.hcAddress,
                    ],
                    [null, null, resumed.id],
                  );
                },
              );

              test(
                'then both your messages are typed into its new terminal, once each.',
                () {
                  expect(
                    [refusal, after.typedInto(resumed.id)],
                    [
                      null,
                      ['Go on.', 'Still there?'],
                    ],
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
