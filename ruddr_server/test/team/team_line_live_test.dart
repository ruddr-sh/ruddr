import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A start's line, named before its result told the member it made, is
/// sent again once that result comes (SPEC §19).
void main() {
  withServerpod(
    'A start told more by its result',
    (builder, _) {
      group(
        'Given a coordinator\'s start of a second implementer, recorded before its result,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate second;
          late String path;

          setUpAll(() async {
            world = await teamWorld(builder);
            coordinator = await coordinatorIn(world);
            await startIn(world, coordinator, 'implementer');
            final started = DateTime.now();
            second = await startIn(world, coordinator, 'implementer');
            path = '${(await scratchFolder()).path}/live.jsonl';
            await writeLines(path, [
              jsonEncode({
                'type': 'assistant',
                'uuid': 'start-live',
                'timestamp': started.toUtc().toIso8601String(),
                'message': {
                  'id': 'message-live',
                  'content': [
                    {
                      'type': 'tool_use',
                      'id': 'call-live',
                      'name': 'Bash',
                      'input': {
                        'command':
                            "ruddr agent start implementer <<'MD'\nFix it\nMD",
                      },
                    },
                  ],
                },
              }),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'coordinator-live',
              path: path,
            );
            // Taken by its chat before it's watched (L531, as L508): a
            // stream opened first would bring the start once its tail took
            // the transcript, and again with its result.
            await world.holdsTranscript(coordinator.chatId, path);
          });

          group(
            'when the chat is watched and its page is read before the result comes,',
            () {
              late ChatItem before;
              late ChatItem again;

              setUpAll(() async {
                final events = <ChatEvent>[];
                final watch = world.streams
                    .watch(coordinator.chatId)
                    .listen(events.add);
                addTearDown(watch.cancel);
                await until(
                  () =>
                      events.any((event) => event.kind == ChatEventKind.resync),
                  what: 'the stream\'s resync',
                );
                before = (await world.streams.page(coordinator.chatId)).items
                    .singleWhere(
                      (item) => item.kind == ChatItemKind.startedAgent,
                    );
                await appendLines(path, [
                  jsonEncode({
                    'type': 'user',
                    'uuid': 'result-live',
                    'timestamp': DateTime.now().toUtc().toIso8601String(),
                    'message': {
                      'content': [
                        {
                          'type': 'tool_result',
                          'tool_use_id': 'call-live',
                          'content':
                              'started implementer-2, chat ${second.chatId}\n',
                        },
                      ],
                    },
                  }),
                ]);
                await until(() => _startsIn(events).isNotEmpty);
                again = _startsIn(events).single;
              });

              test(
                'then the page\'s line names no chat, its result not read yet.',
                () {
                  expect(before.toChatId, isNull);
                },
              );

              test(
                'then the stream sends that start again, linking to the second implementer it created.',
                () {
                  expect(
                    (again.id, again.toChatId),
                    (before.id, second.chatId),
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

/// The starts' lines [events] brought.
List<ChatItem> _startsIn(List<ChatEvent> events) => [
  for (final event in events)
    for (final item in event.items ?? const <ChatItem>[])
      if (item.kind == ChatItemKind.startedAgent) item,
];
