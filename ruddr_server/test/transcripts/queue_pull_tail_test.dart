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
/// which Up never pulls, stays queued.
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
