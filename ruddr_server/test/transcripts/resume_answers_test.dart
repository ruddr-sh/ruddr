import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show TranscriptAdapter, askNote, resumeNote, typedNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/resume_world.dart'
    show claudeApiError, codexFailedEnd, codexTurnEnd;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

// Ruddr's resume after a limit, "Continue where you stopped.", goes on with
// the turn it cut short, whoever's it was (team/p29 A, over team/p22 B;
// quiet.md, *Whose turn it is*): a turn your message started answers you
// with the agent's reply after the resume, which brings news; one a
// member's mail started answers no one. A failure's end before the
// resume, as Codex gives a turn its lost connection, ends no turn of yours,
// and an error's line, as a limit's, is never the agent's answer. Both
// readers of whether a turn answered you take it so: the live tail's turn
// end (TailTurnFinished.answered) and the transcript's summary
// (answeredAt), which a chat's row and its news read. An ask you sent as its
// box came is yours to them too, though it draws nothing, and what Ruddr types
// with nothing pressed is nobody's (S900). A note of yours it types is yours, as
// far as the words its turn ends with go, and a job left running in a turn of
// yours answers you as it ends (S941).
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();

  /// A time on 28 November 2026, in UTC.
  DateTime at(int hour, int minute, [int second = 0]) =>
      DateTime.utc(2026, 11, 28, hour, minute, second);

  /// The ends the live tail tells of the turns in [lines], written into
  /// an [adapter]'s transcript it follows, Claude's unless named, holding
  /// [held] as it starts, with whether each answered you.
  Future<List<List<Object>>> tailedEnds(
    List<String> lines, {
    TranscriptAdapter adapter = claude,
    List<String> held = const [],
  }) async {
    final path = '${(await scratchFolder()).path}/tailed.jsonl';
    await File(path).writeAsString(held.map((line) => '$line\n').join());
    final tail = ChatTail(
      adapter: adapter,
      key: 'tailed',
      path: path,
      typedByRuddr: typedThroughHc,
    );
    final ends = <TailTurnFinished>[];
    final subscription = tail.events.listen((event) {
      if (event is TailTurnFinished) ends.add(event);
    });
    try {
      await tail.ready;
      await appendLines(path, lines);
      final expected = lines.where(
        (line) =>
            line.contains('turn_duration') || line.contains('task_complete'),
      );
      await until(() => ends.length == expected.length);
      return [
        for (final end in ends) [end.at, end.answered],
      ];
    } finally {
      await subscription.cancel();
      await tail.close();
    }
  }

  /// When the summary of an [adapter]'s transcript of [lines], Claude's
  /// unless named, says you were last answered, reading only the turns
  /// that ended after [readTo] when given, as a chat's row keeps it.
  Future<DateTime?> summarizedAnswer(
    List<String> lines, {
    TranscriptAdapter adapter = claude,
    DateTime? readTo,
  }) async {
    final path = '${(await scratchFolder()).path}/summarized.jsonl';
    await writeLines(path, lines);
    final summary = await summarize(
      [TranscriptFile(key: 'summarized', path: path)],
      adapter,
      answersReadTo: readTo,
    );
    return summary.answeredAt;
  }

  group(
    "Given a Claude transcript where the reviewer's mail at 10:00 had its turn end at 10:00:06, "
    'and an issue\'s ask as its box came at 10:10 had its turn end at 10:10:06, the agent saying "Here\'s my plan." in it, '
    'and a unit\'s step, which Ruddr typed at 10:20 with nothing pressed, had its turn end at 10:20:06,',
    () {
      final lines = [
        claudePrompt(
          'm1',
          '<hc from="t12 reviewer">approved: the lexer.</hc>',
          at(10, 0),
        ),
        claudeReply('r1', 'The lexer lands.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt(
          'a1',
          askNote('Work on #5: read it, then show me your plan.'),
          at(10, 10),
        ),
        claudeReply('r2', "Here's my plan.", at(10, 10, 5), tokens: 41000),
        claudeTurnEnd('e2', at(10, 10, 6)),
        claudePrompt('w1', typedNote(['unit S1 passed']), at(10, 20)),
        claudeReply('r3', 'It lands next.', at(10, 20, 5), tokens: 42000),
        claudeTurnEnd('e3', at(10, 20, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 10:10:06 alone answered you (S900).',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), false],
            [at(10, 10, 6), true],
            [at(10, 20, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:10:06 (S900).',
        () async {
          expect(await summarizedAnswer(lines), at(10, 10, 6));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 left the tests running, its turn ending at 10:00:06, '
    "and the reviewer's mail at 10:10 left the build running, its turn ending at 10:10:06, "
    'and the tests ended at 10:20, the agent giving their result and its turn ending at 10:20:06, '
    'and the build at 10:30, its turn ending at 10:30:06,',
    () {
      final lines = [
        claudePrompt('p1', 'Run the tests.', at(10, 0)),
        claudeBackgroundCall('tests', 'dart test', at(10, 0, 1)),
        claudeTaskStarted('tests', at(10, 0, 2)),
        claudeReply('r1', 'They run.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt(
          'm1',
          '<hc from="t12 reviewer">approved: the lexer.</hc>',
          at(10, 10),
        ),
        claudeBackgroundCall('build', 'dart compile exe', at(10, 10, 1)),
        claudeTaskStarted('build', at(10, 10, 2)),
        claudeReply('r2', 'The lexer lands.', at(10, 10, 5), tokens: 41000),
        claudeTurnEnd('e2', at(10, 10, 6)),
        claudeTaskNotice(
          'tests',
          'The tests completed',
          at(10, 20),
          call: 'toolu_tests',
        ),
        claudeReply('r3', 'The tests pass.', at(10, 20, 5), tokens: 42000),
        claudeTurnEnd('e3', at(10, 20, 6)),
        claudeTaskNotice(
          'build',
          'The build completed',
          at(10, 30),
          call: 'toolu_build',
        ),
        claudeReply('r4', 'The build is done.', at(10, 30, 5), tokens: 43000),
        claudeTurnEnd('e4', at(10, 30, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turns ending at 10:00:06 and at 10:20:06 alone answered you (S941).',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(10, 10, 6), false],
            [at(10, 20, 6), true],
            [at(10, 30, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:20:06 (S941).',
        () async {
          expect(await summarizedAnswer(lines), at(10, 20, 6));
        },
      );

      test(
        'when its summary is read by a server that had read it to 10:10:06, '
        'then you were last answered at 10:20:06, by a job left before that (S941).',
        () async {
          expect(
            await summarizedAnswer(lines, readTo: at(10, 10, 6)),
            at(10, 20, 6),
          );
        },
      );

      test(
        'when its summary is read by a server that had read it to 10:20:06, '
        'then nothing in it answers you anew (S941).',
        () async {
          expect(
            await summarizedAnswer(lines, readTo: at(10, 20, 6)),
            isNull,
          );
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 left the tests running, its turn ending at 10:00:06, '
    'and the tests ended at 10:20, the agent saying "They pass, as planned." and then `·` alone, its turn ending at 10:20:06,',
    () {
      final lines = [
        claudePrompt('p1', 'Run the tests.', at(10, 0)),
        claudeBackgroundCall('tests', 'dart test', at(10, 0, 1)),
        claudeTaskStarted('tests', at(10, 0, 2)),
        claudeReply('r1', 'They run.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudeTaskNotice(
          'tests',
          'The tests completed',
          at(10, 20),
          call: 'toolu_tests',
        ),
        claudeReply(
          'r2',
          'They pass, as planned.',
          at(10, 20, 4),
          tokens: 41000,
        ),
        claudeReply('r3', '·', at(10, 20, 5), tokens: 41000),
        claudeTurnEnd('e2', at(10, 20, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 10:00:06 alone answered you (S941).',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(10, 20, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:00:06 (S941).',
        () async {
          expect(await summarizedAnswer(lines), at(10, 0, 6));
        },
      );
    },
  );

  group(
    "Given a Claude transcript where your note on a review began a turn at 10:00, the agent said \"I'm on it.\" and took a second note of yours, its turn ending at 10:00:06 with no words after that,",
    () {
      final second = typedNote([
        'harbor-review page note n5 on the review · “And the title?”',
      ]);
      final lines = [
        claudePrompt(
          'w1',
          typedNote(['harbor-review page note n3 on the review · “Why?”']),
          at(10, 0),
        ),
        claudeReply('r1', "I'm on it.", at(10, 0, 2), tokens: 40000),
        claudeEnqueue(second, at(10, 0, 3)),
        claudeRemove(second, at(10, 0, 4)),
        claudeTakenMidTurn('w2', second, at(10, 0, 4)),
        claudeTurnEnd('e1', at(10, 0, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then that turn answered no one (S941).',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then nothing in it answered you (S941).',
        () async {
          expect(await summarizedAnswer(lines), isNull);
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message in the thread "Notes" at 10:00 left the tests running, its turn ending at 10:00:06, '
    "and the reviewer's mail at 10:10 had its turn end at 10:10:06, "
    'and the tests ended at 10:20, the agent giving their result in the chat and its turn ending at 10:20:06,',
    () {
      final lines = [
        claudePrompt('p1', '[thread t1 · Notes] Run the tests.', at(10, 0)),
        claudeBackgroundCall('tests', 'dart test', at(10, 0, 1)),
        claudeTaskStarted('tests', at(10, 0, 2)),
        claudeReply('r1', 'They run.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt(
          'm1',
          '<hc from="t12 reviewer">approved: the lexer.</hc>',
          at(10, 10),
        ),
        claudeReply('r2', 'The lexer lands.', at(10, 10, 5), tokens: 41000),
        claudeTurnEnd('e2', at(10, 10, 6)),
        claudeTaskNotice(
          'tests',
          'The tests completed',
          at(10, 20),
          call: 'toolu_tests',
        ),
        claudeReply('r3', 'The tests pass.', at(10, 20, 5), tokens: 42000),
        claudeTurnEnd('e3', at(10, 20, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 10:00:06 alone answered you.',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(10, 10, 6), false],
            [at(10, 20, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:00:06.',
        () async {
          expect(await summarizedAnswer(lines), at(10, 0, 6));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 was answered by its turn end at 10:00:06, '
    'and your note on a review at 10:10 had its turn end at 10:10:06, the agent saying "Two drafts still have the old wording." last, '
    'and your next note at 10:20 had its turn end at 10:20:06 with `·` alone,',
    () {
      final lines = [
        claudePrompt('p1', 'Is the parser done?', at(10, 0)),
        claudeReply('r1', 'Yes, merged.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt(
          'w1',
          typedNote(['harbor-review page note n3 on the review · “Why?”']),
          at(10, 10),
        ),
        claudeReply(
          'r2',
          'Two drafts still have the old wording.',
          at(10, 10, 5),
          tokens: 41000,
        ),
        claudeTurnEnd('e2', at(10, 10, 6)),
        claudePrompt(
          'w2',
          typedNote(['harbor-review page note n5 in n3 · “Fine.”']),
          at(10, 20),
        ),
        claudeReply('r3', '·', at(10, 20, 5), tokens: 42000),
        claudeTurnEnd('e3', at(10, 20, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turns ending at 10:00:06 and at 10:10:06 answered you (S941).',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(10, 10, 6), true],
            [at(10, 20, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:10:06 (S941).',
        () async {
          expect(await summarizedAnswer(lines), at(10, 10, 6));
        },
      );

      test(
        'when its summary is read by a server whose version before read it all, '
        'then nothing in it answers you anew (S941).',
        () async {
          expect(
            await summarizedAnswer(lines, readTo: at(10, 20, 6)),
            isNull,
          );
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 was answered by its turn end at 10:00:06, '
    'and your next at 10:10 stopped at the usage limit at 10:11, '
    'and Ruddr resumed that turn at 12:00, the agent replying and its turn ending at 12:00:30,',
    () {
      final lines = [
        claudePrompt('p1', 'Is the parser done?', at(10, 0)),
        claudeReply('r1', 'Yes, merged.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt('p2', 'Now the lexer.', at(10, 10)),
        claudeApiError(
          'limit',
          "You've hit your limit · resets 12pm",
          at(10, 11),
          error: 'rate_limit',
          apiError: 'usage_limit_reached',
          resetsAt: at(12, 0),
        ),
        claudePrompt('n1', resumeNote, at(12, 0)),
        claudeReply('r2', 'The lexer is in.', at(12, 0, 20), tokens: 41000),
        claudeTurnEnd('e2', at(12, 0, 30)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turns ending at 10:00:06 and at 12:00:30 both answered you.',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(12, 0, 30), true],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 12:00:30.',
        () async {
          expect(await summarizedAnswer(lines), at(12, 0, 30));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 was answered by its turn end at 10:00:06, '
    "and the reviewer's mail at 10:10 stopped at the usage limit at 10:11, "
    'and Ruddr resumed that turn at 12:00, the agent replying and its turn ending at 12:00:30,',
    () {
      final lines = [
        claudePrompt('p1', 'Is the parser done?', at(10, 0)),
        claudeReply('r1', 'Yes, merged.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
        claudePrompt(
          'm1',
          '<hc from="t12 reviewer">approved: the lexer.</hc>',
          at(10, 10),
        ),
        claudeApiError(
          'limit',
          "You've hit your limit · resets 12pm",
          at(10, 11),
          error: 'rate_limit',
          apiError: 'usage_limit_reached',
          resetsAt: at(12, 0),
        ),
        claudePrompt('n1', resumeNote, at(12, 0)),
        claudeReply('r2', 'The lexer lands.', at(12, 0, 20), tokens: 41000),
        claudeTurnEnd('e2', at(12, 0, 30)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 10:00:06 answered you, and the one ending at 12:00:30 answered no one.',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
            [at(12, 0, 30), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:00:06.',
        () async {
          expect(await summarizedAnswer(lines), at(10, 0, 6));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:00 was answered by its turn end at 10:00:06, with no resume,',
    () {
      final lines = [
        claudePrompt('p1', 'Is the parser done?', at(10, 0)),
        claudeReply('r1', 'Yes, merged.', at(10, 0, 5), tokens: 40000),
        claudeTurnEnd('e1', at(10, 0, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn answered you.',
        () async {
          expect(await tailedEnds(lines), [
            [at(10, 0, 6), true],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:00:06.',
        () async {
          expect(await summarizedAnswer(lines), at(10, 0, 6));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:10 stopped at the usage limit at 10:11, '
    'and Ruddr resumed that turn at 12:00, '
    'and your message at 12:00:10 went in it, the agent replying and its turn ending at 12:00:30,',
    () {
      final lines = [
        claudePrompt('p2', 'Now the lexer.', at(10, 10)),
        claudeApiError(
          'limit',
          "You've hit your limit · resets 12pm",
          at(10, 11),
          error: 'rate_limit',
          apiError: 'usage_limit_reached',
          resetsAt: at(12, 0),
        ),
        claudePrompt('n1', resumeNote, at(12, 0)),
        claudePrompt('p3', 'And the tests for it.', at(12, 0, 10)),
        claudeReply(
          'r2',
          'The lexer and its tests are in.',
          at(12, 0, 20),
          tokens: 41000,
        ),
        claudeTurnEnd('e2', at(12, 0, 30)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 12:00:30 answered you.',
        () async {
          expect(await tailedEnds(lines), [
            [at(12, 0, 30), true],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 12:00:30.',
        () async {
          expect(await summarizedAnswer(lines), at(12, 0, 30));
        },
      );
    },
  );

  group(
    'Given a Codex transcript where your message at 10:10 failed as its connection dropped at 10:11, '
    'and Ruddr resumed that turn at 10:12, the agent replying and its turn ending at 10:12:06,',
    () {
      final lines = [
        codexPrompt('p1', 'Did the parser pass?', at(10, 10)),
        codexFailedEnd(
          at(10, 11),
          'response_stream_disconnected',
          message: 'stream disconnected before completion',
        ),
        codexPrompt('n1', resumeNote, at(10, 12)),
        codexReply('r1', 'Yes, the parser passed.', at(10, 12, 5)),
        codexTurnEnd(at(10, 12, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the failed turn answered no one, and the one ending at 10:12:06 answered you.',
        () async {
          expect(await tailedEnds(lines, adapter: codex), [
            [at(10, 11), false],
            [at(10, 12, 6), true],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:12:06.',
        () async {
          expect(
            await summarizedAnswer(lines, adapter: codex),
            at(10, 12, 6),
          );
        },
      );

      test(
        'when its summary is read with the turns to 10:11 read before, '
        'then you were last answered at 10:12:06.',
        () async {
          expect(
            await summarizedAnswer(lines, adapter: codex, readTo: at(10, 11)),
            at(10, 12, 6),
          );
        },
      );
    },
  );

  test(
    'Given a Codex transcript where your message at 10:10 failed as its connection dropped at 10:11, and Ruddr resumed that turn at 10:12, '
    'when the live tail starts on it and the agent\'s reply and its turn\'s end at 10:12:06 are written, '
    'then the turn ending at 10:12:06 answered you.',
    () async {
      final ends = await tailedEnds(
        [
          codexReply('r1', 'Yes, the parser passed.', at(10, 12, 5)),
          codexTurnEnd(at(10, 12, 6)),
        ],
        held: [
          codexPrompt('p1', 'Did the parser pass?', at(10, 10)),
          codexFailedEnd(
            at(10, 11),
            'response_stream_disconnected',
            message: 'stream disconnected before completion',
          ),
          codexPrompt('n1', resumeNote, at(10, 12)),
        ],
        adapter: codex,
      );

      expect(ends, [
        [at(10, 12, 6), true],
      ]);
    },
  );

  test(
    'Given a Codex transcript holding your message at 10:10 and its turn failed as its connection dropped at 10:11, '
    "when the live tail starts on it, and Ruddr's resume at 10:12, the agent's reply and its turn's end at 10:12:06 are written, "
    'then the turn ending at 10:12:06 answered you.',
    () async {
      final ends = await tailedEnds(
        [
          codexPrompt('n1', resumeNote, at(10, 12)),
          codexReply('r1', 'Yes, the parser passed.', at(10, 12, 5)),
          codexTurnEnd(at(10, 12, 6)),
        ],
        held: [
          codexPrompt('p1', 'Did the parser pass?', at(10, 10)),
          codexFailedEnd(
            at(10, 11),
            'response_stream_disconnected',
            message: 'stream disconnected before completion',
          ),
        ],
        adapter: codex,
      );

      expect(ends, [
        [at(10, 12, 6), true],
      ]);
    },
  );

  group(
    'Given a Codex transcript where your message at 10:10 was answered at 10:10:05, its connection dropping at 10:11, '
    'and Ruddr resumed that turn at 10:12, the agent ending it quietly at 10:12:06,',
    () {
      final lines = [
        codexPrompt('p1', 'Did the parser pass?', at(10, 10)),
        codexReply('r1', 'Yes, the parser passed.', at(10, 10, 5)),
        codexFailedEnd(
          at(10, 11),
          'response_stream_disconnected',
          message: 'stream disconnected before completion',
        ),
        codexPrompt('n1', resumeNote, at(10, 12)),
        codexReply('quiet', '·', at(10, 12, 5)),
        codexTurnEnd(at(10, 12, 6)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the failed end at 10:11 answered you, and the one at 10:12:06 answered no one.',
        () async {
          expect(await tailedEnds(lines, adapter: codex), [
            [at(10, 11), true],
            [at(10, 12, 6), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were last answered at 10:11.',
        () async {
          expect(await summarizedAnswer(lines, adapter: codex), at(10, 11));
        },
      );
    },
  );

  group(
    'Given a Claude transcript where your message at 10:10 stopped at the usage limit at 10:11, '
    'and Ruddr resumed that turn at 12:00, the agent ending it quietly at 12:00:30,',
    () {
      final lines = [
        claudePrompt('p2', 'Run the parser checks.', at(10, 10)),
        claudeApiError(
          'limit',
          "You've hit your limit · resets 12pm",
          at(10, 11),
          error: 'rate_limit',
          apiError: 'usage_limit_reached',
          resetsAt: at(12, 0),
        ),
        claudePrompt('n1', resumeNote, at(12, 0)),
        claudeReply('quiet', '·', at(12, 0, 30), tokens: 41000),
        claudeTurnEnd('e2', at(12, 0, 30)),
      ];

      test(
        'when the live tail reads it as it is written, '
        'then the turn ending at 12:00:30 answered no one.',
        () async {
          expect(await tailedEnds(lines), [
            [at(12, 0, 30), false],
          ]);
        },
      );

      test(
        'when its summary is read, '
        'then you were never answered.',
        () async {
          expect(await summarizedAnswer(lines), isNull);
        },
      );
    },
  );
}
