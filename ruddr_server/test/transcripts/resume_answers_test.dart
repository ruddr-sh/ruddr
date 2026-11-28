import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/resume_world.dart' show claudeApiError;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

// A turn Ruddr resumed after a limit is Ruddr's (team/p22 B; quiet.md): its
// resume, "Continue where you stopped.", is the turn's first line, so the
// turn answers no one and brings no news, but for a message of yours that
// comes in it. Both readers of whether a turn answered you take it so: the
// live tail's turn end (TailTurnFinished.answered) and the transcript's
// summary (answeredAt), which a chat's row and its news read.
void main() {
  const claude = ClaudeAdapter();

  /// A time on 28 November 2026, in UTC.
  DateTime at(int hour, int minute, [int second = 0]) =>
      DateTime.utc(2026, 11, 28, hour, minute, second);

  /// The ends the live tail tells of the turns in [lines], written into an
  /// empty Claude transcript it follows, with whether each answered you.
  Future<List<List<Object>>> tailedEnds(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/tailed.jsonl';
    await File(path).writeAsString('');
    final tail = ChatTail(
      adapter: claude,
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
      final expected = lines.where((line) => line.contains('turn_duration'));
      await until(() => ends.length == expected.length);
      return [
        for (final end in ends) [end.at, end.answered],
      ];
    } finally {
      await subscription.cancel();
      await tail.close();
    }
  }

  /// When the summary of a Claude transcript of [lines] says you were last
  /// answered.
  Future<DateTime?> summarizedAnswer(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/summarized.jsonl';
    await writeLines(path, lines);
    final summary = await summarize([
      TranscriptFile(key: 'summarized', path: path),
    ], claude);
    return summary.answeredAt;
  }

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
}
