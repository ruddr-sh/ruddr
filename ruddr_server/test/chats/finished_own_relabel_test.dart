import 'dart:async';
import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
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
            await until(
              () => world.agents.gateway.terminals[own.id]?.live == false,
            );
          });

          group(
            'when another live terminal for the chat labels a new transcript and writes to it,',
            () {
              late List<String> shown;

              setUpAll(() async {
                final later = await world.agents.gateway.run(
                  argv: ['claude'],
                  labels: {
                    'app': 'command',
                    'command.agent': 'claude',
                    'command.chat': '${own.chatId}',
                  },
                );
                final path = '${(await scratchFolder()).path}/later.jsonl';
                await writeLines(path, []);
                await world.labelSession(
                  later.address,
                  sessionId: 'later',
                  path: path,
                );
                await appendLines(path, [
                  jsonEncode({
                    'type': 'user',
                    'uuid': 'later',
                    'timestamp': '2026-11-08T15:00:00Z',
                    'message': {'content': 'In the later transcript'},
                  }),
                ]);
                try {
                  await until(
                    () => events.any(
                      (event) =>
                          event.items?.any((item) => item.id == 'later') ??
                          false,
                    ),
                  );
                } on TimeoutException {
                  // What the stream showed is the outcome under test.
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
