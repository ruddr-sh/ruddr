import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A message another agent sends mid-turn is never queued (SPEC §9.4): the
/// live tail shows it only where the agent takes it, and it keeps its place
/// in Claude's queue; each leaves it by the line it turns into (S220).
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

  /// Claude's line taking a message from its queue at [at], naming none.
  String dequeue(DateTime at) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'dequeue',
    'timestamp': at.toIso8601String(),
  });

  /// Claude's line of [text] going in at [at], as hc typed it.
  String wentIn(String id, String text, DateTime at) => jsonEncode({
    'type': 'user',
    'uuid': id,
    'timestamp': at.toIso8601String(),
    'origin': {'kind': 'human'},
    'message': {'content': text},
  });

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late ChatTail tail;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/from.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(
        adapter: claude,
        key: 'from',
        path: path,
        typedByRuddr: typedThroughHc,
      );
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
        tail = ChatTail(
          adapter: claude,
          key: 'order',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        events = collect(tail);
        await tail.ready;
        await appendLines(path, [
          enqueue('<hc from="t2">Also end with gamma.</hc>', agentAt),
          enqueue('Also end with your name.', yoursAt),
        ]);
        await until(() => tail.queued.isNotEmpty);
      });

      /// Appends, for each of [texts], Claude's dequeue and the line it
      /// turns into, and waits until the tail read them (mechanics only).
      Future<void> goIn(List<String> texts) async {
        final wrote = events.whereType<TailWrote>().length;
        await appendLines(path, [
          for (final (i, text) in texts.indexed) ...[
            dequeue(yoursAt.add(Duration(seconds: i + 1))),
            wentIn('in-$i', text, yoursAt.add(Duration(seconds: i + 1))),
          ],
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
        'when the other agent\'s message goes in, its line after Claude\'s dequeue, '
        'then it is the one that left, and yours stays queued.',
        () async {
          await goIn(['<hc from="t2">Also end with gamma.</hc>']);

          expect(removedIds(events), isEmpty);
          expect([for (final item in tail.queued) item.id], [yoursId]);
        },
      );

      test(
        'when both go in, each its line after Claude\'s dequeue, '
        'then your message leaves it.',
        () async {
          await goIn([
            '<hc from="t2">Also end with gamma.</hc>',
            'Also end with your name.',
          ]);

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
          final tail = ChatTail(
            adapter: claude,
            key: 'rebuilt',
            path: path,
            typedByRuddr: typedThroughHc,
          );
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
        live = ChatTail(
          adapter: claude,
          key: 'same-time',
          path: path,
          typedByRuddr: typedThroughHc,
        );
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
        'when a new tail rebuilds the queue and the first two messages go in, each its line after Claude\'s dequeue,',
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
              typedByRuddr: typedThroughHc,
            );
            final events = collect(rebuilt);
            await rebuilt.ready;
            rebuiltQueue = [
              for (final item in rebuilt.queued) (item.id, item.text),
            ];
            final at = DateTime.utc(2026, 11, 7, 21, 20, 2);
            await appendLines(path, [
              dequeue(at),
              wentIn('in-1', 'Your first message.', at),
              dequeue(at),
              wentIn(
                'in-2',
                '<hc from="t2">Another agent\'s message.</hc>',
                at,
              ),
            ]);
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
