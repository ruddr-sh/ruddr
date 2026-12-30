import 'dart:io';

import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePasted, claudePopAll, claudeRemove;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// The queue as Up pulls it back (S57): a `popAll` tells its message pulled
/// back, a `remove` taken, and Claude's notice of a background task's end,
/// which Up never pulls, stays queued. One that goes in again shows as queued
/// until it is.
void main() {
  const claude = ClaudeAdapter();
  final at = DateTime.utc(2026, 11, 10, 18);
  const notice =
      '<task-notification>\n<task-id>b1</task-id>\n'
      '<status>completed</status>\n'
      '<summary>Background command "Sleep 2 seconds" completed (exit code 0)'
      '</summary>\n</task-notification>';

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

  group(
    'Given a tail started on a Claude transcript with your "Fix the typo." queued at 18:00, followed by a background task\'s notice,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/pull.jsonl';
        await writeLines(path, [
          claudeEnqueue('Fix the typo.', at),
          claudeEnqueue(notice, at.add(const Duration(seconds: 1))),
        ]);
        tail = ChatTail(adapter: claude, key: 'pull', path: path);
        events = collect(tail);
        await tail.ready;
      });

      group('when Up pulls yours back, its popAll written,', () {
        setUpAll(() async {
          await appendLines(path, [
            claudePopAll('Fix the typo.', at.add(const Duration(seconds: 2))),
          ]);
          await until(() => events.whereType<TailDequeued>().isNotEmpty);
        });

        test('then the tail tells yours left, pulled back.', () {
          expect(
            [
              for (final left in events.whereType<TailDequeued>())
                (left.message.text, left.pulled),
            ],
            [('Fix the typo.', true)],
          );
        });

        test('then the tail dates yours by its enqueue, at 18:00.', () {
          expect(
            [
              for (final left in events.whereType<TailDequeued>())
                left.message.at,
            ],
            [at],
          );
        });

        test('then the notice stays queued, as Up never pulls it.', () {
          expect(
            [
              for (final message in tail.queuedMessages)
                (message.text, message.taskNotice),
            ],
            [(notice, true)],
          );
        });
      });
    },
  );

  group(
    'Given a tail following a Claude transcript with your "Fix the typo." queued,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/taken.jsonl';
        await writeLines(path, [claudeEnqueue('Fix the typo.', at)]);
        tail = ChatTail(adapter: claude, key: 'taken', path: path);
        events = collect(tail);
        await tail.ready;
      });

      test(
        'when the agent takes it mid-turn, its remove written, '
        'then the tail tells it left, not pulled back.',
        () async {
          await appendLines(path, [
            claudeRemove('Fix the typo.', at.add(const Duration(seconds: 1))),
          ]);
          await until(() => events.whereType<TailDequeued>().isNotEmpty);

          expect(
            [
              for (final left in events.whereType<TailDequeued>())
                (left.message.text, left.pulled),
            ],
            [('Fix the typo.', false)],
          );
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript with another agent\'s "Continue" queued at 18:00,',
    () {
      const theirs = '<hc from="t9 helper">Continue</hc>';
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/theirs.jsonl';
        await writeLines(path, [claudeEnqueue(theirs, at)]);
        tail = ChatTail(adapter: claude, key: 'theirs', path: path);
        events = collect(tail);
        await tail.ready;
      });

      group(
        'when Up pulls it back, its popAll written at 18:00:02, and a start\'s proof reads the transcript back from 18:00,',
        () {
          late TailDequeued live;
          late TailDequeued readBack;

          setUpAll(() async {
            await appendLines(path, [
              claudePopAll(theirs, at.add(const Duration(seconds: 2))),
            ]);
            await until(() => events.whereType<TailDequeued>().isNotEmpty);
            live = events.whereType<TailDequeued>().single;
            final read = await ChatTail.replay(
              adapter: claude,
              key: 'theirs',
              path: path,
              after: -1,
              to: await File(path).length(),
            );
            readBack = read.whereType<TailDequeued>().single;
          });

          test('then the tail dates it by its enqueue, at 18:00.', () {
            expect(live.message.at, at);
          });

          test(
            'then the read back names the pull\'s line as the tail named it.',
            () {
              expect((readBack.line, readBack.pulled), (live.line, true));
            },
          );
        },
      );
    },
  );

  group(
    'Given a tail following a Claude transcript with your "Fix the typo." and "And the docs?" queued, the second to go in again once Up takes it out,',
    () {
      late String path;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/stays.jsonl';
        await writeLines(path, [
          claudeEnqueue('Fix the typo.', at),
          claudeEnqueue('And the docs?', at.add(const Duration(seconds: 1))),
        ]);
        tail = ChatTail(
          adapter: claude,
          key: 'stays',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        events = collect(tail);
        await tail.ready;
        tail.staysShown((message) => message.text == 'And the docs?');
      });

      /// The items [events] told gone, in order.
      List<String> gone() => [
        for (final event in events.whereType<TailItems>()) ...event.removedIds,
      ];

      group('when Up takes both out,', () {
        setUp(() async {
          await appendLines(path, [
            for (final text in ['Fix the typo.', 'And the docs?'])
              claudePopAll(text, at.add(const Duration(seconds: 2))),
          ]);
          await until(
            () => events.whereType<TailDequeued>().length == 2,
            what: 'both out',
          );
          await until(() => gone().isNotEmpty, what: 'the first gone');
        });

        test('then the first alone is told gone (S934).', () {
          expect(gone(), [ChatTail.queuedId(at)]);
        });

        test('then the second shows as queued still (S934).', () {
          expect(
            [for (final item in tail.queued) item.text],
            ['And the docs?'],
          );
        });
      });

      test(
        'when Up takes both out, and the second is queued again, '
        'then one change tells its old id gone, pulled back, and brings it under its new one (S934).',
        () async {
          final old = ChatTail.queuedId(at.add(const Duration(seconds: 1)));
          final again = at.add(const Duration(seconds: 3));

          await appendLines(path, [
            for (final text in ['Fix the typo.', 'And the docs?'])
              claudePopAll(text, at.add(const Duration(seconds: 2))),
            claudeEnqueue('And the docs?', again),
          ]);
          await until(() => gone().length == 2, what: 'both old ids gone');

          final change = events.whereType<TailItems>().last;
          expect(
            [
              [for (final item in change.items) (item.id, item.was)],
              change.removedIds.contains(old),
              change.pulledIds.contains(old),
            ],
            [
              [(ChatTail.queuedId(again), old)],
              true,
              true,
            ],
          );
        },
      );

      test(
        'when Up takes both out, and what put them back is over with the second out still, '
        'then the second is told gone (S934).',
        () async {
          await appendLines(path, [
            for (final text in ['Fix the typo.', 'And the docs?'])
              claudePopAll(text, at.add(const Duration(seconds: 2))),
          ]);
          await until(
            () => events.whereType<TailDequeued>().length == 2,
            what: 'both out',
          );

          tail.staysNoMore();

          expect(
            gone(),
            contains(ChatTail.queuedId(at.add(const Duration(seconds: 1)))),
          );
          expect(tail.queued, isEmpty);
        },
      );
    },
  );

  test(
    'Given your pasted list of three colours queued, '
    'when its enqueue is read, '
    'then it takes one line in Claude\'s box, as its paste does.',
    () {
      final entry = claude.parse(
        claudeEnqueue(claudePasted('red\ngreen\nblue'), at),
      );

      expect((entry as Enqueued).boxLines, 1);
    },
  );

  test(
    'Given two mails that Claude queued as one message, each a paste, three line breaks between them, '
    'when its enqueue is read, '
    'then they take two lines in Claude\'s box, one a paste (L710).',
    () {
      final built = claudePasted('<hc from="t7 builder">U1\nready</hc>');
      final passed = claudePasted('<hc from="t8 reviewer">U2\npassed</hc>');

      final entry = claude.parse(claudeEnqueue('$built\n\n\n$passed', at));

      expect((entry as Enqueued).boxLines, 2);
    },
  );

  test(
    'Given your three lines typed and queued, '
    'when its enqueue is read, '
    'then it takes three lines in Claude\'s box.',
    () {
      final entry = claude.parse(claudeEnqueue('red\ngreen\nblue', at));

      expect((entry as Enqueued).boxLines, 3);
    },
  );
}
