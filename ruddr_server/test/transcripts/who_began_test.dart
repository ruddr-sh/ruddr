import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart' show FileTail;
import 'package:ruddr_server/src/transcripts/pager.dart' show TranscriptFile;
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:ruddr_server/src/transcripts/turn_opener.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../chats/support/resume_world.dart' show claudeApiError, codexFailedEnd;
import '../grok/support/grok_lines.dart';
import 'support/fixtures.dart';

/// Who began a turn, as Ruddr reads it in each of the four ways it looks
/// (S854): live, as its lines come; live again, once the server started over
/// them; at a restart, for whether its agent rests; and for a resume. Each
/// says the same of the same lines, whichever agent wrote them.
void main() {
  final at = DateTime.utc(2026, 12, 28, 12);
  const skills = '<ruddr-skills>\n## ruddr: Run your team.\n</ruddr-skills>';
  const mail = '<hc from="t5 reviewer">Check the tests next.</hc>';

  /// Who began the newest turn of a transcript of [lines], which [adapter]
  /// reads, open or cut short, as each way that looks tells it: a tail that
  /// read them as they came, one that starts at their end, and a resume's
  /// read; and whether its agent rests, which is what a restart's read tells
  /// of it (mechanics only).
  Future<({BegunBy live, BegunBy started, bool? rests, BegunBy resume})> begun(
    List<String> lines,
    TranscriptAdapter adapter,
  ) async {
    final path = '${(await scratchFolder()).path}/s854.jsonl';
    await writeLines(path, const []);
    final live = ChatTail(adapter: adapter, key: 's854', path: path);
    addTearDown(live.close);
    await live.ready;
    await writeLines(path, lines);
    await live.caughtUp();
    final started = ChatTail(adapter: adapter, key: 's854', path: path);
    addTearDown(started.close);
    await started.ready;
    final file = TranscriptFile(key: 's854', path: path);
    final summary = await summarize([file], adapter, session: 's854');
    return (
      live: live.begunBy,
      started: started.begunBy,
      rests: summary.sessionAtRest,
      resume: await whoBegan(file, adapter),
    );
  }

  /// Whether the agent of a transcript of [lines], which [adapter] reads,
  /// rests at its end, as a tail that read them as they came tells it, one
  /// that starts at their end, and a restart's read (mechanics only).
  Future<({bool? live, bool? started, bool? restart})> rests(
    List<String> lines,
    TranscriptAdapter adapter,
  ) async {
    final path = '${(await scratchFolder()).path}/s854.jsonl';
    await writeLines(path, const []);
    final live = ChatTail(adapter: adapter, key: 's854', path: path);
    addTearDown(live.close);
    await live.ready;
    await writeLines(path, lines);
    await live.caughtUp();
    final started = ChatTail(adapter: adapter, key: 's854', path: path);
    addTearDown(started.close);
    await started.ready;
    final summary = await summarize(
      [TranscriptFile(key: 's854', path: path)],
      adapter,
      session: 's854',
    );
    return (
      live: live.atRest,
      started: started.atRest,
      restart: summary.sessionAtRest,
    );
  }

  /// Who began the newest turn of a transcript of [lines], which [adapter]
  /// reads, and whether its session rests, looking no further back than its
  /// last [look] bytes (mechanics only).
  Future<({BegunBy resume, bool? restart})> within(
    int look,
    List<String> lines,
    TranscriptAdapter adapter,
  ) async {
    final path = '${(await scratchFolder()).path}/s854.jsonl';
    await writeLines(path, lines);
    // Where its lines end is known from here: each read below spends all it
    // may on the lines.
    await FileTail.wholeToOf(path);
    final file = TranscriptFile(key: 's854', path: path);
    final summary = await summarize(
      [file],
      adapter,
      session: 's854',
      maxScan: look,
    );
    return (
      resume: await whoBegan(file, adapter, maxScan: look),
      restart: summary.sessionAtRest,
    );
  }

  test(
    'Given Claude at rest, then your message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeReply('r1', 'Done.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
          claudePrompt('u2', 'Check the tests next.', at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Claude at rest, then reviewer\'s message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeReply('r1', 'Done.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
          claudePrompt('u2', mail, at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Claude at rest, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked for that turn.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeReply('r1', 'Done.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
          claudePrompt('u2', skills, at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Claude at rest, then its skills, which Ruddr typed, and your message "Check the tests next." after them, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeReply('r1', 'Done.', at, tokens: 1000),
          claudeTurnEnd('e1', at),
          claudePrompt('u2', skills, at),
          claudePrompt('u3', 'Check the tests next.', at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Codex at rest, then your message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          codexPrompt('u1', 'Look at the parser.', at),
          codexReply('r1', 'Done.', at),
          codexTurnEnd(at),
          codexPrompt('u2', 'Check the tests next.', at),
        ],
        const CodexAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Codex at rest, then reviewer\'s message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          codexPrompt('u1', 'Look at the parser.', at),
          codexReply('r1', 'Done.', at),
          codexTurnEnd(at),
          codexPrompt('u2', mail, at),
        ],
        const CodexAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Codex at rest, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked for that turn.',
    () async {
      final told = await begun(
        [
          codexPrompt('u1', 'Look at the parser.', at),
          codexReply('r1', 'Done.', at),
          codexTurnEnd(at),
          codexPrompt('u2', skills, at),
        ],
        const CodexAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Codex at rest, then its skills, which Ruddr typed, and your message "Check the tests next." after them, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          codexPrompt('u1', 'Look at the parser.', at),
          codexReply('r1', 'Done.', at),
          codexTurnEnd(at),
          codexPrompt('u2', skills, at),
          codexPrompt('u3', 'Check the tests next.', at),
        ],
        const CodexAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Grok at rest, then your message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, 'Look at the parser.', at),
          grokReply('s854', 2, 'Done.', at),
          grokTurn('s854', 1, at),
          grokUser('s854', 3, 'Check the tests next.', at),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Grok at rest, then reviewer\'s message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, 'Look at the parser.', at),
          grokReply('s854', 2, 'Done.', at),
          grokTurn('s854', 1, at),
          grokUser('s854', 3, mail, at),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Grok at rest, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked for that turn.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, 'Look at the parser.', at),
          grokReply('s854', 2, 'Done.', at),
          grokTurn('s854', 1, at),
          grokUser('s854', 3, skills, at),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Grok at rest, then its skills, which Ruddr typed, and your message "Check the tests next." after them, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, 'Look at the parser.', at),
          grokReply('s854', 2, 'Done.', at),
          grokTurn('s854', 1, at),
          grokUser('s854', 3, skills, at),
          grokUser('s854', 4, 'Check the tests next.', at),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Antigravity at rest, then your message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          antigravityStep(0, 'USER_INPUT', at, content: 'Look at the parser.'),
          antigravityStep(
            1,
            'PLANNER_RESPONSE',
            at,
            content: 'Done.',
            model: 'gemini-4-hydrogen-low',
          ),
          antigravityStep(
            2,
            'USER_INPUT',
            at,
            content: 'Check the tests next.',
          ),
        ],
        const AntigravityAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Antigravity at rest, then reviewer\'s message "Check the tests next.", '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          antigravityStep(0, 'USER_INPUT', at, content: 'Look at the parser.'),
          antigravityStep(
            1,
            'PLANNER_RESPONSE',
            at,
            content: 'Done.',
            model: 'gemini-4-hydrogen-low',
          ),
          antigravityStep(2, 'USER_INPUT', at, content: mail),
        ],
        const AntigravityAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Antigravity at rest, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked for that turn.',
    () async {
      final told = await begun(
        [
          antigravityStep(0, 'USER_INPUT', at, content: 'Look at the parser.'),
          antigravityStep(
            1,
            'PLANNER_RESPONSE',
            at,
            content: 'Done.',
            model: 'gemini-4-hydrogen-low',
          ),
          antigravityStep(2, 'USER_INPUT', at, content: skills),
        ],
        const AntigravityAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Antigravity at rest, then its skills, which Ruddr typed, and your message "Check the tests next." after them, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for that turn.',
    () async {
      final told = await begun(
        [
          antigravityStep(0, 'USER_INPUT', at, content: 'Look at the parser.'),
          antigravityStep(
            1,
            'PLANNER_RESPONSE',
            at,
            content: 'Done.',
            model: 'gemini-4-hydrogen-low',
          ),
          antigravityStep(2, 'USER_INPUT', at, content: skills),
          antigravityStep(
            3,
            'USER_INPUT',
            at,
            content: 'Check the tests next.',
          ),
        ],
        const AntigravityAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Claude whose turn on your message a lost connection cut, then the line of a skill that changed, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked: what you asked never got through.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeApiError(
            'x1',
            'API Error: Connection refused',
            at,
            error: 'server_error',
            apiError: 'connection_failed',
          ),
          claudePrompt('u2', skills, at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Codex whose turn on your message its usage limit cut, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked: what you asked never got through.',
    () async {
      final told = await begun(
        [
          codexPrompt('u1', 'Look at the parser.', at),
          codexFailedEnd(at, 'usage_limit_exceeded'),
          codexPrompt('u2', skills, at),
        ],
        const CodexAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Claude whose turn on your message you interrupted, then its skills, which Ruddr typed, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked: you ended what you asked.',
    () async {
      final told = await begun(
        [
          claudePrompt('u1', 'Look at the parser.', at),
          claudeInterrupt('i1', at),
          claudePrompt('u2', skills, at),
        ],
        const ClaudeAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Grok\'s turn on your message, then its skills, which Ruddr typed, and the end of your turn, read late, below them, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says nobody asked for the turn that goes on: yours got through before it.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, 'Look at the parser.', at),
          grokReply('s854', 2, 'Done.', at),
          grokUser('s854', 3, skills, at),
          jsonEncode({
            ...jsonDecode(grokTurn('s854', 1, at)) as Map<String, Object?>,
            'before': 1,
          }),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.ruddr,
        started: BegunBy.ruddr,
        rests: true,
        resume: BegunBy.ruddr,
      ));
    },
  );

  test(
    'Given Grok\'s skills, which Ruddr typed, then your message "Look at the parser.", and the end of the skills\' turn, read late, below it, '
    'when it is read live, at the server\'s start, at a restart and for a resume, '
    'then each says somebody asked for the turn that goes on.',
    () async {
      final told = await begun(
        [
          grokUser('s854', 1, skills, at),
          grokReply('s854', 2, 'Noted.', at),
          grokUser('s854', 3, 'Look at the parser.', at),
          jsonEncode({
            ...jsonDecode(grokTurn('s854', 1, at)) as Map<String, Object?>,
            'before': 1,
          }),
        ],
        const GrokAdapter(),
      );

      expect(told, (
        live: BegunBy.asked,
        started: BegunBy.asked,
        rests: false,
        resume: BegunBy.asked,
      ));
    },
  );

  test(
    'Given Claude at work on your message "Look at the parser.", '
    'when you interrupt it, '
    'then it rests, live, at the server\'s start and at a restart.',
    () async {
      final told = await rests([
        claudePrompt('u1', 'Look at the parser.', at),
        claudeInterrupt('i1', at),
      ], const ClaudeAdapter());

      expect(told, (live: true, started: true, restart: true));
    },
  );

  test(
    'Given Codex at work on your message "Look at the parser.", '
    'when its turn ends on its usage limit, '
    'then it rests, live, at the server\'s start and at a restart.',
    () async {
      final told = await rests([
        codexPrompt('u1', 'Look at the parser.', at),
        codexFailedEnd(at, 'usage_limit_exceeded'),
      ], const CodexAdapter());

      expect(told, (live: true, started: true, restart: true));
    },
  );

  test(
    'Given Grok at work on your message "Check the tests next.", '
    'when the end of its turn before is written below it, '
    'then it doesn\'t rest, live, at the server\'s start or at a restart.',
    () async {
      final told = await rests([
        grokUser('s854', 1, 'Look at the parser.', at),
        grokReply('s854', 2, 'Done.', at),
        grokUser('s854', 3, 'Check the tests next.', at),
        jsonEncode({
          ...jsonDecode(grokTurn('s854', 1, at)) as Map<String, Object?>,
          'before': 1,
        }),
      ], const GrokAdapter());

      expect(told, (live: false, started: false, restart: false));
    },
  );

  test(
    'Given Claude whose turn its skills began, a lost connection cutting it after a reply of 5,600 characters, '
    'when a restart and a resume look back no further than 2,000 bytes, '
    'then neither takes it for one nobody asked for: who began it isn\'t known.',
    () async {
      final told = await within(2000, [
        claudePrompt('u1', skills, at),
        claudeReply('r1', 'A long reply. ' * 400, at, tokens: 2000),
        claudeApiError(
          'x1',
          'API Error: Connection refused',
          at,
          error: 'server_error',
          apiError: 'connection_failed',
        ),
      ], const ClaudeAdapter());

      expect(told, (resume: BegunBy.unknown, restart: false));
    },
  );

  test(
    'Given Codex whose turn its skills began, its usage limit cutting it after a reply of 5,600 characters, and "Continue where you stopped." after that, '
    'when a restart and a resume look back no further than 2,000 bytes, '
    'then neither takes it for one nobody asked for: who began it isn\'t known.',
    () async {
      final told = await within(2000, [
        codexPrompt('u1', skills, at),
        codexReply('r1', 'A long reply. ' * 400, at),
        codexFailedEnd(at, 'usage_limit_exceeded'),
        codexPrompt('u2', resumeNote, at),
      ], const CodexAdapter());

      expect(told, (resume: BegunBy.unknown, restart: false));
    },
  );

  test(
    'Given Grok whose turn its skills began, a reply of 5,600 characters, and "Continue where you stopped." after it, '
    'when a restart and a resume look back no further than 2,000 bytes, '
    'then neither takes it for one nobody asked for: who began it isn\'t known.',
    () async {
      final told = await within(2000, [
        grokUser('s854', 1, skills, at),
        grokReply('s854', 2, 'A long reply. ' * 400, at),
        grokUser('s854', 3, resumeNote, at),
      ], const GrokAdapter());

      expect(told, (resume: BegunBy.unknown, restart: false));
    },
  );

  test(
    'Given Antigravity whose turn its skills began, their text of 5,600 characters, and "Continue where you stopped." after it, '
    'when a restart and a resume look back no further than 2,000 bytes, '
    'then neither takes it for one nobody asked for: who began it isn\'t known.',
    () async {
      final told = await within(2000, [
        antigravityStep(
          0,
          'USER_INPUT',
          at,
          content:
              '<ruddr-skills>\n${'Run your team. ' * 400}\n</ruddr-skills>',
        ),
        antigravityStep(1, 'USER_INPUT', at, content: resumeNote),
      ], const AntigravityAdapter());

      expect(told, (resume: BegunBy.unknown, restart: false));
    },
  );

  test(
    'Given Claude\'s transcript read as its turn on your message was cut by a lost connection, then the line of its skills, which Ruddr typed, '
    'when a restart reads only what came since, '
    'then somebody asked for its turn, and it isn\'t at rest.',
    () async {
      final path = '${(await scratchFolder()).path}/s854.jsonl';
      final before = [
        claudePrompt('u1', 'Look at the parser.', at),
        claudeApiError(
          'x1',
          'API Error: Connection refused',
          at,
          error: 'server_error',
          apiError: 'connection_failed',
        ),
      ];
      final read = await writeLines(path, before);
      final reached = await read.length();
      await writeLines(path, [...before, claudePrompt('u2', skills, at)]);

      final summary = await summarize(
        [TranscriptFile(key: 's854', path: path)],
        const ClaudeAdapter(),
        session: 's854',
        floors: {path: reached},
      );

      expect(summary.sessionAtRest, isFalse);
    },
  );

  test(
    'Given Grok\'s transcript read as its turn on your message went on, its skills, which Ruddr typed, after it, then the end of your turn, read late, which its live chat counted already, '
    'when a restart reads only what came since, '
    'then its session rests: nobody asked for the turn that goes on.',
    () async {
      final path = '${(await scratchFolder()).path}/s854.jsonl';
      final before = [
        grokUser('s854', 1, 'Look at the parser.', at),
        grokReply('s854', 2, 'Done.', at),
        grokUser('s854', 3, skills, at),
      ];
      final read = await writeLines(path, before);
      final reached = await read.length();
      await writeLines(path, [
        ...before,
        jsonEncode({
          ...jsonDecode(grokTurn('s854', 1, at)) as Map<String, Object?>,
          'before': 1,
        }),
      ]);

      final summary = await summarize(
        [TranscriptFile(key: 's854', path: path)],
        const GrokAdapter(),
        session: 's854',
        floors: {path: reached},
        answersReadTo: at,
      );

      expect(summary.sessionAtRest, isTrue);
    },
  );
}
