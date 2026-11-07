import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Every item only the live tail brings has an id starting with `live:`,
/// which tells the app that no page brings it back (SPEC §12.3).
void main() {
  withServerpod('A key\'s line id', (sessionBuilder, endpoints) {
    group('Given a watched chat whose agent is live,', () {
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
        await until(
          () => events.any((event) => event.kind == ChatEventKind.resync),
        );
      });

      test(
        'when Enter is pressed, '
        'then its line\'s id starts with live:key:.',
        () async {
          await world.agents.keys(agent.id, 'enter');
          await until(
            () => events.any(
              (event) =>
                  event.items?.any(
                    (item) => item.kind == ChatItemKind.notice,
                  ) ??
                  false,
            ),
          );
          final line = [
            for (final event in events)
              for (final item in event.items ?? <ChatItem>[])
                if (item.kind == ChatItemKind.notice) item,
          ].single;

          expect(line.id, startsWith('live:key:'));
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
