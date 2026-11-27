import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

void main() {
  group(
    'Given your message compares two task-notification examples with words between them,',
    () {
      const text =
          '<task-notification><summary>Example one</summary></task-notification>\n'
          'Explain the difference between this example and the next:\n'
          '<task-notification><summary>Example two</summary></task-notification>';
      final at = DateTime.utc(2026, 11, 8, 8);
      const adapter = ClaudeAdapter();
      late String path;
      late ChatTail live;
      final events = <TailEvent>[];

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/typed-examples.jsonl';
        await writeLines(path, []);
        live = ChatTail(
          adapter: adapter,
          key: 'typed-examples',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        final subscription = live.events.listen(events.add);
        addTearDown(() async {
          await subscription.cancel();
          await live.close();
        });
        await live.ready;
      });

      group('when your message is queued and the tail is rebuilt,', () {
        late List<ChatItem> shownLive;
        late List<ChatItem> afterRestart;
        late ChatItem delivered;

        setUpAll(() async {
          final wrote = events.whereType<TailWrote>().length;
          await appendLines(path, [
            jsonEncode({
              'type': 'queue-operation',
              'operation': 'enqueue',
              'timestamp': at.toIso8601String(),
              'content': text,
            }),
          ]);
          await until(() => events.whereType<TailWrote>().length > wrote);
          shownLive = live.queued;
          final rebuilt = ChatTail(
            adapter: adapter,
            key: 'typed-examples',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          addTearDown(rebuilt.close);
          await rebuilt.ready;
          afterRestart = rebuilt.queued;
          delivered =
              (adapter.parse(
                        jsonEncode({
                          'type': 'user',
                          'uuid': 'synthetic-human-examples',
                          'timestamp': at.toIso8601String(),
                          'origin': {'kind': 'human'},
                          'message': {'role': 'user', 'content': text},
                        }),
                      )
                      as ItemEntry)
                  .item;
        });

        test('then the delivered message remains yours in full.', () {
          expect(
            (delivered.kind, delivered.text),
            (ChatItemKind.userText, text),
          );
        });

        test('then your live queued message is visible in full.', () {
          expect(
            [for (final item in shownLive) (item.id, item.queued, item.text)],
            [('live:q:${at.millisecondsSinceEpoch}', true, text)],
          );
        });

        test('then rebuilding the queue preserves your message.', () {
          expect(
            [
              for (final item in afterRestart)
                (item.id, item.queued, item.text),
            ],
            [('live:q:${at.millisecondsSinceEpoch}', true, text)],
          );
        });
      });
    },
  );
}
