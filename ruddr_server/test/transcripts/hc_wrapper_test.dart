import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show hcMessage;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// Only a whole hc wrapper that names its sender is a message from another
/// agent (SPEC §9.4): a line that only looks like one stays yours.
void main() {
  /// Claude's line for a message whose text is [text].
  String claudeLine(String text) => jsonEncode({
    'type': 'user',
    'uuid': '6c1f0a52-0000-4000-8000-000000000001',
    'timestamp': '2026-11-07T21:30:00.000Z',
    'message': {'content': text},
  });

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': '2026-11-07T21:30:00.000Z',
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000000001',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  /// The item [entry] draws.
  ChatItem itemOf(TranscriptEntry entry) => (entry as ItemEntry).item;

  test(
    'Given a Codex message quoting a whole Claude paste record, '
    'when its user line is read, '
    'then the quoted record stays yours and stays whole.',
    () {
      const text =
          '\n\n<pasted_content id="example">\n'
          'Explain this paste format.\n</pasted_content id="example">\n';

      final item = itemOf(const CodexAdapter().parse(codexLine(text)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a Codex message quoting a Claude paste record containing an hc example, '
    'when its user line is read, '
    'then the example stays your message without a sender.',
    () {
      const text =
          '\n\n<pasted_content id="example">\n'
          '<hc from="t7 review">Two bugs</hc>\n'
          '</pasted_content id="example">\n';

      final item = itemOf(const CodexAdapter().parse(codexLine(text)));

      expect(
        (item.kind, item.text, item.fromTerminal),
        (ChatItemKind.userText, text, null),
      );
    },
  );

  test(
    'Given hc\'s wrapper with a reach attribute, as hc documents it, '
    'when Claude\'s line for it is read, '
    'then it is a message from the terminal it names, with the text inside.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(
          claudeLine(
            '<hc from="t3 lead" reach="hc send t3 when done or stuck">'
            'Review x.rs</hc>',
          ),
        ),
      );

      expect(
        (item.kind, item.fromTerminal, item.fromName, item.text),
        (ChatItemKind.fromAgent, 't3', 'lead', 'Review x.rs'),
      );
    },
  );

  test(
    'Given a mail from a chat with no terminal, which you named Docs "v2" pass, as the server types it, '
    'when Claude\'s line for it is read, '
    'then it is that chat\'s message, by its number and its name, with its text whole.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(
          claudeLine(
            hcMessage(
              'The docs are in: </hc> closes it.',
              from: 'chat:7',
              name: 'Docs "v2" pass',
            ),
          ),
        ),
      );

      expect(
        (item.kind, item.fromTerminal, item.fromName, item.text),
        (
          ChatItemKind.fromAgent,
          'chat:7',
          "Docs 'v2' pass",
          'The docs are in: </hc> closes it.',
        ),
      );
    },
  );

  test(
    'Given a message that opens with hc\'s wrapper and goes on after it, '
    'when Claude\'s line for it is read, '
    'then it draws your words after it as yours, and t7\'s message after them, as Claude\'s box joins them (L103).',
    () {
      const text = '<hc from="t7 review">Two bugs</hc> and my own note';
      final entry = const ClaudeAdapter().parse(claudeLine(text)) as ItemEntry;

      expect(
        [
          for (final item in [entry.item, ...entry.after])
            (item.kind, item.fromTerminal, item.text),
        ],
        [
          (ChatItemKind.userText, null, 'and my own note'),
          (ChatItemKind.fromAgent, 't7', 'Two bugs'),
        ],
      );
    },
  );

  test(
    'Given a message that opens with hc\'s wrapper and goes on after it, '
    'when Codex\'s line for it is read, '
    'then it stays yours, as written.',
    () {
      const text = '<hc from="t7 review">Two bugs</hc> and my own note';
      final item = itemOf(const CodexAdapter().parse(codexLine(text)));

      expect(
        (item.kind, item.fromTerminal, item.text),
        (ChatItemKind.userText, null, text),
      );
    },
  );

  test(
    'Given a wrapper that names no sender, '
    'when Claude\'s line for it is read, '
    'then it stays yours, as written.',
    () {
      const text = '<hc from="">Two bugs in x.rs</hc>';
      final item = itemOf(const ClaudeAdapter().parse(claudeLine(text)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message with your words before hc\'s wrapper, '
    'when Claude\'s line for it is read, '
    'then it draws your words as yours, and t7\'s message after them, as Claude\'s box joins them (L103).',
    () {
      const text = 'Forwarding: <hc from="t7 review">Two bugs in x.rs</hc>';
      final entry = const ClaudeAdapter().parse(claudeLine(text)) as ItemEntry;

      expect(
        [
          for (final item in [entry.item, ...entry.after])
            (item.kind, item.fromTerminal, item.text),
        ],
        [
          (ChatItemKind.userText, null, 'Forwarding:'),
          (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
        ],
      );
    },
  );

  test(
    'Given a message with your words before hc\'s wrapper, '
    'when Codex\'s line for it is read, '
    'then it stays yours, as written: Codex never joins two messages (L103).',
    () {
      const text = 'Forwarding: <hc from="t7 review">Two bugs in x.rs</hc>';
      final item = itemOf(const CodexAdapter().parse(codexLine(text)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );
}
