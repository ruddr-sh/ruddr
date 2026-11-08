import 'dart:convert';
import 'dart:io';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/chat_tail.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A message another agent sends mid-turn is never queued (SPEC §9.4): the
/// live tail shows it only where the agent takes it, and it keeps its place
/// in Claude's queue, so yours still leave it in order.
void main() {
  const claude = ClaudeAdapter();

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

  List<String> removedIds(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.removedIds,
  ];

  /// Claude's line queueing [text] at [at].
  String enqueue(String text, DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'enqueue',
    'timestamp': at.toIso8601String(),
    'content': text,
  });

  /// Claude's line taking the queue's oldest message at [at].
  String dequeue(DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'dequeue',
    'timestamp': at.toIso8601String(),
  });

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late ChatTail tail;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/from.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(adapter: claude, key: 'from', path: path);
      events = collect(tail);
      await tail.ready;
    });

    group(
      'when the agent writes the probe session of messages from other terminals into it,',
      () {
        late List<ChatItem> items;
        late List<ChatItem> queued;

        setUpAll(() async {
          final lines = fixtureLines('claude/from_agents.jsonl');
          for (var i = 0; i < lines.length; i += 7) {
            await appendLines(path, lines.skip(i).take(7));
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          await until(
            () =>
                events.whereType<TailTurnFinished>().length ==
                lines.where((line) => line.contains('turn_duration')).length,
          );
          items = tailItems(events);
          queued = tail.queued;
        });

        test('then nothing came as queued.', () {
          expect(
            [
              for (final item in items)
                if (item.queued || item.id.startsWith('live:q:')) item.id,
            ],
            isEmpty,
          );
        });

        test(
          'then each message from another agent came once, where the agent took it.',
          () {
            expect(
              [
                for (final item in items)
                  if (item.kind == ChatItemKind.fromAgent) item.text,
              ],
              [
                'Reply with one word: alpha.',
                'Reply with one word: beta.',
                'Also end your reply with the word gamma.',
                'Also end your reply with the word delta.',
                startsWith('Reply with one word: epsilon. tide'),
                'Reply with one word:\nzeta.',
              ],
            );
          },
        );

        test('then nothing is queued at the end.', () {
          expect(queued, isEmpty);
        });
      },
    );
  });

  group(
    'Given a tail following a Claude transcript where another agent\'s message queued before yours,',
    () {
      final agentAt = DateTime.utc(2026, 11, 7, 21, 20, 1);
      final yoursAt = DateTime.utc(2026, 11, 7, 21, 20, 2);
      final yoursId = 'live:q:${yoursAt.millisecondsSinceEpoch}';
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/order.jsonl';
        await File(path).writeAsString('');
        tail = ChatTail(adapter: claude, key: 'order', path: path);
        events = collect(tail);
        await tail.ready;
        await appendLines(path, [
          enqueue('<hc from="t2">Also end with gamma.</hc>', agentAt),
          enqueue('Also end with your name.', yoursAt),
        ]);
        await until(() => tail.queued.isNotEmpty);
      });

      /// Appends Claude's [count] dequeues, and waits until the tail read
      /// them.
      Future<void> giveUp(int count) async {
        final wrote = events.whereType<TailWrote>().length;
        await appendLines(path, [
          for (var i = 1; i <= count; i++)
            dequeue(yoursAt.add(Duration(seconds: i))),
        ]);
        await until(() => events.whereType<TailWrote>().length > wrote);
      }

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

      test(
        'when the queue gives up its oldest, '
        'then the other agent\'s message is the one that left, and yours stays queued.',
        () async {
          await giveUp(1);

          expect(removedIds(events), isEmpty);
          expect([for (final item in tail.queued) item.id], [yoursId]);
        },
      );

      test(
        'when the queue gives up both, '
        'then your message leaves it.',
        () async {
          await giveUp(2);

          expect(removedIds(events), [yoursId]);
          expect(tail.queued, isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude transcript that ends with another agent\'s message and yours queued,',
    () {
      final agentAt = DateTime.utc(2026, 11, 7, 21, 20, 1);
      final yoursAt = DateTime.utc(2026, 11, 7, 21, 20, 2);
      final yoursId = 'live:q:${yoursAt.millisecondsSinceEpoch}';
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/rebuilt.jsonl';
        await writeLines(path, [
          enqueue('<hc from="t2">Also end with gamma.</hc>', agentAt),
          enqueue('Also end with your name.', yoursAt),
        ]);
      });

      test(
        'when a tail starts at its end, '
        'then only your message counts as queued.',
        () async {
          final tail = ChatTail(adapter: claude, key: 'rebuilt', path: path);
          collect(tail);
          await tail.ready;

          expect(
            [for (final item in tail.queued) (item.id, item.text)],
            [(yoursId, 'Also end with your name.')],
          );
        },
      );
    },
  );

  group(
    'Given your two messages and an agent message between them queued in the same millisecond,',
    () {
      late String path;
      late ChatTail live;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/same-time.jsonl';
        await writeLines(path, []);
        live = ChatTail(adapter: claude, key: 'same-time', path: path);
        collect(live);
        await live.ready;
        final at = DateTime.utc(2026, 11, 7, 21, 20, 1);
        await appendLines(path, [
          enqueue('Your first message.', at),
          enqueue('<hc from="t2">Another agent\'s message.</hc>', at),
          enqueue('Your second message.', at),
        ]);
        await until(() => live.queued.length == 2);
      });

      group(
        'when a new tail rebuilds the queue and the first two messages leave it,',
        () {
          late List<(String, String?)> liveQueue;
          late List<(String, String?)> rebuiltQueue;
          late List<(String, String?)> remaining;
          late List<String> removed;

          setUpAll(() async {
            liveQueue = [for (final item in live.queued) (item.id, item.text)];
            await live.close();
            final rebuilt = ChatTail(
              adapter: claude,
              key: 'same-time',
              path: path,
            );
            final events = collect(rebuilt);
            await rebuilt.ready;
            rebuiltQueue = [
              for (final item in rebuilt.queued) (item.id, item.text),
            ];
            final at = DateTime.utc(2026, 11, 7, 21, 20, 2);
            await appendLines(path, [dequeue(at), dequeue(at)]);
            await until(() => events.whereType<TailWrote>().isNotEmpty);
            remaining = [
              for (final item in rebuilt.queued) (item.id, item.text),
            ];
            removed = removedIds(events);
          });

          test(
            'then both of your messages retain their distinct live ids.',
            () {
              expect(liveQueue.map((item) => item.$2), [
                'Your first message.',
                'Your second message.',
              ]);
              expect(liveQueue.map((item) => item.$1).toSet(), hasLength(2));
              expect(rebuiltQueue, liveQueue);
            },
          );

          test(
            'then only your first message is removed and your second remains.',
            () {
              expect(removed, [liveQueue.first.$1]);
              expect(remaining, [liveQueue.last]);
            },
          );
        },
      );
    },
  );
}
