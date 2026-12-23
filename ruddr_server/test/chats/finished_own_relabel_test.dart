import 'dart:async';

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
          late Completer<void> ended;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            own = await world.launch();
            final path = '${(await scratchFolder()).path}/own.jsonl';
            await writeLines(path, []);
            await world.labelSession(own.id, sessionId: 'own', path: path);
            events = <ChatEvent>[];
            ended = Completer<void>();
            final watching = world.streams
                .watch(own.chatId)
                .listen(events.add, onDone: ended.complete);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
            final killed = terminalEnds(world.agents, own.chatId, own.id);
            await world.agents.gateway.kill(own.id);
            await killed();
          });

          group(
            'when another live terminal for the chat labels a new transcript,',
            () {
              late bool endedInTime;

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
                endedInTime = await ended.future
                    .then((_) => true)
                    .timeout(hangAfter, onTimeout: () => false);
              });

              test(
                'then the chat\'s stream ends, for the app to watch it again: it followed the chat\'s one tail, which ended with its own agent (S520).',
                () {
                  expect(endedInTime, isTrue);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
