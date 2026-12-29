import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show TranscriptAdapter, resumeNote, typedNote;
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTurnEnd,
        claudeWork,
        codexPrompt;
import '../chats/support/resume_world.dart' show claudeApiError, codexFailedEnd;
import 'support/fixtures.dart';

/// Whether the agent of a terminal a restart lost was at rest, as recovery
/// reads it (S233, the coordinator's ruling of round 4): its session's
/// transcript, read back from its end, by the newest line that starts a
/// turn or ends one, as at work reads them (turnStartOf, endsTurn), by its
/// place in the file. One that starts a turn, or a failure's line, leaves
/// a turn open when the terminal was lost; a turn's end or an interrupt
/// means rest; none read tells nothing.
void main() {
  final startedAt = DateTime.utc(2026, 11, 28, 14, 33, 1);
  final endedAt = DateTime.utc(2026, 11, 28, 14, 33, 3);
  final takenAt = DateTime.utc(2026, 11, 28, 14, 33, 4);
  final triedAt = DateTime.utc(2026, 11, 28, 14, 34, 4);

  /// What [summarize] reads of the transcript of session `lost`, holding
  /// [lines], for that session, with an older session's transcript holding
  /// [older] before it, and reading at most [maxScan] bytes (mechanics
  /// only).
  Future<TranscriptSummary> readOf(
    List<String> lines, {
    List<String> older = const [],
    int maxScan = summaryScan,
    TranscriptAdapter adapter = const ClaudeAdapter(),
  }) async {
    final folder = (await scratchFolder()).path;
    final files = [
      if (older.isNotEmpty)
        TranscriptFile(key: 'older', path: '$folder/older.jsonl'),
      TranscriptFile(key: 'lost', path: '$folder/lost.jsonl'),
    ];
    if (older.isNotEmpty) await writeLines(files.first.path, older);
    await writeLines(files.last.path, lines);
    return summarize(files, adapter, session: 'lost', maxScan: maxScan);
  }

  /// Whether the session `lost` was at rest, as [readOf] reads it.
  Future<bool?> restOf(
    List<String> lines, {
    List<String> older = const [],
    int maxScan = summaryScan,
    TranscriptAdapter adapter = const ClaudeAdapter(),
  }) async {
    final read = await readOf(
      lines,
      older: older,
      maxScan: maxScan,
      adapter: adapter,
    );
    return read.sessionAtRest;
  }

  test(
    'Given the lost session\'s transcript ends its turn at 14:33:03 by its own end, '
    'when it is summarized for that session, '
    'then its agent ended that turn by itself.',
    () async {
      final read = await readOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(read.sessionEndedIn, isNotNull);
    },
  );

  test(
    'Given the lost session\'s transcript ends its turn at 14:33:03 by your interrupt, after one that ended by itself, '
    'when it is summarized for that session, '
    'then its agent didn\'t end that turn by itself.',
    () async {
      final read = await readOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeTurnEnd('e1', startedAt),
        claudePrompt('u2', 'Check the tests next.', startedAt),
        claudeInterrupt('i1', endedAt),
      ]);

      expect(read.sessionEndedIn, isNull);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes your message "Check the tests next." at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudePrompt('u2', 'Check the tests next.', takenAt),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes your message "Check the parser." at 14:33:01, then ends its turn at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes reviewer\'s mail "Check the tests next." at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudePrompt(
          'u2',
          '<hc from="t5 reviewer">Check the tests next.</hc>',
          takenAt,
        ),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes reviewer\'s mail "Check the parser." at 14:33:01, then ends its turn at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudePrompt(
          'u1',
          '<hc from="t5 reviewer">Check the parser.</hc>',
          startedAt,
        ),
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes Ruddr\'s watch line "unit S81 is yours" at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudePrompt('w1', typedNote(['unit S81 is yours']), takenAt),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes Ruddr\'s watch line "unit S81 is yours" at 14:33:01, then ends its turn at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudePrompt('w1', typedNote(['unit S81 is yours']), startedAt),
        claudeReply('r1', 'On it.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes Ruddr\'s "Continue where you stopped." at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudePrompt('u2', resumeNote, takenAt),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes Ruddr\'s "Continue where you stopped." at 14:33:01, then ends its turn at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', resumeNote, startedAt),
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes its background job\'s completion at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudeTaskNotice(
          'n1',
          'Background command "dart test" completed (exit code 0)',
          takenAt,
        ),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes its background job\'s completion at 14:33:01, then ends its turn at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudeTaskNotice(
          'n1',
          'Background command "dart test" completed (exit code 0)',
          startedAt,
        ),
        claudeReply('r1', 'The tests pass.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript takes your message "Check the parser." at 14:33:01, then your interrupt at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeInterrupt('i1', endedAt),
      ]);

      expect(atRest, isTrue);
    },
  );

  test(
    'Given the lost session\'s transcript takes your message "Check the parser." at 14:33:01, then Claude\'s "API Error: Connection refused" at 14:33:03, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeApiError(
          'x1',
          'API Error: Connection refused',
          endedAt,
          error: 'server_error',
          apiError: 'connection_failed',
        ),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes your message "Check the tests next." written with the same time, 14:33:03, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost, as the message comes later in the file.',
    () async {
      final atRest = await restOf([
        claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
        claudeTurnEnd('e1', endedAt),
        claudePrompt('u2', 'Check the tests next.', endedAt),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given the lost session\'s transcript takes your message "Check the parser." at 14:33:01, then Claude\'s work, larger than a 4 KiB read, '
    'when it is summarized for that session, reading at most 4 KiB, '
    'then it tells nothing of a rest.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        ...claudeWork('c1', endedAt, size: 8 * 1024),
      ], maxScan: 4 * 1024);

      expect(atRest, isNull);
    },
  );

  test(
    'Given an older session\'s transcript that ends its turn at 14:33:03, and the lost session\'s holding only Claude\'s reply at 14:33:04, '
    'when it is summarized for the lost session, '
    'then it tells nothing of a rest.',
    () async {
      final atRest = await restOf(
        [claudeReply('r2', 'Still on it.', takenAt, tokens: 3000)],
        older: [
          claudePrompt('u1', 'Check the parser.', startedAt),
          claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
          claudeTurnEnd('e1', endedAt),
        ],
      );

      expect(atRest, isNull);
    },
  );

  test(
    'Given the lost session\'s transcript ends a turn at 14:33:03, then takes Ruddr\'s "Continue where you stopped." at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        claudePrompt('u1', 'Check the parser.', startedAt),
        claudeTurnEnd('e1', endedAt),
        claudePrompt('u2', resumeNote, takenAt),
      ]);

      expect(atRest, isFalse);
    },
  );

  test(
    'Given Codex\'s lost session, its skills typed alone at 14:33:01, that turn cut by its usage limit at 14:33:03, and "Continue where you stopped." typed at 14:33:04, '
    'when it is summarized for that session, '
    'then its agent was at rest, as nobody asked anything of it in that turn.',
    () async {
      final atRest = await restOf([
        codexPrompt(
          'u1',
          '<ruddr-skills>\n## ruddr: Run your team.\n</ruddr-skills>',
          startedAt,
        ),
        codexFailedEnd(endedAt, 'usage_limit_exceeded'),
        codexPrompt('u2', resumeNote, takenAt),
      ], adapter: const CodexAdapter());

      expect(atRest, isTrue);
    },
  );

  test(
    'Given Codex\'s lost session, your "Check the parser." typed at 14:33:01, that turn cut by its usage limit at 14:33:03, and "Continue where you stopped." typed at 14:33:04, '
    'when it is summarized for that session, '
    'then a turn was open when its terminal was lost.',
    () async {
      final atRest = await restOf([
        codexPrompt('u1', 'Check the parser.', startedAt),
        codexFailedEnd(endedAt, 'usage_limit_exceeded'),
        codexPrompt('u2', resumeNote, takenAt),
      ], adapter: const CodexAdapter());

      expect(atRest, isFalse);
    },
  );

  test(
    'Given Codex\'s lost session, your "Check the parser." typed at 14:33:01, that turn cut by its usage limit at 14:33:03, '
    'when it is summarized for that session, '
    'then its agent was at rest, its turn over.',
    () async {
      final atRest = await restOf([
        codexPrompt('u1', 'Check the parser.', startedAt),
        codexFailedEnd(endedAt, 'usage_limit_exceeded'),
      ], adapter: const CodexAdapter());

      expect(atRest, isTrue);
    },
  );

  group(
    'Given the lost session\'s transcript ends a turn at 14:33:01, then takes the line of a skill that changed, which an earlier server typed alone, at 14:33:03,',
    () {
      final lines = [
        claudeTurnEnd('e1', startedAt),
        claudePrompt(
          'u2',
          typedNote([
            'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: load it again with the Skill tool.',
          ]),
          endedAt,
        ),
      ];

      test(
        'when it is summarized for that session, '
        'then its agent was at rest, as nobody asked anything of it in that turn.',
        () async {
          expect(await restOf(lines), isTrue);
        },
      );

      test(
        'when Claude\'s "API Error: Connection refused" comes after it, and it is summarized for that session, '
        'then its agent was at rest.',
        () async {
          final atRest = await restOf([
            ...lines,
            claudeApiError(
              'x1',
              'API Error: Connection refused',
              takenAt,
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);

          expect(atRest, isTrue);
        },
      );

      test(
        'when a lost connection cuts that turn, an earlier server types "Continue where you stopped." after it, and it is summarized for that session, '
        'then its agent was at rest.',
        () async {
          final atRest = await restOf([
            ...lines,
            claudeApiError(
              'x1',
              'API Error: Connection refused',
              takenAt,
              error: 'server_error',
              apiError: 'connection_failed',
            ),
            claudePrompt('u3', resumeNote, triedAt),
          ]);

          expect(atRest, isTrue);
        },
      );

      test(
        'when Claude takes your message "Check the tests next." in that turn, and it is summarized for that session, '
        'then a turn was open when its terminal was lost.',
        () async {
          final atRest = await restOf([
            ...lines,
            claudeTakenMidTurn('q1', 'Check the tests next.', takenAt),
          ]);

          expect(atRest, isFalse);
        },
      );
    },
  );
}
