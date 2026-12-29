import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../state/support/state_world.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod(
    'Question receipts after refused teaching',
    (builder, _) {
      group(
        'Given a paused Codex session without skills and its pending question on build,',
        () {
          late StateWorld world;
          late AgentView agent;
          late Teammate caller;

          setUpAll(() async {
            world = await StateWorld.start(
              builder,
              clock: DateTime(2026, 11, 9, 17),
            );
            agent = await world.chats.agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: await scratchFolder('teaching-order'),
              ),
            );
            await until(() => world.chats.agents.agents.containsKey(agent.id));
            caller = (
              agent: agent,
              chatId: agent.chatId,
              token: tokenOf(world.chats.core, agent.chatId),
            );
            await world.state.set(
              caller.token,
              'build',
              title: 'Build',
              markdown: 'Checking',
            );
            await world.chats.pause(
              agent.chatId,
              session: '019a2b3c-0000-7000-8000-000000000047',
            );
            await world.state.ask(agent.chatId, 'build', 'Which check?');
            world.chats.agents.taughtSkills = const TaughtSkills(
              ruddr: '## ruddr: Team.\n\nUse ruddr.',
              quiet: '## quiet: Quiet.\n\nWork quietly.',
            );
            final answer = world.chats.core.onCall;
            var refused = false;
            world.chats.core.onCall = (method, params) async {
              if (method == 'terminal.send') {
                final text = params['text']! as String;
                if (!refused && text.startsWith('<ruddr-skills>')) {
                  refused = true;
                  throw FakeHcError(
                    'unavailable',
                    'still starting; nothing typed',
                  );
                }
                final result = await answer(method, params);
                return result;
              }
              return answer(method, params);
            };
          });

          group(
            'when hc refuses the question, its skills ahead of it, at resume, and the agent becomes ready again,',
            () {
              late StateBlock stored;

              setUpAll(() async {
                await world.chats.agents.resume(agent.chatId);
                final answered = world.chats.agents.lanesAnswered.first;
                final back = await world.chats.readyBack(agent.chatId);
                await answered;
                // Observe the first readiness and its queued state work before
                // reporting the next readiness, without sleeping or consuming a
                // question to make the expected result happen.
                await world.state.watch(agent.chatId).first;
                await world.chats.agents.gateway.get(back.id);
                world.chats.terminals.status(back.id, 'working');
                await until(
                  () =>
                      world.chats.agents.agents[back.id]?.status?.state ==
                      AgentState.working,
                );
                world.chats.terminals.status(back.id, 'idle');
                await until(
                  () =>
                      world.chats.agents.chat(agent.chatId)?.skillsHash != null,
                );
                await world.typedUpTo(caller, 'build', 1);
                stored = (await world.rowsOf(caller)).single;
              });

              test('then the question receipt is kept after delivery.', () {
                expect(stored.typedUpTo, 1);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
