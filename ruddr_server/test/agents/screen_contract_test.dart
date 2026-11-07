import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

// Exercise the checked-in client against the server's generated wire model.
// ignore: avoid_relative_lib_imports
import '../../../command_client/lib/src/protocol/agents/screen_view.dart'
    as client;
import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('The screen contract', (sessionBuilder, endpoints) {
    group('Given a watched chat and a clock fixed within one millisecond,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> events;
      final now = DateTime.utc(2026, 11, 7, 12, 0, 0, 123);

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder, now: () => now);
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

      group('when four key presses complete concurrently,', () {
        late List<ChatItem> lines;
        late List<ChatEvent> itemEvents;
        late ChatPage page;
        late ChatEvent reopened;

        setUpAll(() async {
          await Future.wait([
            world.agents.keys(agent.id, 'esc'),
            world.agents.keys(agent.id, 'y'),
            world.agents.keys(agent.id, 'Y'),
            world.agents.keys(agent.id, ' '),
          ]);
          await until(() => notices(events).length == 4);
          lines = notices(events);
          itemEvents = events
              .where((event) => event.kind == ChatEventKind.items)
              .toList();
          page = await world.streams.page(agent.chatId);
          reopened = await world.streams.watch(agent.chatId).first;
        });

        test(
          'then each press has its own id even though all timestamps are equal.',
          () {
            expect(lines.map((line) => line.at), everyElement(now));
            expect({for (final line in lines) line.id}, hasLength(4));
          },
        );

        test('then one information line arrives per press.', () {
          expect(itemEvents, hasLength(4));
          expect(
            itemEvents.map((event) => event.items!.length),
            everyElement(1),
          );
          expect(
            lines.map((line) => line.text),
            unorderedEquals([
              'You pressed Esc',
              'You pressed "y"',
              'You pressed "Y"',
              'You pressed Space',
            ]),
          );
          expect(lines.map((line) => line.queued), everyElement(isFalse));
          expect(lines.map((line) => line.running), everyElement(isFalse));
          expect(lines.map((line) => line.truncated), everyElement(isFalse));
        });

        test('then history contains none of the presses.', () {
          expect(page.items, isEmpty);
        });

        test('then reopening the chat does not replay the presses.', () {
          expect(reopened.kind, ChatEventKind.resync);
          expect(reopened.items, isEmpty);
        });
      });
    });

    group('Given a watched chat with a live agent and an unsupported key,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> events;
      const key = '?';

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

      group('when that key is attempted before Enter,', () {
        late Object? failure;
        late List<ChatItem> lines;
        late List<Object?> sentKeys;

        setUpAll(() async {
          failure = await failureOf(() => world.agents.keys(agent.id, key));
          await world.agents.keys(agent.id, 'enter');
          await until(() => notices(events).isNotEmpty);
          lines = notices(events);
          sentKeys = [
            for (final (method, params) in world.core.calls)
              if (method == 'terminal.keys') params['keys'],
          ];
        });

        test('then the unsupported key is invalid and never reaches hc.', () {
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
        });

        test('then only Enter produces an information line.', () {
          expect(lines.map((line) => line.text), ['You pressed Enter']);
        });
      });
    });

    group('Given a watched live agent whose core refuses Esc,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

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
        'when Esc is attempted before Enter, '
        'then the error is returned and only the accepted press reaches the chat.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, 'esc'),
          );
          await world.agents.keys(agent.id, 'enter');
          await until(() => notices(events).isNotEmpty);
          final lines = notices(events);

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(lines.map((line) => line.text), ['You pressed Enter']);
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
          await world.agents.gateway.kill(agent.id);
          await until(() => world.agents.agents[agent.id]?.live == false);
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

    group('Given a watched chat and another chat with a live agent,', () {
      late ChatWorld world;
      late AgentView watched;
      late AgentView other;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        watched = await world.launch();
        other = await world.launch();
        events = [];
        final subscription = world.streams
            .watch(watched.chatId)
            .listen(events.add);
        addTearDown(subscription.cancel);
        await until(
          () => events.any((event) => event.kind == ChatEventKind.resync),
        );
      });

      test(
        'when Enter is pressed in the other agent before Esc in the watched agent, '
        'then the watched chat sees only its own press.',
        () async {
          await world.agents.keys(other.id, 'enter');
          await world.agents.keys(watched.id, 'esc');
          await until(() => notices(events).isNotEmpty);
          final lines = notices(events);

          expect(lines.map((line) => line.text), ['You pressed Esc']);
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
