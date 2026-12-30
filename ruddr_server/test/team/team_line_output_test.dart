import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/team_calls.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A Claude Bash call of [command], with the id [id].
String _bash(String id, String command) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'id': 'message-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'call-$id',
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

/// What call [id] printed, [output], as Claude records it.
String _printed(String id, String output) => jsonEncode({
  'type': 'user',
  'uuid': 'result-$id',
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'call-$id',
        'content': '$output\n',
      },
    ],
  },
});

/// The line [id] of [chatId]'s newest page.
Future<ChatItem> _line(ChatWorld world, int chatId, String id) async =>
    (await world.streams.page(chatId)).items.singleWhere(
      (item) => item.id == id,
    );

/// A team line takes its chat from the one line its call printed (SPEC
/// §20), and only a chat of the caller's team.
void main() {
  test(
    'Given the line of a send to chat 5 that waits for a usage limit until 11:01, '
    'when its call\'s output is read, '
    'then it is a message sent to chat 5.',
    () {
      final line = sentLine(
        'reviewer',
        5,
        waits: 'its usage limit, until 11:01',
      );

      final printed = printedChatOf(line);

      expect(printed, (kind: ChatItemKind.toAgent, chatId: 5));
    },
  );

  test(
    'Given the line of a send to chat 5 that waits for the owner\'s answer, '
    'when its call\'s output is read, '
    'then it is a message sent to chat 5.',
    () {
      final line = sentLine('reviewer', 5, waits: 'the owner\'s answer');

      final printed = printedChatOf(line);

      expect(printed, (kind: ChatItemKind.toAgent, chatId: 5));
    },
  );

  withServerpod(
    'A team line\'s chat, from its call\'s output',
    (builder, _) {
      group(
        'Given a coordinator with an implementer and a Codex reviewer, and another coordinator\'s implementer,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate stranger;

          setUpAll(() async {
            world = await teamWorld(builder);
            coordinator = await coordinatorIn(world);
            implementer = await startIn(world, coordinator, 'implementer');
            reviewer = await startIn(world, coordinator, 'reviewer');
            stranger = await startIn(
              world,
              await coordinatorIn(world),
              'implementer',
            );
          });

          group(
            'when the coordinator\'s transcript records five calls and what each printed,',
            () {
              late ChatItem sent;
              late ChatItem elsewhere;
              late ChatItem mismatched;
              late ChatItem foreign;
              late ChatItem wordy;

              setUpAll(() async {
                final path = '${(await scratchFolder()).path}/calls.jsonl';
                await writeLines(path, [
                  _bash(
                    'sent',
                    "ruddr agent send implementer <<'MD'\nRun the tests\nMD",
                  ),
                  _printed(
                    'sent',
                    'sent to implementer, chat ${implementer.chatId}',
                  ),
                  _bash(
                    'elsewhere',
                    "ruddr agent start implementer <<'MD'\nFix it\nMD",
                  ),
                  _printed(
                    'elsewhere',
                    'started implementer, chat ${stranger.chatId}',
                  ),
                  _bash(
                    'mismatched',
                    "ruddr agent send implementer <<'MD'\nAgain\nMD",
                  ),
                  _printed(
                    'mismatched',
                    'started implementer, chat ${implementer.chatId}',
                  ),
                  _bash(
                    'foreign',
                    "ruddr agent send implementer <<'MD'\nAnd again\nMD",
                  ),
                  _printed(
                    'foreign',
                    'sent to implementer, chat ${stranger.chatId}',
                  ),
                  _bash(
                    'wordy',
                    "ruddr agent send implementer <<'MD'\nOnce more\nMD",
                  ),
                  _printed(
                    'wordy',
                    'a warning first\n'
                        'sent to implementer, chat ${implementer.chatId}',
                  ),
                ]);
                await world.labelSession(
                  coordinator.agent.id,
                  sessionId: 'calls',
                  path: path,
                );
                // Taken by its chat before its page is read (L531).
                await world.holdsTranscript(coordinator.chatId, path);
                sent = await _line(world, coordinator.chatId, 'sent');
                elsewhere = await _line(world, coordinator.chatId, 'elsewhere');
                mismatched = await _line(
                  world,
                  coordinator.chatId,
                  'mismatched',
                );
                foreign = await _line(world, coordinator.chatId, 'foreign');
                wordy = await _line(world, coordinator.chatId, 'wordy');
              });

              test(
                'then the send names the implementer\'s chat it printed.',
                () {
                  expect(sent.toChatId, implementer.chatId);
                },
              );

              test(
                'then the start printing another team\'s chat names no chat.',
                () {
                  expect(elsewhere.toChatId, isNull);
                },
              );

              test('then the send printing a start\'s line names no chat.', () {
                expect(mismatched.toChatId, isNull);
              });

              test(
                'then the send printing another team\'s chat names no chat.',
                () {
                  expect(foreign.toChatId, isNull);
                },
              );

              test(
                'then the send printing more than the CLI\'s line names no chat.',
                () {
                  expect(wordy.toChatId, isNull);
                },
              );
            },
          );

          group(
            'when the reviewer\'s Codex transcript records its send to coordinator and what it printed,',
            () {
              late ChatItem report;

              setUpAll(() async {
                final path = '${(await scratchFolder()).path}/reviewer.jsonl';
                await writeLines(path, [
                  jsonEncode({
                    'type': 'event_msg',
                    'timestamp': DateTime.now().toUtc().toIso8601String(),
                    'payload': {
                      'type': 'item_completed',
                      'item': {
                        'type': 'CommandExecution',
                        'id': 'report',
                        'command': [
                          '/bin/bash',
                          '-lc',
                          "ruddr agent send coordinator <<'MD'\nReviewed\nMD",
                        ],
                        'aggregated_output':
                            'sent to coordinator, chat ${coordinator.chatId}\n',
                      },
                    },
                  }),
                ]);
                await world.labelSession(
                  reviewer.agent.id,
                  sessionId: 'reviewer',
                  path: path,
                );
                // Taken by its chat before its page is read (L531).
                await world.holdsTranscript(reviewer.chatId, path);
                report = await _line(world, reviewer.chatId, 'report');
              });

              test('then the line names the coordinator\'s chat.', () {
                expect(
                  (report.kind, report.toChatId),
                  (ChatItemKind.toAgent, coordinator.chatId),
                );
              });
            },
          );
        },
      );

      group(
        'Given seventeen sends waiting for output and two watchers of their chat,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String path;
          late List<ChatEvent> first;
          late List<ChatEvent> second;

          setUpAll(() async {
            world = await teamWorld(builder);
            coordinator = await coordinatorIn(world);
            implementer = await startIn(world, coordinator, 'implementer');
            path = '${(await scratchFolder()).path}/batch.jsonl';
            await writeLines(path, [
              for (var i = 0; i < 17; i++)
                _bash(
                  'batch-$i',
                  "ruddr agent send implementer <<'MD'\nCheck step $i\nMD",
                ),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'batch',
              path: path,
            );
            // Taken by its chat before it's watched (L531, as L508).
            await world.holdsTranscript(coordinator.chatId, path);
            first = [];
            second = [];
            for (final events in [first, second]) {
              final watch = world.streams
                  .watch(coordinator.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
              );
            }
            await world.streams.page(coordinator.chatId);
          });

          group('when all seventeen results arrive in one file write,', () {
            late List<Map<String, int?>> corrected;

            setUpAll(() async {
              await appendLines(path, [
                for (var i = 0; i < 17; i++)
                  _printed(
                    'batch-$i',
                    'sent to implementer, chat ${implementer.chatId}',
                  ),
              ]);
              await until(
                () => [first, second].every(
                  (events) => events.any(
                    (event) =>
                        event.items?.any(
                          (item) => item.id == 'result-batch-16',
                        ) ??
                        false,
                  ),
                ),
              );
              corrected = [
                for (final events in [first, second])
                  {
                    for (final event in events)
                      for (final item in event.items ?? <ChatItem>[])
                        if (item.kind == ChatItemKind.toAgent)
                          item.id: item.toChatId,
                  },
              ];
            });

            test('then both streams name the chat for every send.', () {
              final expected = {
                for (var i = 0; i < 17; i++) 'batch-$i': implementer.chatId,
              };

              expect(corrected, [expected, expected]);
            });
          });
        },
      );

      group('Given a coordinator\'s chat watched,', () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await teamWorld(builder);
          coordinator = await coordinatorIn(world);
          implementer = await startIn(world, coordinator, 'implementer');
          path = '${(await scratchFolder()).path}/followed.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            coordinator.agent.id,
            sessionId: 'followed',
            path: path,
          );
          events = [];
          final watch = world.streams
              .watch(coordinator.chatId)
              .listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
        });

        group('when its transcript records a send and later its output,', () {
          late List<int?> sends;

          setUpAll(() async {
            await appendLines(path, [
              _bash(
                'followed',
                "ruddr agent send implementer <<'MD'\nRun the tests\nMD",
              ),
            ]);
            await until(() => _sendsIn(events).isNotEmpty);
            await appendLines(path, [
              _printed(
                'followed',
                'sent to implementer, chat ${implementer.chatId}',
              ),
            ]);
            await until(() => _sendsIn(events).length == 2);
            sends = _sendsIn(events);
          });

          test(
            'then the stream sends the line with no chat and later with the implementer\'s.',
            () {
              expect(sends, [null, implementer.chatId]);
            },
          );
        });
      });

      group(
        'Given a coordinator\'s send read in its page before its output came, its chat watched twice,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String path;
          late List<ChatEvent> first;
          late List<ChatEvent> second;

          setUpAll(() async {
            world = await teamWorld(builder);
            coordinator = await coordinatorIn(world);
            implementer = await startIn(world, coordinator, 'implementer');
            path = '${(await scratchFolder()).path}/waiting.jsonl';
            await writeLines(path, [
              _bash(
                'waiting',
                "ruddr agent send implementer <<'MD'\nRun the tests\nMD",
              ),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'waiting',
              path: path,
            );
            // Taken by its chat before it's watched (L531, as L508): a
            // stream opened first would bring the send once its tail took
            // the transcript.
            await world.holdsTranscript(coordinator.chatId, path);
            first = [];
            second = [];
            for (final events in [first, second]) {
              final watch = world.streams
                  .watch(coordinator.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
                what: 'the stream\'s resync',
              );
            }
            await _line(world, coordinator.chatId, 'waiting');
          });

          group('when its output comes,', () {
            setUpAll(() async {
              await appendLines(path, [
                _printed(
                  'waiting',
                  'sent to implementer, chat ${implementer.chatId}',
                ),
              ]);
              await until(
                () => _sendsIn(first).isNotEmpty && _sendsIn(second).isNotEmpty,
              );
            });

            test(
              'then both streams send the line again, naming the implementer\'s chat.',
              () {
                expect(
                  [_sendsIn(first).single, _sendsIn(second).single],
                  [implementer.chatId, implementer.chatId],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The chats the sends' lines [events] brought name.
List<int?> _sendsIn(List<ChatEvent> events) => [
  for (final event in events)
    for (final item in event.items ?? const <ChatItem>[])
      if (item.kind == ChatItemKind.toAgent) item.toChatId,
];
