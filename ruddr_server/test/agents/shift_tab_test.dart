import 'package:ruddr_server/src/agents/screen_keys.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  test(
    'Given Shift+Tab, which Claude\'s TUI cycles its modes with, '
    'when it is pressed, '
    'then hc gets its own name for it.',
    () {
      expect(pressOf('shift+tab'), 'shift+tab');
    },
  );

  withServerpod('Shift+Tab in the screen view', (sessionBuilder, endpoints) {
    group('Given a watched chat whose Claude agent is live,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        events = [];
        final subscription = world.streams
            .watch(agent.chatId)
            .listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
      });

      group('when you press Shift+Tab, and its agent then works,', () {
        late List<String?> lines;

        setUpAll(() async {
          await world.agents.keys(agent.id, 'shift+tab');
          // The chat's events go out in order: its status after the press.
          world.terminals.status(agent.id, 'working');
          await until(
            () => events.any(
              (event) =>
                  event.kind == ChatEventKind.status &&
                  event.status?.state == AgentState.working,
            ),
          );
          lines = [
            for (final event in events)
              for (final item in event.items ?? <ChatItem>[])
                if (item.kind == ChatItemKind.notice) item.text,
          ];
        });

        test('then hc pressed shift+tab in its terminal.', () {
          expect(world.terminals.pressed, ['${agent.id} shift+tab']);
        });

        test('then the chat shows no line for the press.', () {
          expect(lines, isEmpty);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
