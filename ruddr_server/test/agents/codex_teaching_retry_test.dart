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
  withServerpod('Skills hc refused', (builder, _) {
    group(
      'Given an old Codex session at rest, your "Look at the parser." with its skills ahead of it awaiting hc\'s answer,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late Completer<void> release;
        late Future<Object?> first;
        const skills = TaughtSkills(
          ruddr: 'Use ruddr.',
          quiet: 'Work quietly.',
        );

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          world.terminals.status(agent.id, 'idle');
          await until(
            () =>
                world.agents.agents[agent.id]?.status?.state == AgentState.idle,
            what: 'its agent idle',
          );
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final arrived = Completer<void>();
          final answer = world.core.onCall;
          var asked = false;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && !asked) {
              asked = true;
              arrived.complete();
              await release.future;
              throw FakeHcError('internal', 'nothing typed');
            }
            return answer(method, params);
          };
          first = world.agents
              .sendToChat(agent.chatId, 'Look at the parser.')
              .then<Object?>((_) => null, onError: (Object error) => error);
          await untilDone(
            arrived.future,
            'hc asked to type "Look at the parser."',
          );
        });

        group(
          'when you send "And at its tests." before hc refuses the first, and "Then at its docs." after it,',
          () {
            late Object? refused;
            late List<Object?> typed;
            late Chat stored;

            setUpAll(() async {
              final second = world.agents.sendToChat(
                agent.chatId,
                'And at its tests.',
              );
              await pumpEventQueue();
              release.complete();
              refused = await first;
              await second;
              await world.agents.sendToChat(agent.chatId, 'Then at its docs.');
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
              'then the second takes the skills hc refused with the first, and the third goes in alone.',
              () {
                expect(refused, isA<AgentException>());
                expect(typed, [
                  '<ruddr-skills>\nUse ruddr.\n\nWork quietly.\n</ruddr-skills>\nLook at the parser.',
                  '<ruddr-skills>\nUse ruddr.\n\nWork quietly.\n</ruddr-skills>\nAnd at its tests.',
                  'Then at its docs.',
                ]);
              },
            );

            test('then only the accepted one leaves its hash on disk.', () {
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
