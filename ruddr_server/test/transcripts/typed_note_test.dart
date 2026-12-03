import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show turnStartOf, typedNote;
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePrompt;
import 'support/fixtures.dart';

/// The server types your notes and answers into an agent no watch of whose
/// waits for them as one message, `<ruddr-watch>`, the lines a watch
/// prints, then `</ruddr-watch>` (SPEC §25; decisions.md): a message that
/// is one whole such block draws no bubble of yours and no item, since the
/// decision's lines in the chat stand for it, but its line holds it, which
/// proves the turn ask that typed it (S296). Text that only quotes one
/// stays yours.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const typed =
      '<ruddr-watch>\n'
      'shell/p1 note n1 on A · “Too small”\n'
      'shell/p1 answer n2: A · “Docked.”\n'
      '</ruddr-watch>';
  const lineId = '6c1f0a52-0000-4000-8000-000000000021';
  final at = DateTime.utc(2026, 11, 9, 14, 30);

  /// Claude's line where the agent read [text] mid-turn, delivered as
  /// [deliveryId].
  String queuedPrompt(String deliveryId, String text) => jsonEncode({
    'type': 'attachment',
    'uuid': '6c1f0a52-0000-4000-8000-000000000022',
    'timestamp': at.toIso8601String(),
    'attachment': {
      'type': 'queued_command',
      'commandMode': 'prompt',
      'delivery_id': deliveryId,
      'prompt': text,
    },
  });

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000000021',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  test(
    'Given the server\'s typed note of a note and an answer on shell/p1, '
    'when Claude\'s user line for it is read, '
    'then it draws nothing.',
    () {
      final entry = claude.parse(claudePrompt(lineId, typed, at));

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given the server\'s typed note in a text block of Claude\'s user line, '
    'when the line is read, '
    'then it draws nothing.',
    () {
      final entry = claude.parse(
        jsonEncode({
          'type': 'user',
          'uuid': lineId,
          'timestamp': at.toIso8601String(),
          'message': {
            'content': [
              {'type': 'text', 'text': typed},
            ],
          },
        }),
      );

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given the server\'s typed note that Claude recorded as a paste, as it records hc\'s sends, '
    'when its user line is read, '
    'then it draws nothing.',
    () {
      const pasted =
          '\n\n<pasted_content id="7a1e">\n'
          '$typed\n'
          '</pasted_content id="7a1e">\n';

      final entry = claude.parse(claudePrompt(lineId, pasted, at));

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given S294\'s probe of Claude 2.1.334, where hc typed the server\'s watch of two lines and Claude marked it as a paste, '
    'when its user line is read, '
    'then it starts a turn at 21:39:45.999 and draws nothing.',
    () {
      final line = fixtureLines('claude/pasted_watches.jsonl').singleWhere(
        (line) =>
            line.contains('"type":"user"') && line.contains('word: gamma.'),
      );

      final entry = claude.parse(line);

      expect(
        entry,
        isA<Skipped>().having(
          turnStartOf,
          'its turn\'s start',
          DateTime.utc(2026, 12, 1, 21, 39, 45, 999),
        ),
      );
    },
  );

  test(
    'Given the server\'s typed note that the agent read mid-turn, '
    'when the queued command where it read it is read, '
    'then it draws nothing.',
    () {
      final entry = claude.parse(
        queuedPrompt('6c1f0a52-0000-4000-8000-000000000023', typed),
      );

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given the server\'s typed note that came mid-turn, '
    'when its enqueue is read, '
    'then it isn\'t yours, so it never shows queued.',
    () {
      final entry = claude.parse(claudeEnqueue(typed, at));

      expect((entry as Enqueued).yours, isFalse);
    },
  );

  test(
    'Given the server\'s typed note of a member\'s question that quotes hc\'s `<hc from="t7 review">` and `</hc>`, '
    'when Claude\'s user line for it is read, '
    'then it draws nothing.',
    () {
      final quoting = typedNote([
        'unit S79 question from server-implementer · ruddr unit answer S79',
        'Does `<hc from="t7 review">` end at `</hc>`?',
      ]);

      final entry = claude.parse(claudePrompt(lineId, quoting, at));

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given the server\'s typed note in a Codex chat, '
    'when Codex\'s line for the message is read, '
    'then it draws nothing.',
    () {
      final entry = codex.parse(codexLine(typed));

      expect(entry, isA<Skipped>());
    },
  );

  test(
    'Given the server\'s typed note in a Codex chat, '
    'when Codex\'s line for the message is read, '
    'then its line holds the note as sent, and when it went in: what proves the turn ask that typed it (S296).',
    () {
      final entry = codex.parse(codexLine(typed));

      expect(noteLineOf(entry), (text: typed, at: at));
    },
  );

  test(
    'Given the server\'s typed note, '
    'when Claude\'s user line for it is read, '
    'then its line holds the note as sent, and when it went in: what proves the turn ask that typed it (S296).',
    () {
      final entry = claude.parse(claudePrompt(lineId, typed, at));

      expect(noteLineOf(entry), (text: typed, at: at));
    },
  );

  test(
    'Given the server\'s typed note that the agent read mid-turn, '
    'when the queued command where it read it is read, '
    'then its line holds the note as sent, and when, but starts no turn and takes nothing out of the queue, which its `remove` did (S296).',
    () {
      final entry = claude.parse(
        queuedPrompt('6c1f0a52-0000-4000-8000-000000000024', typed),
      );

      expect(
        (noteLineOf(entry), turnStartOf(entry), sentAsOf(entry)),
        ((text: typed, at: at), null, null),
      );
    },
  );

  test(
    'Given a message of yours that quotes a typed note and goes on after it, '
    'when Claude\'s user line for it is read, '
    'then it draws your words after the note alone, as Claude\'s box joins them (L103).',
    () {
      const text = '$typed\nWhy did this come in?';

      final entry = claude.parse(claudePrompt(lineId, text, at));

      expect(
        (
          (entry as ItemEntry).item.kind,
          entry.item.text,
          entry.after.isEmpty,
        ),
        (ChatItemKind.userText, 'Why did this come in?', true),
      );
    },
  );

  test(
    'Given a message of yours with your words between two typed notes, '
    'when Codex\'s line for the message is read, '
    'then it stays yours, as written.',
    () {
      const text = '$typed\nand later\n$typed';

      final entry = codex.parse(codexLine(text));

      expect(
        ((entry as ItemEntry).item.kind, entry.item.text),
        (ChatItemKind.userText, text),
      );
    },
  );

  test(
    'Given a message of yours that quotes a typed note and goes on after it, '
    'when its enqueue is read, '
    'then it is yours, so it shows queued.',
    () {
      final entry = claude.parse(
        claudeEnqueue('$typed\nWhy did this come in?', at),
      );

      expect((entry as Enqueued).yours, isTrue);
    },
  );
}
