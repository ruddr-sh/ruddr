import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;

/// The note a chat's move to another agent puts ahead of the message that
/// moved it is the server's, never yours (S650; design page 112,
/// `#gets-a`): the message reads, for every agent, as it would have alone,
/// yours, another agent's or the server's own; a message of yours that
/// only starts with the note's words reads as you wrote it.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const lineId = '6c1f0a52-0000-4000-8000-000000006501';
  final at = DateTime.utc(2026, 12, 23, 14, 31);
  const note =
      'You take this chat over from Claude (Opus, high), which had it since '
      '21:40 on 22 December. The folder, the branch and the person you work '
      'for are the same.\n'
      '\n'
      'Claude\'s own transcript, with every command\'s output:\n'
      '  /srv/atlas/.claude/projects/atlas/8c1e2f.jsonl  5 MB\n'
      'Search it for what was said and done. Never write in it.\n'
      '\n'
      'The files as they stand are right where the two differ. Only the '
      'message below asks something of you.\n'
      '\n';

  /// The item [entry] draws.
  ChatItem itemOf(TranscriptEntry entry) => (entry as ItemEntry).item;

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000006501',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  test(
    'Given your message "Look again." with the note of a move ahead of it, '
    'when Claude\'s line of it is read, '
    'then it is yours, its words alone.',
    () {
      final item = itemOf(
        claude.parse(claudePrompt(lineId, '${note}Look again.', at)),
      );

      expect([item.kind, item.text], [ChatItemKind.userText, 'Look again.']);
    },
  );

  test(
    'Given your message "Look again." with the note of a move ahead of it, '
    'when Codex\'s line of it is read, '
    'then it is yours, its words alone.',
    () {
      final item = itemOf(codex.parse(codexLine('${note}Look again.')));

      expect([item.kind, item.text], [ChatItemKind.userText, 'Look again.']);
    },
  );

  test(
    'Given another agent\'s mail "The first release is cut." in hc\'s wrapper, the note of a move inside it ahead of its words, '
    'when Claude\'s line of it is read, '
    'then it is that agent\'s message, its words alone.',
    () {
      final item = itemOf(
        claude.parse(
          claudePrompt(
            lineId,
            '<hc from="t7 coordinator">${note}The first release is cut.</hc>',
            at,
          ),
        ),
      );

      expect(
        [item.kind, item.fromTerminal, item.text],
        [ChatItemKind.fromAgent, 't7', 'The first release is cut.'],
      );
    },
  );

  test(
    'Given the server\'s typed note of your answer with the note of a move ahead of it, '
    'when Claude\'s line of it is read, '
    'then it draws nothing, as the typed note alone draws nothing.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '$note${typedNote(['Your answer on d12: A.'])}',
          at,
        ),
      );

      final item = (entry as ItemEntry).item;
      expect([item.kind, item.text], [ChatItemKind.quietStart, null]);
    },
  );

  test(
    'Given your message that starts with the note\'s first words, with none of its last line, '
    'when Claude\'s line of it is read, '
    'then it is yours as you wrote it.',
    () {
      const text = 'You take this chat over from me now: read the plan first.';
      final item = itemOf(claude.parse(claudePrompt(lineId, text, at)));

      expect([item.kind, item.text], [ChatItemKind.userText, text]);
    },
  );
}
