import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

void main() {
  group(
    'Given a transcript with one short line and a tail limited to 64 bytes per line,',
    () {
      late String path;
      late FileTail tail;
      late List<TailLine> tailed;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/boundary.jsonl';
        await writeLines(path, [prompt('first', 'Before')]);
        final offset = await File(path).length();
        tail = FileTail(path, from: offset, maxLine: 64);
        tailed = [];
        final subscription = tail.lines.listen(tailed.addAll);
        addTearDown(() async {
          await subscription.cancel();
          await tail.close();
        });
        await until(() => tail.offset == offset);
      });

      test(
        'when a 63-byte line is appended and paged through a 64-byte window, '
        'then paging and tailing keep the same item id.',
        () async {
          final empty = prompt('edge', '');
          final line = prompt('edge', 'x' * (63 - utf8.encode(empty).length));
          await appendLines(path, [line]);
          await until(() => tailed.isNotEmpty);
          final page = await const TranscriptPager(
            adapter: ClaudeAdapter(),
            window: 64,
            maxWindow: 64,
          ).page([TranscriptFile(key: 'boundary', path: path)]);
          final live =
              const ClaudeAdapter().parse(tailed.single.text!) as ItemEntry;

          expect(utf8.encode(line).length, 63);
          expect(page.items.last.id, live.item.id);
          expect(page.items.last.kind, ChatItemKind.userText);
        },
      );
    },
  );

  group(
    'Given a pending Claude message followed by more than 1 MiB of transcript output,',
    () {
      late String path;
      final at = DateTime.utc(2026, 11, 7, 8);

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/pending.jsonl';
        await writeLines(path, [
          jsonEncode({
            'type': 'queue-operation',
            'operation': 'enqueue',
            'timestamp': at.toIso8601String(),
            'content': 'Still waiting',
          }),
          jsonEncode({'type': 'ignored', 'padding': 'x' * (1024 * 1024 + 64)}),
        ]);
      });

      test(
        'when the live tail reconnects before the message is consumed, '
        'then the unsent message is still shown as queued.',
        () async {
          final tail = ChatTail(
            adapter: const ClaudeAdapter(),
            key: 'pending',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          final subscription = tail.events.listen((_) {});
          addTearDown(() async {
            await subscription.cancel();
            await tail.close();
          });
          await tail.ready;
          final queued = tail.queued;

          expect(queued.map((item) => item.text), ['Still waiting']);
          expect(queued.single.id, 'live:q:${at.millisecondsSinceEpoch}');
        },
      );
    },
  );

  test(
    'Given a Claude assistant line whose message id has an unexpected type, '
    'when the adapter reads it, '
    'then it degrades without throwing.',
    () {
      final line = jsonEncode({
        'type': 'assistant',
        'uuid': 'u1',
        'message': {
          'id': 42,
          'content': [
            {'type': 'text', 'text': 'Hello'},
          ],
        },
      });
      Object? failure;

      try {
        const ClaudeAdapter().parse(line);
      } catch (error) {
        failure = error;
      }

      expect(failure, isNull);
    },
  );

  test(
    'Given a Codex call line whose tool name has an unexpected type, '
    'when the adapter reads it, '
    'then it degrades without throwing.',
    () {
      final line = jsonEncode({
        'type': 'response_item',
        'payload': {'type': 'custom_tool_call', 'call_id': 'call1', 'name': 42},
      });
      Object? failure;

      try {
        const CodexAdapter().parse(line);
      } catch (error) {
        failure = error;
      }

      expect(failure, isNull);
    },
  );
}

String prompt(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'message': {'content': text},
});
