import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod(
    'A tail that closes during startup',
    (builder, _) {
      group(
        'Given a live chat watch has opened its tail and still waits for its history date,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late ChatStreams streams;
          late String path;
          late Completer<void> releaseHistory;
          late Completer<void> oldTailsEnded;
          late List<ChatEvent> original;
          late List<Object> errors;
          var ended = false;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            agent = await world.launch();
            final folder = (await scratchFolder()).path;
            path = '$folder/history.jsonl';
            await writeLines(path, []);
            await world.labelSession(
              agent.id,
              sessionId: 'opening',
              path: path,
            );
            await world.transcripts.transcriptsOf(agent.chatId);
            final readingHistory = Completer<void>();
            releaseHistory = Completer<void>();
            var hold = true;
            final transcripts = TranscriptService(
              gateway: world.agents.gateway,
              chatOf: world.agents.chat,
              addressOf: world.agents.addressOf,
              withSession: <T>(action) async {
                final result = await action(builder.build());
                if (hold && result is List<ChatTranscript>) {
                  hold = false;
                  readingHistory.complete();
                  await releaseHistory.future;
                }
                return result;
              },
            )..start();
            addTearDown(transcripts.close);
            // Each live chat's one tail, which its streams follow (S520), as
            // `run` has it.
            final list = ChatList(
              agents: world.agents,
              transcripts: transcripts,
            )..start();
            addTearDown(list.close);
            final history = HistoryExpiry(
              transcripts: transcripts,
              chatOf: world.agents.chat,
              home: folder,
            );
            await history.start();
            addTearDown(history.close);
            streams = ChatStreams(
              agents: world.agents,
              transcripts: transcripts,
              history: history,
            );
            // This follow witnesses that the terminal's reassignment closed
            // the existing tails, without assuming a filesystem timing delay.
            final witness = (await transcripts.follow(agent.chatId))!;
            oldTailsEnded = Completer<void>();
            final witnessWatch = witness.events.listen(
              (_) {},
              onDone: oldTailsEnded.complete,
            );
            addTearDown(witnessWatch.cancel);
            original = [];
            errors = [];
            final watch = streams
                .watch(agent.chatId)
                .listen(
                  original.add,
                  onError: errors.add,
                  onDone: () => ended = true,
                );
            addTearDown(watch.cancel);
            await untilDone(
              readingHistory.future,
              'the read of its history\'s date',
            );
          });

          group(
            'when its terminal leaves the chat and comes back before startup ends,',
            () {
              late List<String> originalIds;
              late List<String> controlIds;
              late bool followedOrEnded;

              setUpAll(() async {
                world.terminals.label(agent.id, {'ruddr.chat': '-456'});
                await until(() => world.agents.agentOf(agent.chatId) == null);
                await untilDone(oldTailsEnded.future, 'its old tails to end');
                world.terminals.label(agent.id, {
                  'ruddr.chat': '${agent.chatId}',
                });
                await until(() => world.agents.agentOf(agent.chatId) != null);
                releaseHistory.complete();
                await until(() => original.isNotEmpty);
                final control = <ChatEvent>[];
                final controlWatch = streams
                    .watch(agent.chatId)
                    .listen(control.add);
                addTearDown(controlWatch.cancel);
                await until(() => control.isNotEmpty);
                await appendLines(path, [
                  jsonEncode({
                    'type': 'assistant',
                    'uuid': 'after-return',
                    'timestamp': '2026-11-07T20:00:00.000Z',
                    'message': {
                      'id': 'returned',
                      'content': [
                        {'type': 'text', 'text': 'Back in this chat.'},
                      ],
                    },
                  }),
                ]);
                await until(
                  () => control.any(
                    (event) =>
                        event.items?.any((item) => item.id == 'after-return') ??
                        false,
                  ),
                );
                controlIds = [
                  for (final event in control)
                    for (final item in event.items ?? <ChatItem>[]) item.id,
                ];
                originalIds = [
                  for (final event in original)
                    for (final item in event.items ?? <ChatItem>[]) item.id,
                ];
                followedOrEnded = ended || originalIds.contains('after-return');
              });

              test(
                'then the original watch follows the transcript or ends cleanly.',
                () {
                  expect(errors, isEmpty);
                  expect(controlIds, contains('after-return'));
                  expect(
                    followedOrEnded,
                    isTrue,
                    reason: 'Original items: $originalIds',
                  );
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
