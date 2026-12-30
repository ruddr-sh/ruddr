import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeNote, resumeNoteOf;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart'
    show claudeBashCall, claudeCallResult;
import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;

/// The server's resume, "Continue where you stopped.", typed in as one
/// `<ruddr-resume>` note (S146), reads as Ruddr's information line, which
/// carries its label to the app (A165): the app knows it by that label,
/// never by its words, so that your own message with those words stays
/// yours. It goes on with the turn it cut short, whoever's it was
/// (team/p29 A), wherever a turn's owner is read: a page's lead too, when
/// the resume is on a page before it.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const lineId = '6c1f0a52-0000-4000-8000-000000000165';
  final at = DateTime.utc(2026, 11, 27, 11, 0);

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000000165',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  test(
    "Given the server's typed resume, "
    "when Claude's user line for it is read, "
    "then it is Ruddr's resume, an information line saying Continue where you stopped.",
    () {
      final item =
          (claude.parse(claudePrompt(lineId, resumeNote, at)) as ItemEntry)
              .item;

      expect(
        (item.kind, item.text, item.ruddrResume),
        (ChatItemKind.notice, 'Continue where you stopped.', true),
      );
    },
  );

  test(
    "Given the server's typed resume, "
    "when Codex's line for it is read, "
    "then it is Ruddr's resume, the same information line.",
    () {
      final item = (codex.parse(codexLine(resumeNote)) as ItemEntry).item;

      expect(
        (item.kind, item.text, item.ruddrResume),
        (ChatItemKind.notice, 'Continue where you stopped.', true),
      );
    },
  );

  test(
    "Given the server's typed resume of a restart that ended your commands, "
    "when Claude's user line for it is read, "
    "then it is Ruddr's resume, an information line saying what the restart ended (S452).",
    () {
      const line =
          'WSL restarted at 22:17, ending the command you had running, `sleep '
          '300`: look at what it had done before you run it again, and go on '
          'from there.';
      final item =
          (claude.parse(claudePrompt(lineId, resumeNoteOf(line), at))
                  as ItemEntry)
              .item;

      expect(
        (item.kind, item.text, item.ruddrResume),
        (ChatItemKind.notice, line, true),
      );
    },
  );

  test(
    "Given the server's typed resume of a restart that ended your commands, "
    "when Codex's line for it is read, "
    "then it is Ruddr's resume, the same information line (S452).",
    () {
      const line =
          'WSL restarted at 22:17, ending the command you had running, `sleep '
          '300`: look at what it had done before you run it again, and go on '
          'from there.';
      final item =
          (codex.parse(codexLine(resumeNoteOf(line))) as ItemEntry).item;

      expect(
        (item.kind, item.text, item.ruddrResume),
        (ChatItemKind.notice, line, true),
      );
    },
  );

  test(
    'Given a message of yours that says Continue where you stopped., with no ruddr-resume note around it, '
    "when Claude's user line for it is read, "
    "then it stays yours, with no resume's label.",
    () {
      final item =
          (claude.parse(
                    claudePrompt(lineId, 'Continue where you stopped.', at),
                  )
                  as ItemEntry)
              .item;

      expect(
        (item.kind, item.text, item.ruddrResume),
        (ChatItemKind.userText, 'Continue where you stopped.', null),
      );
    },
  );

  test(
    'Given your Check the Projects view. at 10:00, its turn cut short at its first call, then at 15:00 Ruddr\'s resume and 128 calls whose output fills pages, then Claude\'s report The Projects view passes., '
    'when the newest page of the transcript and its lead are read, '
    'then the report is on it, in your turn.',
    () async {
      final scratch = await Directory.systemTemp.createTemp('resume-page-');
      addTearDown(() => scratch.delete(recursive: true));
      final asked = DateTime.utc(2026, 11, 27, 10);
      final resumed = asked.add(const Duration(hours: 5));
      final output = jsonEncode(
        List.filled(560, '00:01 +71: project view test passed\n').join(),
      );
      final transcript = File('${scratch.path}/session.jsonl');
      await transcript.writeAsString(
        '${[
          claudePrompt('prompt', 'Check the Projects view.', asked),
          claudeBashCall('failed', 'toolu_failed', 'flutter test', asked),
          claudePrompt('resume', resumeNote, resumed),
          for (var i = 0; i < 128; i++) ...[
            claudeBashCall(
              'call-$i',
              'toolu_check$i',
              'flutter test --reporter expanded',
              resumed.add(Duration(seconds: i + 1)),
            ),
            claudeCallResult(
              'result-$i',
              'toolu_check$i',
              resumed.add(Duration(seconds: i + 1)),
            ).replaceFirst(
              '(Bash completed with no output)',
              output.substring(1, output.length - 1),
            ),
          ],
          claudeReply(
            'report',
            'The Projects view passes.',
            resumed.add(const Duration(minutes: 3)),
            tokens: 20000,
          ),
        ].join('\n')}\n',
      );
      const pager = TranscriptPager(adapter: ClaudeAdapter());
      final files = [TranscriptFile(key: 'session', path: transcript.path)];

      final newest = await pager.page(files);
      final reader = LeadReader(newest.items, createdAt: asked);
      ChatPageLead? lead;
      final read = await pager.readOn(files, newest.before!, (older) {
        for (final item in older.reversed) {
          if ((lead = reader.take(item)) != null) return true;
        }
        return false;
      });
      if (read == ReadOn.atStart) lead ??= reader.atStart();

      expect(
        (
          newest.items
              .lastWhere((item) => item.kind == ChatItemKind.assistantText)
              .text,
          lead?.yours,
        ),
        ('The Projects view passes.', true),
      );
    },
  );
}
