import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'Compaction context from an older page',
    (builder, _) {
      group(
        'Given a Codex chat whose transcript holds a 25000-token reading followed by more than a page window of other lines, 60 messages and a compaction,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await CompactionWorld.start(builder);
            agent = await world.launch(kind: AgentKind.codex);
            final path = '${(await scratchFolder()).path}/codex.jsonl';
            final at = DateTime.utc(2026, 11, 8, 10);
            await writeLines(path, [
              jsonEncode({
                'type': 'event_msg',
                'timestamp': at.toIso8601String(),
                'payload': {
                  'type': 'token_count',
                  'info': {
                    'last_token_usage': {'input_tokens': 25000},
                    'model_context_window': 258400,
                  },
                },
              }),
              for (var i = 0; i < 140; i++)
                jsonEncode({'type': 'ignored', 'padding': 'x' * 8192}),
              for (var i = 0; i < 60; i++)
                jsonEncode({
                  'type': 'event_msg',
                  'timestamp': at
                      .add(Duration(seconds: i + 1))
                      .toIso8601String(),
                  'payload': {
                    'type': 'item_completed',
                    'item': {
                      'type': 'UserMessage',
                      'id': 'message-$i',
                      'content': [
                        {'text': 'Message $i.'},
                      ],
                    },
                  },
                }),
              jsonEncode({
                'type': 'event_msg',
                'timestamp': at
                    .add(const Duration(minutes: 2))
                    .toIso8601String(),
                'payload': {
                  'type': 'item_completed',
                  'item': {'id': 'compacted', 'type': 'ContextCompaction'},
                },
              }),
            ]);
            await world.labelSession(agent.id, path);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Message 59.',
            );
          });

          group('when its newest page is read,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.streams.page(agent.chatId);
            });

            test(
              'then the page stops before the reading, and its compaction line still tells the 25000 tokens before it.',
              () {
                expect(
                  (
                    page.before != null,
                    page.items
                        .singleWhere((item) => item.id == 'compacted')
                        .contextBefore,
                  ),
                  (true, 25000),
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
