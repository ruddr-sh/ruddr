import 'package:command_server/src/agents/screen_keys.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  test(
    'Given Shift+Tab, which Claude\'s TUI cycles its modes with, '
    'when it is pressed, '
    'then hc gets its own name for it and the chat line names it.',
    () {
      expect(pressOf('shift+tab'), (hc: 'shift+tab', shown: 'Shift+Tab'));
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

      group('when you press Shift+Tab,', () {
        late List<String?> lines;

        setUpAll(() async {
          await world.agents.keys(agent.id, 'shift+tab');
          List<String?> notices() => [
            for (final event in events)
              for (final item in event.items ?? <ChatItem>[])
                if (item.kind == ChatItemKind.notice) item.text,
          ];
          await until(() => notices().isNotEmpty);
          lines = notices();
        });

        test('then hc pressed shift+tab in its terminal.', () {
          expect(world.terminals.pressed, ['${agent.id} shift+tab']);
        });

        test('then the chat shows "You pressed Shift+Tab".', () {
          expect(lines, ['You pressed Shift+Tab']);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
