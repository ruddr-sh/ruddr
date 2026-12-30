import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

// Exercise the checked-in client against the server's generated wire model.
// ignore: avoid_relative_lib_imports
import '../../../ruddr_client/lib/src/protocol/agents/screen_view.dart'
    as client;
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
            final view = await world.agents.screen(agent.id);

            expect(view.text, text);
            expect(view.readAt.isUtc, isTrue);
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

  group(
    'Given a server screen with Unicode, line breaks and a UTC read time,',
    () {
      late ScreenView screen;
      const text = '❯ 1. Yes\n  2. Não\n';
      final readAt = DateTime.utc(2026, 11, 7, 12, 30, 15, 123);

      setUpAll(() {
        screen = ScreenView(text: text, readAt: readAt);
      });

      group('when its wire JSON is decoded by the checked-in client,', () {
        late client.ScreenView received;

        setUpAll(() {
          final wire = jsonDecode(jsonEncode(screen.toJsonForProtocol()));
          received = client.ScreenView.fromJson(wire);
        });

        test('then the client receives the screen text without changes.', () {
          expect(received.text, text);
        });

        test('then the client receives the UTC time it was read.', () {
          expect(received.readAt, readAt);
          expect(received.readAt.isUtc, isTrue);
        });
      });
    },
  );

  test(
    'Given a screen wire payload with an extra field and an empty screen, '
    'when the checked-in client decodes it, '
    'then an empty screen is preserved and the extra field is ignored.',
    () {
      final readAt = DateTime.utc(2026, 11, 7);
      final wire = ScreenView(text: '', readAt: readAt).toJsonForProtocol()
        ..['futureField'] = 'new server data';

      final received = client.ScreenView.fromJson(wire);

      expect(received.text, isEmpty);
      expect(received.readAt, readAt);
    },
  );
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
