import 'package:ruddr_server/src/calls/your_turn.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show askNote, resumeNote;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/resume_world.dart' show codexFailedEnd, codexTurnEnd;
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;

/// Whose turn ended, read back from its transcript as a start reads its
/// first end (S51's calls; S220): a message queued in a turn makes it yours
/// only as the line it went in as says a person typed it, so Claude's own,
/// as its `/rate-limit-options`, never does; and Ruddr's resume goes on
/// with the turn it cut short, whoever's it was (team/p29 A).
void main() {
  const claude = ClaudeAdapter();
  final at = DateTime.utc(2026, 11, 27, 14);
  DateTime later(int seconds) => at.add(Duration(seconds: seconds));

  /// [lines] as a transcript of their own (mechanics only).
  Future<List<TranscriptFile>> transcriptOf(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/session.jsonl';
    await writeLines(path, lines);
    return [TranscriptFile(key: 'session', path: path)];
  }

  group(
    'Given a Claude transcript whose turn a background task\'s notice began at 14:00, Claude queueing its own "/rate-limit-options" in it at 14:00:01, the turn ending at 14:00:05, Claude taking it to run as its own command,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudeTaskNotice('notice-1', 'Tests passed', at),
          claudeEnqueue('/rate-limit-options', later(1)),
          claudeReply('reply-1', 'The tests pass.', later(2), tokens: 3000),
          claudeDequeue(later(5)),
          claudeTurnEnd('end-1', later(5)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it isn\'t yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(5)), isFalse);
      });
    },
  );

  group(
    'Given a Claude transcript whose turn a background task\'s notice began at 14:00, your "Fix the parser" queued in it at 14:00:01, the turn ending at 14:00:05, Claude taking yours, which went in at 14:00:06 as a line a person typed,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudeTaskNotice('notice-1', 'Tests passed', at),
          claudeEnqueue('Fix the parser', later(1)),
          claudeReply('reply-1', 'The tests pass.', later(2), tokens: 3000),
          claudeDequeue(later(5)),
          claudeTurnEnd('end-1', later(5)),
          claudePrompt('prompt-1', 'Fix the parser', later(6)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it is yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(5)), isTrue);
      });
    },
  );

  group(
    "Given a Claude transcript where the reviewer's mail went in at 14:00, its turn ending at 14:00:05, an issue's ask as its box came at 14:01, Claude's plan at 14:01:05 and the turn ending at 14:01:10,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudePrompt(
            'mail-1',
            '<hc from="t12 reviewer">approved: the retry.</hc>',
            at,
          ),
          claudeTurnEnd('end-1', later(5)),
          claudePrompt(
            'ask-1',
            askNote('Work on #5: read it, then show me your plan.'),
            later(60),
          ),
          claudeReply('reply-1', "Here's my plan.", later(65), tokens: 3000),
          claudeTurnEnd('end-2', later(70)),
        ]);
      });

      test('when the mail\'s turn\'s end is read back, '
          'then it isn\'t yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(5)), isFalse);
      });

      test('when the ask\'s turn\'s end is read back, '
          'then it is yours (S900).', () async {
        expect(await yourTurnEndingAt(files, claude, later(70)), isTrue);
      });
    },
  );

  group(
    "Given a Claude transcript where the reviewer's mail went in at 14:00, an issue's ask as its box came queued at 14:00:01 and taken into that turn at 14:00:02, Claude's plan at 14:00:05 and the turn ending at 14:00:10,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final ask = askNote('Work on #5: read it, then show me your plan.');
        files = await transcriptOf([
          claudePrompt(
            'mail-1',
            '<hc from="t12 reviewer">approved: the retry.</hc>',
            at,
          ),
          claudeEnqueue(ask, later(1)),
          claudeRemove(ask, later(2)),
          claudeTakenMidTurn('ask-1', ask, later(2)),
          claudeReply('reply-1', "Here's my plan.", later(5), tokens: 3000),
          claudeTurnEnd('end-1', later(10)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it is yours (S900).', () async {
        expect(await yourTurnEndingAt(files, claude, later(10)), isTrue);
      });
    },
  );

  group(
    "Given a Claude transcript where your Check the Projects view. went in at 14:00, its turn cut short with no end, Ruddr's resume going in at 14:00:10, Claude's report at 14:00:15 and the turn ending at 14:00:20,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudePrompt('prompt-1', 'Check the Projects view.', at),
          claudePrompt('resume', resumeNote, later(10)),
          claudeReply(
            'reply-1',
            'The Projects view passes.',
            later(15),
            tokens: 3000,
          ),
          claudeTurnEnd('end-1', later(20)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it is yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(20)), isTrue);
      });
    },
  );

  group(
    "Given a Claude transcript where the reviewer's mail went in at 14:00, its turn cut short with no end, Ruddr's resume going in at 14:00:10, Claude's report at 14:00:15 and the turn ending at 14:00:20,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudePrompt(
            'mail-1',
            '<hc from="t12 reviewer">approved: the retry.</hc>',
            at,
          ),
          claudePrompt('resume', resumeNote, later(10)),
          claudeReply('reply-1', 'The retry lands.', later(15), tokens: 3000),
          claudeTurnEnd('end-1', later(20)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it isn\'t yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(20)), isFalse);
      });
    },
  );

  group(
    "Given a Claude transcript where your Check the Projects view. went in at 14:00, its turn cut short with no end, Ruddr's resume going in at 14:00:10, your Check the list too. at 14:00:12, Claude's report at 14:00:15 and the turn ending at 14:00:20,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          claudePrompt('prompt-1', 'Check the Projects view.', at),
          claudePrompt('resume', resumeNote, later(10)),
          claudePrompt('prompt-2', 'Check the list too.', later(12)),
          claudeReply(
            'reply-1',
            'The Projects view and its list pass.',
            later(15),
            tokens: 3000,
          ),
          claudeTurnEnd('end-1', later(20)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it is yours.', () async {
        expect(await yourTurnEndingAt(files, claude, later(20)), isTrue);
      });
    },
  );

  group(
    "Given a Codex transcript where your Check the Projects view. went in at 14:00, its turn failed as its connection dropped at 14:00:05, Ruddr's resume going in at 14:00:10, Codex's report at 14:00:15 and the turn ending at 14:00:20,",
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        files = await transcriptOf([
          codexPrompt('prompt-1', 'Check the Projects view.', at),
          codexFailedEnd(
            later(5),
            'response_stream_disconnected',
            message: 'stream disconnected before completion',
          ),
          codexPrompt('resume', resumeNote, later(10)),
          codexReply('reply-1', 'The Projects view passes.', later(15)),
          codexTurnEnd(later(20)),
        ]);
      });

      test('when the turn\'s end is read back, '
          'then it is yours.', () async {
        expect(
          await yourTurnEndingAt(files, const CodexAdapter(), later(20)),
          isTrue,
        );
      });
    },
  );
}
