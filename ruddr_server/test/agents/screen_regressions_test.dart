import 'dart:async';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Screen regressions', (sessionBuilder, endpoints) {
    group(
      'Given a watched chat and a clock that revisits an earlier millisecond,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late DateTime now;
        late List<ChatEvent> events;

        setUpAll(() async {
          now = DateTime.utc(2026, 11, 7, 12);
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

        group('when three keys are pressed across that clock correction,', () {
          late List<ChatItem> lines;

          setUpAll(() async {
            await world.agents.keys(agent.id, 'a');
            now = now.add(const Duration(milliseconds: 1));
            await world.agents.keys(agent.id, 'b');
            now = now.subtract(const Duration(milliseconds: 1));
            await world.agents.keys(agent.id, 'c');
            await until(() => notices(events).length == 3);
            lines = notices(events);
          });

          test('then every press survives deduplication by id.', () {
            expect({for (final line in lines) line.id}, hasLength(3));
          });
        });
      },
    );

    group('Given watchers of an agent\'s former chat and its new chat,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> former;
      late List<ChatEvent> current;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        final other = await world.launch();
        await world.agents.stop(other.id);
        await until(() => !world.agents.agents.containsKey(other.id));
        former = [];
        final oldSubscription = world.streams
            .watch(agent.chatId)
            .listen(former.add);
        addTearDown(oldSubscription.cancel);
        await until(
          () => former.any((event) => event.kind == ChatEventKind.resync),
        );
        world.terminals.label(agent.id, {'command.chat': '${other.chatId}'});
        await until(
          () => world.agents.agents[agent.id]?.chatId == other.chatId,
        );
        current = [];
        final newSubscription = world.streams
            .watch(other.chatId)
            .listen(current.add);
        addTearDown(newSubscription.cancel);
        await until(
          () => current.any((event) => event.kind == ChatEventKind.resync),
        );
      });

      group('when Enter is pressed in that agent,', () {
        late List<ChatItem> formerLines;
        late List<ChatItem> currentLines;

        setUpAll(() async {
          await world.agents.keys(agent.id, 'enter');
          await until(() => notices(current).isNotEmpty);
          formerLines = notices(former);
          currentLines = notices(current);
        });

        test('then its current chat gets the information line.', () {
          expect(currentLines.map((line) => line.text), ['You pressed Enter']);
        });

        test('then its former chat gets no information line.', () {
          expect(formerLines, isEmpty);
        });
      });
    });

    group('Given a listener to key presses from a running agent service,', () {
      late ChatWorld world;
      late Completer<void> ended;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        ended = Completer<void>();
        final subscription = world.agents.keyPresses.listen(
          (_) {},
          onDone: ended.complete,
        );
        addTearDown(subscription.cancel);
      });

      test(
        'when the service closes, '
        'then its key press stream ends.',
        () async {
          await world.agents.close();

          expect(ended.isCompleted, isTrue);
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
