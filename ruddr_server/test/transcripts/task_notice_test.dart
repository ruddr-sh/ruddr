import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../../tool/sanitize_transcript.dart' as sanitizer;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// Claude Code's notice of a background task's end is never your message
/// (SPEC §9.4): a notice, its text the notification's summary, and never
/// queued, though it holds its place in Claude's queue. The lines are shaped
/// on the S19 probe's (haiku, Claude Code 2.1.319), with made-up ids.
void main() {
  const claude = ClaudeAdapter();
  const summary =
      'Background command "Sleep 4 seconds then echo finished" completed '
      '(exit code 0)';
  const notification =
      '<task-notification>\n'
      '<task-id>b4vxvosu8</task-id>\n'
      '<tool-use-id>toolu_01AAAAAAAAAAAAAAAAAAAAAA</tool-use-id>\n'
      '<output-file>/tmp/claude-1000/-scratch-probe/'
      '0b0e5d9c-1919-4a1a-8a1a-000000000001/tasks/b4vxvosu8.output'
      '</output-file>\n'
      '<status>completed</status>\n'
      '<summary>$summary</summary>\n'
      '</task-notification>';
  const deliveryId = '42cd2c82-0000-4000-8000-000000000001';
  const noticeUuid = 'e8d14472-0000-4000-8000-000000000001';

  /// Claude's user line for a notice whose message is [text], as when it
  /// takes one at rest.
  String noticeLine(String text, DateTime at) => jsonEncode({
    'type': 'user',
    'uuid': noticeUuid,
    'timestamp': at.toIso8601String(),
    'message': {'role': 'user', 'content': text},
    'origin': {'kind': 'task-notification', 'producer': 'session-task'},
    'promptSource': 'system',
    'turnOrigin': 'task_notification',
  });

  /// Claude's line where the agent read a notice mid-turn.
  String queuedNotice(DateTime at) => jsonEncode({
    'type': 'attachment',
    'uuid': '4f28132b-0000-4000-8000-000000000001',
    'timestamp': at.toIso8601String(),
    'attachment': {
      'type': 'queued_command',
      'prompt': notification,
      'source_uuid': '69e72d55-0000-4000-8000-000000000001',
      'delivery_id': deliveryId,
      'commandMode': 'task-notification',
      'origin': {'kind': 'task-notification', 'producer': 'session-task'},
    },
  });

  /// Claude's user line for a message you typed, [text].
  String yourLine(String text) => jsonEncode({
    'type': 'user',
    'uuid': '55786ed2-0000-4000-8000-000000000001',
    'timestamp': '2026-11-08T01:50:33.991Z',
    'message': {'role': 'user', 'content': text},
    'origin': {'kind': 'human'},
    'promptSource': 'typed',
    'turnOrigin': 'human',
  });

  /// Claude's line queueing [text] at [at].
  String enqueue(String text, DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'enqueue',
    'timestamp': at.toIso8601String(),
    'content': text,
  });

  /// Claude's line taking the queue's oldest message into the running turn.
  String absorbed(String text, DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'remove',
    'timestamp': at.toIso8601String(),
    'content': text,
    'reason': 'absorbed_mid_turn',
  });

  /// Claude's line taking the queue's oldest message at the turn's end.
  String dequeue(DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'dequeue',
    'timestamp': at.toIso8601String(),
  });

  /// [tail]'s events as they come; the tail closes after the test.
  List<TailEvent> collect(ChatTail tail) {
    final events = <TailEvent>[];
    final subscription = tail.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await tail.close();
    });
    return events;
  }

  List<ChatItem> tailItems(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.items,
  ];

  test(
    'Given a background command that completed while the agent rested, '
    'when Claude\'s user line for its notice is read, '
    'then it is a notice whose text is the notification\'s summary.',
    () {
      final entry = claude.parse(
        noticeLine(notification, DateTime.utc(2026, 11, 8, 1, 50, 4)),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.id, item.kind, item.text),
        (noticeUuid, ChatItemKind.notice, summary),
      );
    },
  );

  test(
    'Given a background command that completed while the agent worked, '
    'when the queued command where the agent read its notice is read, '
    'then it is a notice at its delivery id, whose text is the summary.',
    () {
      final entry = claude.parse(
        queuedNotice(DateTime.utc(2026, 11, 8, 1, 50, 14)),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.id, item.kind, item.text),
        (deliveryId, ChatItemKind.notice, summary),
      );
    },
  );

  test(
    'Given a notice queued while the agent works, '
    'when its enqueue is read, '
    'then it holds a place in the queue that isn\'t yours.',
    () {
      final entry = claude.parse(
        enqueue(notification, DateTime.utc(2026, 11, 8, 1, 50, 14)),
      );

      expect((entry as Enqueued).yours, isFalse);
    },
  );

  test(
    'Given a notice whose task failed and that has no summary, '
    'when Claude\'s user line for it is read, '
    'then the notice says the task failed.',
    () {
      final entry = claude.parse(
        noticeLine(
          '<task-notification>\n<status>failed</status>\n</task-notification>',
          DateTime.utc(2026, 11, 8, 1, 50, 4),
        ),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.notice, 'A background task failed'),
      );
    },
  );

  test(
    'Given a task notice with an empty summary and status, '
    'when Claude\'s user line for it is read, '
    'then it says that a background task ended.',
    () {
      final entry = claude.parse(
        noticeLine(
          '<task-notification><summary> \n </summary>'
          '<status> </status></task-notification>',
          DateTime.utc(2026, 11, 8, 1, 50, 4),
        ),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.id, item.kind, item.text),
        (noticeUuid, ChatItemKind.notice, 'A background task ended'),
      );
    },
  );

  test(
    'Given a queued task notice with no summary or status, '
    'when its delivery is read, '
    'then the fallback notice keeps the delivery id.',
    () {
      final line =
          jsonDecode(
                queuedNotice(DateTime.utc(2026, 11, 8, 1, 50, 14)),
              )
              as Map<String, Object?>;
      (line['attachment'] as Map)['prompt'] =
          '<task-notification></task-notification>';

      final item = (claude.parse(jsonEncode(line)) as ItemEntry).item;

      expect(
        (item.id, item.kind, item.text),
        (deliveryId, ChatItemKind.notice, 'A background task ended'),
      );
    },
  );

  test(
    'Given a message you typed that holds the notice\'s tag, '
    'when Claude\'s user line for it is read, '
    'then it stays your message, as written.',
    () {
      const text =
          'Reply with one word: tag. <task-notification><summary>Not a '
          'notice</summary></task-notification>';

      final item = (claude.parse(yourLine(text)) as ItemEntry).item;

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  group(
    'Given a made-up task notice with unused origin and classifier fields,',
    () {
      final at = DateTime.utc(2026, 11, 8, 1, 50, 4);
      late String line;

      setUpAll(() {
        final record =
            jsonDecode(noticeLine(notification, at)) as Map<String, Object?>;
        (record['origin'] as Map)['context'] =
            'synthetic unused origin context';
        record['serverClassifierContext'] =
            'synthetic unused classifier context';
        record['permissionDecision'] = {'reason': 'synthetic unused decision'};
        line = jsonEncode(record);
      });

      group('when it is sanitized for a fixture,', () {
        late Map<String, Object?> kept;
        late ChatItem item;

        setUpAll(() {
          final sanitized = sanitizer.sanitizeLine(AgentKind.claude, line);
          kept = jsonDecode(sanitized) as Map<String, Object?>;
          item = (claude.parse(sanitized) as ItemEntry).item;
        });

        test('then only fields the adapter reads remain.', () {
          expect(kept, {
            'type': 'user',
            'uuid': noticeUuid,
            'timestamp': at.toIso8601String(),
            'message': {'content': notification},
            'origin': {'kind': 'task-notification'},
          });
        });

        test('then the sanitized line still draws the same notice.', () {
          expect(
            (item.id, item.kind, item.text),
            (noticeUuid, ChatItemKind.notice, summary),
          );
        });
      });
    },
  );

  test(
    'Given a message of yours that holds the notice\'s tag after your words, '
    'when its enqueue is read, '
    'then it is yours, so it shows queued.',
    () {
      final entry = claude.parse(
        enqueue(
          'Forwarding: <task-notification><summary>Not a notice</summary>'
          '</task-notification>',
          DateTime.utc(2026, 11, 8, 1, 50, 14),
        ),
      );

      expect((entry as Enqueued).yours, isTrue);
    },
  );

  group(
    'Given a tail following a Claude transcript where a notice queued before your message,',
    () {
      final noticeAt = DateTime.utc(2026, 11, 8, 1, 50, 14);
      final yoursAt = DateTime.utc(2026, 11, 8, 1, 50, 15);
      final yoursId = 'live:q:${yoursAt.millisecondsSinceEpoch}';
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/notice-order.jsonl';
        await File(path).writeAsString('');
        tail = ChatTail(
          adapter: claude,
          key: 'notice-order',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        events = collect(tail);
        await tail.ready;
        await appendLines(path, [
          enqueue(notification, noticeAt),
          enqueue('Also end with your name.', yoursAt),
        ]);
        await until(() => tail.queued.isNotEmpty);
      });

      test(
        'when nothing has left the queue, '
        'then only your message showed as queued.',
        () {
          expect(
            [
              for (final item in tailItems(events))
                (item.id, item.queued, item.text),
            ],
            [(yoursId, true, 'Also end with your name.')],
          );
        },
      );

      group('when the agent reads the notice mid-turn,', () {
        late List<ChatItem> drawn;
        late List<String> removed;
        late List<String> stillQueued;

        setUp(() async {
          final wrote = events.whereType<TailWrote>().length;
          await appendLines(path, [
            absorbed(notification, noticeAt.add(const Duration(seconds: 8))),
            queuedNotice(noticeAt),
          ]);
          await until(() => events.whereType<TailWrote>().length > wrote);
          drawn = tailItems(events).skip(1).toList();
          removed = [
            for (final event in events)
              if (event is TailItems) ...event.removedIds,
          ];
          stillQueued = [for (final item in tail.queued) item.id];
        });

        test('then the notice is drawn where it went in.', () {
          expect(
            [for (final item in drawn) (item.id, item.kind, item.text)],
            [(deliveryId, ChatItemKind.notice, summary)],
          );
        });

        test('then your message stays queued.', () {
          expect(removed, isEmpty);
          expect(stillQueued, [yoursId]);
        });
      });
    },
  );

  group(
    'Given a Claude transcript that ends with a notice and your message queued,',
    () {
      final yoursAt = DateTime.utc(2026, 11, 8, 1, 50, 15);
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/notice-rebuilt.jsonl';
        await writeLines(path, [
          enqueue(notification, DateTime.utc(2026, 11, 8, 1, 50, 14)),
          enqueue('Also end with your name.', yoursAt),
        ]);
      });

      group('when a tail starts at its end,', () {
        late List<ChatItem> queued;

        setUpAll(() async {
          final tail = ChatTail(
            adapter: claude,
            key: 'notice-rebuilt',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          collect(tail);
          await tail.ready;
          queued = tail.queued;
        });

        test('then only your message counts as queued.', () {
          expect(
            [for (final item in queued) (item.id, item.text)],
            [
              (
                'live:q:${yoursAt.millisecondsSinceEpoch}',
                'Also end with your name.',
              ),
            ],
          );
        });
      });
    },
  );

  group(
    'Given a Claude transcript whose last line is a notice the agent took at rest,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/notice-latest.jsonl';
        await writeLines(path, [
          jsonEncode({
            'type': 'ai-title',
            'aiTitle': 'Background sleep',
          }),
          jsonEncode({
            'type': 'assistant',
            'uuid': '7a1b2c3d-0000-4000-8000-000000000001',
            'timestamp': '2026-11-08T01:50:00.000Z',
            'message': {
              'id': 'msg_01AAAAAAAAAAAAAAAAAAAAAA',
              'content': [
                {'type': 'text', 'text': 'started'},
              ],
            },
          }),
          jsonEncode({
            'type': 'system',
            'subtype': 'turn_duration',
            'uuid': '7a1b2c3d-0000-4000-8000-000000000002',
            'timestamp': '2026-11-08T01:50:01.000Z',
            'durationMs': 3700,
          }),
          enqueue(notification, DateTime.utc(2026, 11, 8, 1, 50, 4)),
          dequeue(DateTime.utc(2026, 11, 8, 1, 50, 4)),
          noticeLine(notification, DateTime.utc(2026, 11, 8, 1, 50, 4)),
        ]);
      });

      group('when the rail reads its summary,', () {
        late TranscriptSummary read;
        late DateTime lastWrite;

        setUpAll(() async {
          lastWrite = (await File(path).lastModified()).toUtc();
          read = await summarize([
            TranscriptFile(key: 'notice-latest', path: path),
          ], claude);
        });

        test('then its latest message is the agent\'s reply before it.', () {
          expect(
            (read.latestMessage?.kind, read.latestMessage?.text),
            (ChatItemKind.assistantText, 'started'),
          );
        });

        test('then its latest line time includes the notification write.', () {
          expect(read.latestLineAt, lastWrite);
        });
      });
    },
  );
}
