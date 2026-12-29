import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCompaction,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTurnEnd,
        codexNote,
        codexPrompt;
import '../grok/support/grok_lines.dart'
    show grokCall, grokReply, grokTurn, grokUser;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A line that starts its agent's turn, as at work reads it (S211;
/// AgentRecord.atWork, rule 1): the tail tells each as it reads it, and,
/// as it follows a transcript from its end, the turn under way's newest
/// start when that turn is still open (rule 4). Each says whether your own
/// message began it, which a pause waits for as no other (S685).
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  final at = DateTime.utc(2026, 11, 26, 9);
  DateTime second(int n) => at.add(Duration(seconds: n));

  /// The times of the turn starts [events] told, in order.
  List<DateTime> begun(List<TailEvent> events) => [
    for (final event in events.whereType<TailTurnBegan>()) event.at,
  ];

  /// Whether each turn start [events] told is yours, in order.
  List<bool> yours(List<TailEvent> events) => [
    for (final event in events.whereType<TailTurnBegan>()) event.yours,
  ];

  group(
    'Given a Claude transcript whose turn of your prompt "Check the parser." you interrupted,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/interrupted.jsonl';
        await writeLines(path, [
          claudePrompt('u1', 'Check the parser.', second(1)),
          claudeInterrupt('i1', second(2)),
        ]);
      });

      test(
        'when a tail follows it from its end, '
        'then it tells no turn begun: the interrupt ended it.',
        () async {
          final tail = ChatTail(
            adapter: claude,
            key: 'interrupted',
            path: path,
          );
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(begun(events), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude transcript whose turn ended at 09:00:02, then a background job\'s notice at 09:00:03 with its reply,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/notice.jsonl';
        await writeLines(path, [
          claudePrompt('u1', 'Run both jobs.', second(1)),
          claudeTurnEnd('e1', second(2)),
          claudeTaskNotice('n1', 'First job completed.', second(3)),
          claudeReply('r1', 'Reading the first job.', second(4), tokens: 9000),
        ]);
      });

      test(
        'when a tail follows it from its end, '
        'then it tells the notice\'s turn begun at 09:00:03.',
        () async {
          final tail = ChatTail(adapter: claude, key: 'notice', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(begun(events), [second(3)]);
        },
      );
    },
  );

  group(
    'Given a Claude transcript whose open turn your prompt "Check the parser." began, a background job\'s notice read in it since,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/open.jsonl';
        await writeLines(path, [
          claudePrompt('u1', 'Check the parser.', second(1)),
          claudeTaskNotice('n1', 'First job completed.', second(2)),
        ]);
      });

      test(
        'when a tail follows it from its end, as at a restart, '
        'then that turn is yours still (S685).',
        () async {
          final tail = ChatTail(adapter: claude, key: 'open', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(yours(events), [true]);
        },
      );
    },
  );

  group(
    'Given a Claude transcript whose turn of your prompt "Check the parser." ended, and whose open one another agent\'s message "Check the lexer." began,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/theirs.jsonl';
        await writeLines(path, [
          claudePrompt('u1', 'Check the parser.', second(1)),
          claudeTurnEnd('e1', second(2)),
          claudePrompt(
            'm1',
            '<hc from="t7 review">Check the lexer.</hc>',
            second(3),
          ),
        ]);
      });

      test(
        'when a tail follows it from its end, as at a restart, '
        'then that turn isn\'t yours (S685).',
        () async {
          final tail = ChatTail(adapter: claude, key: 'theirs', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(yours(events), [false]);
        },
      );
    },
  );

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late List<TailEvent> events;

    setUp(() async {
      path = '${(await scratchFolder()).path}/live.jsonl';
      await writeLines(path, []);
      final tail = ChatTail(adapter: claude, key: 'live', path: path);
      events = tailEventsOf(tail);
      await tail.ready;
    });

    /// Appends [lines] to the transcript, and waits until the tail read
    /// them.
    Future<void> append(List<String> lines) async {
      final read = events.whereType<TailWrote>().length;
      await appendLines(path, lines);
      await until(() => events.whereType<TailWrote>().length > read);
    }

    test(
      'when your prompt "Check the parser." at 09:00:01 is read, and Claude takes your "Also check the tests" into that turn at 09:00:02, '
      'then it tells one turn begun, at 09:00:01: a message taken into the turn goes on in it.',
      () async {
        await append([
          claudePrompt('u1', 'Check the parser.', second(1)),
          claudeTakenMidTurn('t1', 'Also check the tests', second(2)),
        ]);

        expect(begun(events), [second(1)]);
      },
    );

    test(
      'when your prompt "Check the parser." is read, '
      'then the turn it begins is yours (S685).',
      () async {
        await append([claudePrompt('u1', 'Check the parser.', second(1))]);

        expect(yours(events), [true]);
      },
    );

    test(
      'when another agent\'s message "Check the lexer." is read, '
      'then the turn it begins isn\'t yours (S685).',
      () async {
        await append([
          claudePrompt(
            'm1',
            '<hc from="t7 review">Check the lexer.</hc>',
            second(1),
          ),
        ]);

        expect(yours(events), [false]);
      },
    );

    test(
      'when a background job\'s notice is read, '
      'then the turn it begins isn\'t yours (S685).',
      () async {
        await append([
          claudeTaskNotice('n1', 'First job completed.', second(1)),
        ]);

        expect(yours(events), [false]);
      },
    );

    test(
      'when the server\'s watch line "unit S1 is yours" at 09:00:01 is read, '
      'then it tells a turn begun at 09:00:01, though it draws nothing.',
      () async {
        await append([
          claudePrompt('w1', typedNote(['unit S1 is yours']), second(1)),
        ]);

        expect(begun(events), [second(1)]);
      },
    );

    test(
      'when Claude\'s `/compact` command line and its compaction are read, '
      'then it tells no turn begun: a compaction\'s lines start none.',
      () async {
        await append([
          claudePrompt(
            'c1',
            '<command-name>/compact</command-name>',
            second(1),
          ),
          claudeCompaction(
            'b1',
            second(2),
            trigger: 'manual',
            before: 90000,
            after: 9000,
          ),
        ]);

        expect(begun(events), isEmpty);
      },
    );
  });

  group('Given a tail following an empty Codex transcript,', () {
    late String path;
    late List<TailEvent> events;

    setUp(() async {
      path = '${(await scratchFolder()).path}/codex.jsonl';
      await writeLines(path, []);
      final tail = ChatTail(adapter: codex, key: 'codex', path: path);
      events = tailEventsOf(tail);
      await tail.ready;
    });

    test(
      'when your prompt "Check the parser." at 09:00:01 and its progress note "Reading the lexer first." are read, '
      'then it tells one turn begun, at 09:00:01.',
      () async {
        await appendLines(path, [
          codexPrompt('u1', 'Check the parser.', second(1)),
          codexNote('n1', 'Reading the lexer first.', second(2)),
        ]);
        await until(() => events.whereType<TailWrote>().isNotEmpty);

        expect(begun(events), [second(1)]);
      },
    );

    test(
      'when the Codex kit\'s recorded prompt of an image Codex attached from its pasted path, at 15:59:04.187, is read, '
      'then it tells one turn begun, at 15:59:04.187: a message with an image goes in as words do.',
      () async {
        // image_paths.jsonl:34, its `local_image` part and its placeholder.
        await appendLines(path, [
          fixtureLines('codex/image_paths.jsonl')[33],
        ]);
        await until(() => events.whereType<TailWrote>().isNotEmpty);

        expect(begun(events), [DateTime.utc(2026, 11, 11, 15, 59, 4, 187)]);
      },
    );
  });

  group(
    'Given the Codex kit\'s recorded transcript to the reply to its prompt of an image Codex attached from its pasted path, at 15:59:04.187, that turn\'s end not yet written,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/image.jsonl';
        // Lines 1–40: the prompt is line 34, its turn's end line 41.
        await writeLines(
          path,
          fixtureLines('codex/image_paths.jsonl').take(40).toList(),
        );
      });

      test(
        'when a tail follows it from its end, as at a restart, '
        'then it tells that turn begun, at 15:59:04.187.',
        () async {
          final tail = ChatTail(adapter: codex, key: 'image', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(begun(events), [DateTime.utc(2026, 11, 11, 15, 59, 4, 187)]);
        },
      );
    },
  );

  group(
    'Given Claude\'s recorded session that left `sleep 300` running as its turn of 08:14:57 ended, its terminal ended with that command, and which wrote down, as it resumed, that the command didn\'t finish (left_running_resumed.jsonl),',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/resumed.jsonl';
        await writeLines(
          path,
          fixtureLines('claude/left_running_resumed.jsonl'),
        );
      });

      test(
        'when a tail follows it from its end, '
        'then it tells no turn begun: Claude rests, and its next turn reads that notice (S683).',
        () async {
          final tail = ChatTail(adapter: claude, key: 'resumed', path: path);
          final events = tailEventsOf(tail);
          await tail.ready;

          expect(begun(events), isEmpty);
        },
      );

      test(
        'when its transcript\'s end is read as a server starts, '
        'then its session is at rest (S683).',
        () async {
          final summary = await summarize(
            [TranscriptFile(key: 'resumed', path: path)],
            claude,
            session: 'resumed',
          );

          expect(summary.sessionAtRest, isTrue);
        },
      );
    },
  );

  group(
    'Given a Grok transcript whose turn on your "Look at the parser." of 09:00:01 got through, its end read late, below your "Look at the tests." of 09:00:03 and Grok\'s `dart test` for it,',
    () {
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        final path = '${(await scratchFolder()).path}/late.jsonl';
        await writeLines(path, [
          grokUser('late', 1, 'Look at the parser.', second(1)),
          grokReply('late', 2, 'It holds.', second(2)),
          grokUser('late', 3, 'Look at the tests.', second(3)),
          grokCall('late', 4, 'shellToolCall', {
            'command': 'dart test',
          }, second(4)),
          jsonEncode({
            ...jsonDecode(grokTurn('late', 1, second(2)))
                as Map<String, Object?>,
            'before': 1,
          }),
        ]);
        tail = ChatTail(adapter: const GrokAdapter(), key: 'late', path: path);
      });

      group('when a tail follows it from its end, as at a restart,', () {
        setUp(() async {
          events = tailEventsOf(tail);
          await tail.ready;
        });

        test(
          'then it tells the turn under way begun at 09:00:03, by you (S854).',
          () {
            expect(
              [begun(events), yours(events)],
              [
                [second(3)],
                [true],
              ],
            );
          },
        );

        test('then its line names `dart test` (S854).', () {
          expect(tail.step?.text, 'dart test');
        });
      });
    },
  );
}
