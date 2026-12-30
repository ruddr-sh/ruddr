import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import 'support/pause_world.dart';

/// A row says its chat had a terminal (S32), from the chat's persisted
/// columns: a member whose terminal went before its transcript had anything
/// reads ended, not just started, on any device and after a restart.
void main() {
  withServerpod('Whether a chat had a terminal', (sessionBuilder, _) {
    group('Given the server listing chats,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
      });

      group('when a new chat\'s launch is answered,', () {
        late AgentView agent;
        late ChatListRow? row;

        setUpAll(() async {
          agent = await world.launch();
          row = (await untilDone(
            world.list.watchList().first,
            'the list once it launched',
          )).rows?.where((row) => row.chatId == agent.chatId).singleOrNull;
        });

        test(
          'then its row in a new snapshot says it had a terminal, its agent at it.',
          () {
            expect((row?.agentId, row?.hadTerminal), (agent.id, true));
          },
        );
      });
    });

    group('Given a chat whose agent was just launched,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      group('when its terminal goes before its transcript has anything,', () {
        late ChatListRow? row;

        setUpAll(() async {
          await world.agents.stop(agent.id);
          await until(() => world.list.rowOf(agent.chatId)?.agentId == null);
          row = world.list.rowOf(agent.chatId);
        });

        test(
          'then its row, with no agent and no message, says it had a terminal.',
          () {
            expect(
              (row?.agentId, row?.latestMessage, row?.hadTerminal),
              (null, null, true),
            );
          },
        );
      });
    });

    group(
      'Given a chat whose agent\'s terminal went before its transcript had anything, and the server stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await PauseWorld.start(sessionBuilder);
          agent = await before.launch();
          await before.agents.stop(agent.id);
          await until(() => before.list.rowOf(agent.chatId)?.agentId == null);
          await before.close();
        });

        group('when the server starts again,', () {
          late ChatListRow? row;

          setUpAll(() async {
            final after = await PauseWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.list.rowOf(agent.chatId) != null);
            row = after.list.rowOf(agent.chatId);
          });

          test('then its row says it had a terminal.', () {
            expect(row?.hadTerminal, isTrue);
          });
        });
      },
    );

    group('Given a chat whose agent is idle,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'idle');
        await until(
          () => world.agents.agents[agent.id]?.status?.state == AgentState.idle,
        );
      });

      group('when it pauses, its terminal gone,', () {
        setUpAll(() async {
          await world.pause(agent.chatId, session: 'paused-session');
          await until(() => world.list.rowOf(agent.chatId)?.pausedAt != null);
        });

        test('then its row says it had a terminal.', () {
          expect(world.list.rowOf(agent.chatId)?.hadTerminal, isTrue);
        });
      });
    });

    group('Given a launch whose answer hc never sends,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(
          sessionBuilder,
          runTimeout: const Duration(milliseconds: 200),
        );
        final answer = world.core.onCall;
        world.core.onCall = (method, params) => method == 'terminal.run'
            ? FakeHcCore.noReply
            : answer(method, params);
      });

      group('when the launch gives up waiting,', () {
        late ChatListRow? row;

        setUpAll(() async {
          final known = world.agents.chats.keys.toSet();
          try {
            await world.launch();
          } on AgentException {
            // hc may run it still: its row stays.
          }
          final chatId = world.agents.chats.keys.firstWhere(
            (chatId) => !known.contains(chatId),
          );
          await until(() => world.list.rowOf(chatId) != null);
          row = world.list.rowOf(chatId);
        });

        test('then its chat\'s row says it had no terminal.', () {
          expect(row?.hadTerminal, isFalse);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
