import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'Compaction context across page windows',
    (builder, _) {
      group('Given a watched Codex chat with an empty transcript,', () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex);
          path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(path, []);
          await world.labelSession(agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(
            () => events.any((event) => event.kind == ChatEventKind.resync),
          );
        });

        group(
          'when a context reading and a compaction arrive with more than a page window between them,',
          () {
            late int? streamed;
            late int? paged;

            setUpAll(() async {
              final at = DateTime.utc(2026, 11, 8, 10);
              await appendLines(path, [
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
                jsonEncode({
                  'type': 'event_msg',
                  'timestamp': at
                      .add(const Duration(minutes: 1))
                      .toIso8601String(),
                  'payload': {
                    'type': 'item_completed',
                    'item': {'id': 'compacted', 'type': 'ContextCompaction'},
                  },
                }),
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.items?.any((item) => item.id == 'compacted') ??
                      false,
                ),
              );
              streamed = [
                for (final event in events) ...?event.items,
              ].singleWhere((item) => item.id == 'compacted').contextBefore;
              paged = (await world.streams.page(agent.chatId)).items
                  .singleWhere((item) => item.id == 'compacted')
                  .contextBefore;
            });

            test(
              'then the page and stream both retain the preceding context reading.',
              () {
                expect((paged, streamed), (25000, 25000));
              },
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
