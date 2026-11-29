import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

void main() {
  withServerpod(
    'A chat\'s stream after its own agent finished',
    (builder, _) {
      group(
        'Given a watched chat whose own agent finished, its terminal still in hc,',
        () {
          late ChatWorld world;
          late AgentView own;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            own = await world.launch();
            final path = '${(await scratchFolder()).path}/own.jsonl';
            await writeLines(path, []);
            await world.labelSession(own.id, sessionId: 'own', path: path);
            events = <ChatEvent>[];
            final watching = world.streams.watch(own.chatId).listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
            await world.agents.gateway.kill(own.id);
            await terminalEnded(world.agents, own.chatId, own.id);
          });

          group(
            'when another live terminal for the chat labels a new transcript and keeps writing to it,',
            () {
              late List<String> shown;

              setUpAll(() async {
                final later = await world.agents.gateway.run(
                  argv: ['claude'],
                  labels: {
                    'app': 'ruddr',
                    'ruddr.agent': 'claude',
                    'ruddr.chat': '${own.chatId}',
                  },
                );
                final path = '${(await scratchFolder()).path}/later.jsonl';
                await writeLines(path, []);
                await world.labelSession(
                  later.address,
                  sessionId: 'later',
                  path: path,
                );
                // A switch reads a transcript from its last whole line once
                // it gets there: the agent writes on, a line every 100 ms,
                // until one shows or a test's wait passes (hangAfter).
                bool showsLater() => events.any(
                  (event) =>
                      event.items?.any(
                        (item) => item.id.startsWith('later-'),
                      ) ??
                      false,
                );
                final deadline = DateTime.now().add(hangAfter);
                for (
                  var line = 0;
                  !showsLater() && DateTime.now().isBefore(deadline);
                  line++
                ) {
                  await appendLines(path, [
                    jsonEncode({
                      'type': 'user',
                      'uuid': 'later-$line',
                      'timestamp': '2026-11-08T15:00:00Z',
                      'message': {'content': 'In the later transcript'},
                    }),
                  ]);
                  await Future<void>.delayed(const Duration(milliseconds: 100));
                }
                shown = [
                  for (final event in events)
                    for (final item in event.items ?? <ChatItem>[]) ?item.text,
                ];
              });

              test('then the chat\'s stream follows that transcript.', () {
                expect(shown, contains('In the later transcript'));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
