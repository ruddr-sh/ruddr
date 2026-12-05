import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';

/// A chat whose row names `cursor`, the agent Ruddr ran before S316,
/// which no server runs since Cursor went: it reads as any kind the server
/// doesn't know, AgentKind's default, `unknown` (agent_kind.spy.yaml), an
/// agent with no program, so its row carries none of its agent's words.
void main() {
  withServerpod(
    'A chat of an agent the server no longer runs',
    (
      sessionBuilder,
      _,
    ) {
      group(
        'Given a chat whose row and terminal name cursor, as a server from before S316 left them, '
        'and hc reports it working with the words "Listing entries in the working directory",',
        () {
          late int chatId;
          late List<Map<String, Object?>> terminals;

          setUpAll(() async {
            final before = await ChatWorld.start(sessionBuilder);
            final agent = await before.launch();
            chatId = agent.chatId;
            before.terminals.status(
              agent.id,
              'working',
              msg: 'Listing entries in the working directory',
            );
            await until(
              () =>
                  before.list.rowOf(chatId)?.status?.state ==
                  AgentState.working,
            );
            terminals = [
              for (final record in before.terminals.records.values)
                {
                  ...record,
                  'labels': {
                    ...(record['labels']! as Map<String, Object?>),
                    'ruddr.agent': 'cursor',
                  },
                },
            ];
            await before.close();
            await sessionBuilder.build().db.unsafeExecute(
              'UPDATE "chat" SET "agentKind" = \'cursor\' WHERE "id" = $chatId',
            );
          });

          group('when the server starts again,', () {
            late ChatWorld world;

            setUpAll(() async {
              world = await ChatWorld.start(
                sessionBuilder,
                hcTerminals: terminals,
              );
              await until(() => world.list.rowOf(chatId)?.status != null);
            });

            test(
              'then its row reads its agent as one the server doesn\'t know.',
              () {
                expect(world.list.rowOf(chatId)!.agentKind, AgentKind.unknown);
              },
            );

            test('then its row says it at work, with no words.', () {
              final status = world.list.rowOf(chatId)!.status;
              expect(
                (status?.state, status?.message),
                (AgentState.working, null),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
