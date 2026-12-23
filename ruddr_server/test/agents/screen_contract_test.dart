import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

// Exercise the checked-in client against the server's generated wire model.
// ignore: avoid_relative_lib_imports
import '../../../ruddr_client/lib/src/protocol/agents/screen_view.dart'
    as client;
import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('The screen contract', (sessionBuilder, endpoints) {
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

      group(
        'when four key presses complete concurrently, and its agent then works,',
        () {
          late List<ChatItem> lines;
          late ChatPage page;
          late ChatEvent reopened;

          setUpAll(() async {
            await Future.wait([
              world.agents.keys(agent.id, 'esc'),
              world.agents.keys(agent.id, 'y'),
              world.agents.keys(agent.id, 'Y'),
              world.agents.keys(agent.id, ' '),
            ]);
            // The chat's events go out in order: its status after the presses.
            world.terminals.status(agent.id, 'working');
            await until(
              () => events.any(
                (event) =>
                    event.kind == ChatEventKind.status &&
                    event.status?.state == AgentState.working,
              ),
            );
            lines = notices(events);
            page = await world.streams.page(agent.chatId);
            reopened = await world.streams.watch(agent.chatId).first;
          });

          test('then hc pressed each of them once.', () {
            expect(
              world.terminals.pressed,
              unorderedEquals([
                '${agent.id} esc',
                '${agent.id} y',
                '${agent.id} shift+y',
                '${agent.id} space',
              ]),
            );
          });

          test('then the chat shows no line for them.', () {
            expect(lines, isEmpty);
          });

          test('then history contains none of the presses.', () {
            expect(page.items, isEmpty);
          });

          test('then reopening the chat does not replay the presses.', () {
            expect(reopened.kind, ChatEventKind.resync);
            expect(reopened.items, isEmpty);
          });
        },
      );
    });

    group('Given a live agent and an unsupported key,', () {
      late ChatWorld world;
      late AgentView agent;
      const key = '?';

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      test(
        'when that key is attempted before Enter, '
        'then the unsupported key is invalid and never reaches hc.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, key),
          );
          await world.agents.keys(agent.id, 'enter');
          final sentKeys = [
            for (final (method, params) in world.core.calls)
              if (method == 'terminal.keys') params['keys'],
          ];

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(sentKeys, [
            ['enter'],
          ]);
        },
      );
    });

    group('Given a live agent whose core refuses Esc,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        final respond = world.core.onCall;
        world.core.onCall = (method, params) {
          if (method == 'terminal.keys' &&
              (params['keys'] as List).single == 'esc') {
            throw FakeHcError('invalid_params', 'refused Esc');
          }
          return respond(method, params);
        };
      });

      test(
        'when Esc is attempted before Enter, '
        'then the error is returned and only the accepted press reaches hc.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, 'esc'),
          );
          await world.agents.keys(agent.id, 'enter');

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(world.terminals.pressed, ['${agent.id} enter']);
        },
      );
    });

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

      test(
        'when Enter is attempted, '
        'then the agent is not found and nothing is sent to hc.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, 'enter'),
          );

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.notFound,
            ),
          );
          expect(
            world.core.calls.where((call) => call.$1 == 'terminal.keys'),
            isEmpty,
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
