import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Grok's state and its step's words come from its own report through hc
/// (S317; other-agents.md, Grok's column; AgentProgram.stepWords): what it
/// does now is what it tells hc beside its state, as its recorded turn
/// tells "Count entries listed…" while it runs its call.
void main() {
  withServerpod(
    'Grok\'s state',
    (builder, _) {
      group('Given a Grok chat,', () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          agent = await world.launch(kind: AgentKind.grok);
        });

        test(
          'when hc reports it working with its recorded words "Count entries listed…", '
          'then its row says "Count entries listed…".',
          () async {
            world.terminals.status(
              agent.id,
              'working',
              msg: 'Count entries listed…',
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.status?.message ==
                  'Count entries listed…',
              what: 'its row\'s words',
            );

            expect(
              [
                world.list.rowOf(agent.chatId)?.status?.state,
                world.list.rowOf(agent.chatId)?.status?.message,
              ],
              [AgentState.working, 'Count entries listed…'],
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
