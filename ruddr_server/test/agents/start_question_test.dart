import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A message for an agent that stands at a question of its own as it starts
/// is held till it's in: typed, it would answer that question. Once you
/// answer it, it starts again (SPEC §8.3; S604, S677).
void main() {
  withServerpod(
    'An agent\'s question as it starts',
    (
      sessionBuilder,
      _,
    ) {
      group('Given a Codex chat that asks about its folder as it starts,', () {
        late ChatWorld world;
        late AgentView agent;

        /// What was typed into the chat's agent, in order.
        List<Object?> typed() => [
          for (final (method, params) in world.core.calls)
            if (method == 'terminal.send' && params['terminal'] == agent.id)
              params['text'],
        ];

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.terminals.record(
            agent.id,
            'startup/trust',
            'blocked',
            kind: 'permission',
          );
          await until(
            () => world.list.rowOf(agent.chatId)?.stopped != null,
            what: 'its question told',
          );
        });

        group('when you send it "Fix the typo.",', () {
          setUp(() async {
            await world.agents.sendToChat(agent.chatId, 'Fix the typo.');
          });

          test('then nothing is typed at its question.', () {
            expect(typed(), isEmpty);
          });

          test('then it waits in its chat.', () {
            expect(
              [for (final it in world.agents.heldOf(agent.chatId)) it.text],
              ['Fix the typo.'],
            );
          });
        });

        test(
          'when you answer it, hc telling nothing more of it yet, '
          'then its row starts again, with no stop.',
          () async {
            world.terminals.recordsGone(agent.id);
            await until(
              () => world.list.rowOf(agent.chatId)?.startingSince != null,
              what: 'its start again',
            );

            expect(world.list.rowOf(agent.chatId)?.stopped, isNull);
          },
        );

        test(
          'when you send it "Fix the typo." and it is in once you answer it, '
          'then it gets "Fix the typo.".',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the typo.');
            world.terminals.status(agent.id, 'idle');
            await until(() => typed().isNotEmpty, what: 'the message typed');

            expect(typed(), ['Fix the typo.']);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
