import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('The screen view', (sessionBuilder, endpoints) {
    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<void> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    AgentErrorKind? kindOf(Object? error) =>
        error is AgentException ? error.kind : null;

    group('Given a live Claude agent whose screen shows its own dialog,', () {
      late ChatWorld world;
      late AgentView agent;
      const dialogScreen = '''
 Bash command
   git push origin fix/sync-retry
 Do you want to proceed?
 ❯ 1. Yes
   2. No
''';

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.screens[agent.id] = dialogScreen;
      });

      group('when the app reads its screen,', () {
        late DateTime before;
        late ScreenView view;
        late DateTime after;

        setUpAll(() async {
          before = DateTime.now().toUtc();
          view = await world.agents.screen(agent.id);
          after = DateTime.now().toUtc();
        });

        test('then it gets the screen\'s text.', () {
          expect(view.text, dialogScreen);
        });

        test('then it says when the server read it.', () {
          expect(
            !view.readAt.isBefore(before) && !view.readAt.isAfter(after),
            isTrue,
          );
        });
      });
    });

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

      group('when Esc, y, Y and Space are pressed in order,', () {
        late List<ChatItem> lines;
        late ChatPage page;

        setUpAll(() async {
          for (final key in ['esc', 'y', 'Y', ' ']) {
            await world.agents.keys(agent.id, key);
          }
          List<ChatItem> notices() => [
            for (final event in events)
              for (final item in event.items ?? <ChatItem>[])
                if (item.kind == ChatItemKind.notice) item,
          ];
          await until(() => notices().length == 4);
          lines = notices();
          page = await world.streams.page(agent.chatId);
        });

        test(
          'then hc pressed esc, y, shift+y and space in its terminal, in order.',
          () {
            expect(world.terminals.pressed, [
              '${agent.id} esc',
              '${agent.id} y',
              '${agent.id} shift+y',
              '${agent.id} space',
            ]);
          },
        );

        test('then the chat shows an information line for each press.', () {
          expect(
            [for (final line in lines) line.text],
            [
              'You pressed Esc',
              'You pressed "y"',
              'You pressed "Y"',
              'You pressed Space',
            ],
          );
        });

        test('then each line has an id of its own.', () {
          expect({for (final line in lines) line.id}, hasLength(4));
        });

        test('then the chat\'s history doesn\'t hold them.', () {
          expect(page.items, isEmpty);
        });
      });
    });

    group('Given a live Claude agent,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      test(
        'when you press ?, '
        'then it is refused as invalid and nothing is pressed.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, '?'),
          );

          expect(kindOf(failure), AgentErrorKind.invalid);
          expect(world.terminals.pressed, isEmpty);
        },
      );

      test(
        'when you press f5, '
        'then it is refused as invalid and nothing is pressed.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, 'f5'),
          );

          expect(kindOf(failure), AgentErrorKind.invalid);
          expect(world.terminals.pressed, isEmpty);
        },
      );
    });

    group('Given a Claude agent whose terminal has finished,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.records[agent.id]!['state'] = 'finished';
        world.terminals.push(agent.id, 'finished', {
          'exit_code': 0,
          'finished_ms': DateTime.now().millisecondsSinceEpoch,
          'reason': 'exited',
          'signal': null,
        });
        await until(() => world.agents.agents[agent.id]?.live == false);
      });

      test(
        'when you press Enter, '
        'then it is refused as stopped and nothing is pressed.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys(agent.id, 'enter'),
          );

          expect(kindOf(failure), AgentErrorKind.stopped);
          expect(world.terminals.pressed, isEmpty);
        },
      );
    });

    group('Given a terminal of another server\'s chat on the same core,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        final record = terminalRecord(
          't90',
          labels: {'app': 'command', 'command.chat': '987654321'},
        );
        world.terminals.records['t90'] = record;
        world.terminals.screens['t90'] = 'Another server\'s screen';
        world.core.terminals = world.terminals.records.values.toList();
        world.terminals.push('t90', 'created', record);
        await until(() => world.agents.gateway.terminals.containsKey('t90'));
      });

      test(
        'when the app reads its screen, '
        'then it is refused as not found.',
        () async {
          final failure = await failureOf(() => world.agents.screen('t90'));

          expect(kindOf(failure), AgentErrorKind.notFound);
        },
      );

      test(
        'when you press Enter in it, '
        'then it is refused as not found and nothing is pressed.',
        () async {
          final failure = await failureOf(
            () => world.agents.keys('t90', 'enter'),
          );

          expect(kindOf(failure), AgentErrorKind.notFound);
          expect(world.terminals.pressed, isEmpty);
        },
      );
    });

    group(
      'Given a live Claude agent whose screen shows its own dialog and a server serving it,',
      () {
        late ChatWorld world;
        late AgentView agent;
        const dialogScreen = '''
 Bash command
   git push origin fix/sync-retry
 Do you want to proceed?
 ❯ 1. Yes
   2. No
''';

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          CommandServices.agents = world.agents;
          addTearDown(() => CommandServices.agents = null);
          agent = await world.launch();
          world.terminals.screens[agent.id] = dialogScreen;
        });

        test(
          'when the app reads it through agents.screen, '
          'then it gets the screen\'s text.',
          () async {
            final view = await endpoints.agents.screen(
              sessionBuilder,
              agent.id,
            );

            expect(view.text, dialogScreen);
          },
        );

        test(
          'when the app presses Enter through agents.keys, '
          'then hc pressed enter in its terminal.',
          () async {
            await endpoints.agents.keys(sessionBuilder, agent.id, 'enter');

            expect(world.terminals.pressed, ['${agent.id} enter']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
