import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;

/// The server types the skills a Codex agent's session lacks into it as one
/// message, `<ruddr-skills>`, the skills' text, then `</ruddr-skills>`
/// (S45): a message that is one whole such block reads as an information
/// line saying so, never as your bubble. A message sent after one, in the
/// same message, is owed_ahead_test's (S782); text that only quotes one stays
/// yours.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const typed =
      '<ruddr-skills>\n'
      '## ruddr: Run your team through Ruddr.\n'
      '\n'
      'Use `ruddr agent ls`.\n'
      '</ruddr-skills>';
  const lineId = '6c1f0a52-0000-4000-8000-000000000045';
  final at = DateTime.utc(2026, 11, 9, 22, 30);

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000000045',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  test(
    'Given the server\'s typed skills, '
    'when Codex\'s line for them is read, '
    'then it is an information line saying Ruddr\'s skills were taught.',
    () {
      final item = (codex.parse(codexLine(typed)) as ItemEntry).item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.notice, 'Ruddr\'s skills, taught at its relaunch'),
      );
    },
  );

  test(
    'Given the server\'s typed skills, '
    'when Claude\'s user line for them is read, '
    'then it is the same information line.',
    () {
      final item =
          (claude.parse(claudePrompt(lineId, typed, at)) as ItemEntry).item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.notice, 'Ruddr\'s skills, taught at its relaunch'),
      );
    },
  );

  test(
    'Given a message of yours that quotes a ruddr-skills block after its first words, '
    'when Codex\'s line for it is read, '
    'then it stays yours, as written.',
    () {
      final item =
          (codex.parse(codexLine('What do they say?\n$typed')) as ItemEntry)
              .item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.userText, 'What do they say?\n$typed'),
      );
    },
  );
}
