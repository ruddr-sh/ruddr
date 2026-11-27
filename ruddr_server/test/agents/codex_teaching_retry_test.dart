import 'dart:async';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod('Readiness during teaching', (builder, _) {
    group(
      'Given an old Codex session with its first teaching awaiting an hc answer,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late Completer<void> release;
        const skills = TaughtSkills(
          ruddr: 'Use ruddr.',
          quiet: 'Work quietly.',
        );

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final arrived = Completer<void>();
          final answer = world.core.onCall;
          var first = true;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && first) {
              first = false;
              arrived.complete();
              await release.future;
              throw FakeHcError('unavailable', 'nothing typed');
            }
            return answer(method, params);
          };
          world.terminals.status(agent.id, 'idle');
          await arrived.future;
        });

        group(
          'when the agent becomes ready again before hc refuses the first attempt,',
          () {
            late List<Object?> typed;
            late Chat stored;

            setUpAll(() async {
              world.terminals.status(agent.id, 'working');
              await until(
                () =>
                    world.agents.agents[agent.id]?.status?.state ==
                    AgentState.working,
              );
              world.terminals.status(agent.id, 'idle');
              await until(
                () =>
                    world.agents.agents[agent.id]?.status?.state ==
                    AgentState.idle,
              );
              release.complete();
              await until(
                () => world.agents.chat(agent.chatId)?.skillsHash != null,
              );
              typed = [
                for (final (terminal, text, _) in sends(world.core))
                  if (terminal == agent.id) text,
              ];
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test(
              'then the refused skills are retried without another readiness event.',
              () {
                expect(typed, [
                  '<ruddr-skills>\nUse ruddr.\n\nWork quietly.\n</ruddr-skills>',
                  '<ruddr-skills>\nUse ruddr.\n\nWork quietly.\n</ruddr-skills>',
                ]);
              },
            );

            test('then only the accepted attempt leaves its hash on disk.', () {
              expect(
                stored.skillsHash,
                TaughtSkills.hashOf('Use ruddr.\n\nWork quietly.'),
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
