import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// The queue as Claude's TUI edits it (S56): a message pulled back into the
/// input (`popAll`, one per message) leaves the queue, and one the agent
/// takes mid-turn (`remove`) is the one its line names, not the oldest.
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

  List<String> removedIds(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.removedIds,
  ];

  /// Appends [lines] a few at a time, as an agent writes, each few once the
  /// tail has read the ones before.
  Future<void> appendAndRead(
    String path,
    List<TailEvent> events,
    List<String> lines,
  ) async {
    for (var i = 0; i < lines.length; i += 7) {
      final read = events.whereType<TailWrote>().length;
      await appendLines(path, lines.skip(i).take(7));
      await until(() => events.whereType<TailWrote>().length > read);
    }
  }

  /// The lines of fixture [name] up to its [n]th line holding [operation],
  /// that one included.
  List<String> upTo(String name, String operation, {int n = 1}) {
    final lines = fixtureLines(name);
    var seen = 0;
    final at = lines.indexWhere(
      (line) => line.contains('"operation":"$operation"') && ++seen == n,
    );
    return lines.take(at + 1).toList();
  }

  String queuedId(DateTime at) => 'live:q:${at.millisecondsSinceEpoch}';

  final typoId = queuedId(DateTime.utc(2026, 11, 10, 15, 19, 17, 503));
  final fixedId = queuedId(DateTime.utc(2026, 11, 10, 15, 19, 19, 451));
  final oneId = queuedId(DateTime.utc(2026, 11, 10, 16, 24, 5, 15));
  final twoId = queuedId(DateTime.utc(2026, 11, 10, 16, 24, 5, 419));

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late ChatTail tail;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/edit.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(
        adapter: claude,
        key: 'edit',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
    });

    group(
      'when the agent writes the probe session in which "Reply with one word: frist." was queued, pulled back into the input, queued again as "Reply with one word: first.", and taken mid-turn,',
      () {
        late List<ChatItem> queuedAfter;

        setUpAll(() async {
          await appendAndRead(
            path,
            events,
            fixtureLines('claude/queue_edit.jsonl'),
          );
          await until(() => events.whereType<TailTurnFinished>().isNotEmpty);
          queuedAfter = tail.queued;
        });

        test(
          'then the first copy leaves the queue as it is pulled back, and the fixed one as the agent takes it.',
          () {
            expect(removedIds(events), [typoId, fixedId]);
          },
        );

        test('then nothing is left queued.', () {
          expect(queuedAfter, isEmpty);
        });
      },
    );
  });

  group(
    'Given the probe session in which a queued message was pulled back into the input, up to its fixed copy queued again,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/edit.jsonl';
        await writeLines(
          path,
          upTo('claude/queue_edit.jsonl', 'enqueue', n: 2),
        );
      });

      test(
        'when a tail starts at its end, '
        'then the fixed copy alone counts as queued.',
        () async {
          final tail = ChatTail(
            adapter: claude,
            key: 'edit',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          collect(tail);
          await tail.ready;

          expect(
            [for (final item in tail.queued) (item.id, item.text)],
            [(fixedId, 'Reply with one word: first.')],
          );
        },
      );
    },
  );

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late ChatTail tail;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/pull.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(
        adapter: claude,
        key: 'pull',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
    });

    group(
      'when the agent writes the probe session in which "Reply with one word: one." and "Reply with one word: two." were queued, up to both pulled back into the input,',
      () {
        late List<String> removed;
        late bool emptyAfter;

        setUpAll(() async {
          final lines = upTo('claude/queue_pull_back.jsonl', 'popAll', n: 2);
          final pulled = lines.indexWhere(
            (line) => line.contains('"operation":"popAll"'),
          );
          await appendAndRead(path, events, lines.take(pulled).toList());
          final removedBefore = removedIds(events).length;
          await appendAndRead(path, events, lines.skip(pulled).toList());
          removed = removedIds(events).skip(removedBefore).toList();
          emptyAfter = tail.queueEmpty;
        });

        test('then both leave the queue as they are pulled back.', () {
          expect(removed, [oneId, twoId]);
        });

        test('then nothing is left in the queue.', () {
          expect(emptyAfter, isTrue);
        });
      },
    );
  });

  test(
    'Given a tail following an empty Claude transcript, "Reply with one word: two." to go in again once Up takes it out, '
    'when the agent writes the probe session in which it was queued after "Reply with one word: one.", up to both pulled back, '
    'then the first alone leaves the queue, and the second shows there still (S934).',
    () async {
      final path = '${(await scratchFolder()).path}/stays.jsonl';
      await File(path).writeAsString('');
      final tail = ChatTail(
        adapter: claude,
        key: 'stays',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      final events = collect(tail);
      await tail.ready;
      tail.staysShown((message) => message.text == 'Reply with one word: two.');

      await appendAndRead(
        path,
        events,
        upTo('claude/queue_pull_back.jsonl', 'popAll', n: 2),
      );

      final gone = removedIds(events).where((id) => id.startsWith('live:q:'));
      expect(
        [
          [...gone],
          [for (final item in tail.queued) item.id],
        ],
        [
          [oneId],
          [twoId],
        ],
      );
    },
  );

  group(
    'Given the probe session in which two queued messages were pulled back into the input, up to both pulled back,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/pull.jsonl';
        await writeLines(
          path,
          upTo('claude/queue_pull_back.jsonl', 'popAll', n: 2),
        );
      });

      test(
        'when a tail starts at its end, '
        'then nothing counts as queued.',
        () async {
          final tail = ChatTail(
            adapter: claude,
            key: 'pull',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          collect(tail);
          await tail.ready;

          expect(tail.queueEmpty, isTrue);
        },
      );
    },
  );

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late ChatTail tail;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/command.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(
        adapter: claude,
        key: 'command',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
    });

    test(
      'when the agent writes the probe session in which /context, then "Reply with one word: second.", were queued, up to the second taken mid-turn, '
      'then /context alone stays queued.',
      () async {
        await appendAndRead(
          path,
          events,
          upTo('claude/queue_slash_command.jsonl', 'remove'),
        );

        expect([for (final item in tail.queued) item.text], ['/context']);
      },
    );
  });

  group(
    'Given the probe session in which /context, then a prompt, were queued, up to the prompt taken mid-turn,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/command.jsonl';
        await writeLines(
          path,
          upTo('claude/queue_slash_command.jsonl', 'remove'),
        );
      });

      test(
        'when a tail starts at its end, '
        'then /context alone counts as queued.',
        () async {
          final tail = ChatTail(
            adapter: claude,
            key: 'command',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          collect(tail);
          await tail.ready;

          expect([for (final item in tail.queued) item.text], ['/context']);
        },
      );
    },
  );
}
