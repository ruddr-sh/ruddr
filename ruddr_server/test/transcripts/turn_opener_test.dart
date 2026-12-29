import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart' show FileTail;
import 'package:ruddr_server/src/transcripts/pager.dart' show TranscriptFile;
import 'package:ruddr_server/src/transcripts/turn_opener.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTurnEnd,
        codexPrompt,
        codexTurnEnd;
import '../chats/support/resume_world.dart' show claudeApiError, codexFailedEnd;
import 'support/fixtures.dart';

/// Whether what Ruddr had for its agent is all that began a transcript's
/// newest turn, open or cut short (S782): nobody asked anything of its agent
/// there. With any work in it, yours, another agent's, a line of a unit's or
/// a wake's, or its own job's notice, somebody did.
void main() {
  final at = DateTime.utc(2026, 11, 20, 17);
  const changed =
      '<ruddr-watch>\n'
      'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
      'load it again with the Skill tool.\n'
      '</ruddr-watch>';
  const skills = '<ruddr-skills>\n## ruddr: Run your team.\n</ruddr-skills>';

  /// Claude's line of a lost connection that cut its turn, [id].
  String lost(String id) => claudeApiError(
    id,
    'API Error: Connection refused',
    at,
    error: 'server_error',
    apiError: 'connection_failed',
  );

  /// Whether [whoBegan] tells that Ruddr alone began the newest turn of a
  /// transcript of [lines], which [adapter] reads (mechanics only).
  Future<bool> unasked(
    List<String> lines, {
    TranscriptAdapter adapter = const ClaudeAdapter(),
  }) async {
    final path = '${(await scratchFolder()).path}/s782.jsonl';
    await writeLines(path, lines);
    return await whoBegan(
          TranscriptFile(key: 's782', path: path),
          adapter,
        ) ==
        BegunBy.ruddr;
  }

  test(
    'Given a Claude whose turn on your prompt ended, '
    'when the line of a skill that changed begins another, open still, '
    'then nobody asked for it.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', 'Look at the parser.', at),
          claudeReply('r1', 'Done.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
          claudePrompt('u2', changed, at),
        ]),
        isTrue,
      );
    },
  );

  test(
    'Given a Claude whose turn the line of a skill that changed began, '
    'when a lost connection cuts it, "Continue where you stopped." goes in, and another cuts that, '
    'then nobody asked for it.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', changed, at),
          lost('e1'),
          claudePrompt('u2', resumeNote, at),
          lost('e2'),
        ]),
        isTrue,
      );
    },
  );

  test(
    'Given a Codex whose turn on your prompt ended, '
    'when the skills it lacked begin another, which its usage limit cuts, '
    'then nobody asked for it.',
    () async {
      expect(
        await unasked(
          [
            codexPrompt('u1', 'Look at the parser.', at),
            codexTurnEnd(at),
            codexPrompt('u2', skills, at),
            codexFailedEnd(at, 'usage_limit_exceeded'),
          ],
          adapter: const CodexAdapter(),
        ),
        isTrue,
      );
    },
  );

  test(
    'Given a Claude whose turn the line of a skill that changed began, '
    'when your prompt goes into that turn, and a lost connection cuts it, '
    'then somebody did.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', changed, at),
          claudePrompt('u2', 'Look at the parser.', at),
          lost('e1'),
        ]),
        isFalse,
      );
    },
  );

  test(
    'Given a Claude whose turn on your prompt a lost connection cut, '
    'when the line of a skill that changed begins the next, which another cuts, '
    'then somebody did: your prompt\'s turn never got through.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', 'Look at the parser.', at),
          lost('e1'),
          claudePrompt('u2', changed, at),
          lost('e2'),
        ]),
        isFalse,
      );
    },
  );

  test(
    'Given a Claude whose turn on your prompt you interrupted, '
    'when the line of a skill that changed begins the next, '
    'then nobody asked for it: you ended what you asked.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', 'Look at the parser.', at),
          claudeInterrupt('i1', at),
          claudePrompt('u2', changed, at),
        ]),
        isTrue,
      );
    },
  );

  test(
    'Given a Claude at rest, '
    'when a unit\'s line goes in with that of a skill that changed ahead of it, and a lost connection cuts its turn, '
    'then somebody did.',
    () async {
      expect(
        await unasked([
          claudePrompt(
            'u1',
            '$changed\n${typedNote(['unit S81 is yours'])}',
            at,
          ),
          lost('e1'),
        ]),
        isFalse,
      );
    },
  );

  test(
    'Given a Claude at rest with a command of its own running, '
    'when that command\'s end begins a turn, which a lost connection cuts, '
    'then its own work did.',
    () async {
      expect(
        await unasked([
          claudeTaskNotice('b1', 'Sleep completed', at),
          lost('e1'),
        ]),
        isFalse,
      );
    },
  );

  test(
    'Given a Claude whose turn the line of a skill that changed began, '
    'when that turn gets through, '
    'then there is no turn left to resume, and none is told.',
    () async {
      expect(
        await unasked([
          claudePrompt('u1', changed, at),
          claudeReply('r1', 'Noted.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
        ]),
        isFalse,
      );
    },
  );

  test(
    'Given a Claude whose turn on your prompt a lost connection cut, and the line of a skill that changed after it, its transcript read to its end before, '
    'when it is read back only so far, by any number of bytes, '
    'then it is never told as one nobody asked for.',
    () async {
      final path = '${(await scratchFolder()).path}/s782.jsonl';
      await writeLines(path, [
        claudePrompt('u1', 'Look at the parser.', at),
        lost('e1'),
        claudePrompt('u2', changed, at),
      ]);
      // Where its lines end is known from here: each read below spends all
      // it may on the lines.
      final bytes = (await FileTail.wholeToOf(path))!;
      final told = <int>[
        for (var maxScan = 0; maxScan <= bytes; maxScan++)
          if (await whoBegan(
                TranscriptFile(key: 's782', path: path),
                const ClaudeAdapter(),
                maxScan: maxScan,
              ) ==
              BegunBy.ruddr)
            maxScan,
      ];

      expect(told, isEmpty);
    },
  );
}
