import 'package:ruddr_server/src/calls/your_turn.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTurnEnd;
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;

/// Whose turn ended, read back from its transcript as a start reads its
/// first end (S51's calls; S220): a message queued in a turn makes it yours
/// only as the line it went in as says a person typed it, so Claude's own,
/// as its `/rate-limit-options`, never does.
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
}
