import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('The screen contract', (sessionBuilder, endpoints) {
    group(
      'Given a finished agent whose terminal still has its last screen,',
      () {
        late ChatWorld world;
        late AgentView agent;
        const text = 'Completed.\n';

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] = text;
          final ended = terminalEnds(world.agents, agent.chatId, agent.id);
          await world.agents.gateway.kill(agent.id);
          await ended();
        });

        test(
          'when its screen is read, '
          'then the final screen is still available.',
          () async {
            final screen = await world.agents.screen(agent.id);

            expect(screen, text);
          },
        );
      },
    );

    group('Given an agent whose terminal has been removed,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        await world.agents.stop(agent.id);
        await until(() => !world.agents.agents.containsKey(agent.id));
      });

      test(
        'when its screen is read, '
        'then the agent is not found.',
        () async {
          final failure = await failureOf(() => world.agents.screen(agent.id));

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.notFound,
            ),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

List<ChatItem> notices(List<ChatEvent> events) => [
  for (final event in events)
    for (final item in event.items ?? <ChatItem>[])
      if (item.kind == ChatItemKind.notice) item,
];

Future<Object?> failureOf(Future<void> Function() action) async {
  try {
    await action();
    return null;
  } catch (error) {
    return error;
  }
}
