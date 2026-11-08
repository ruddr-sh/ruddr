import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// Claude Code 2.1.319 records a message over about 800 characters as a
/// paste, `<pasted_content id="…">` around it after a blank line (SPEC §9.4,
/// the from-agents probe in fixtures/README.md): the chat reads the text
/// inside, as it was sent, wherever the message comes.
void main() {
  const adapter = ClaudeAdapter();

  /// [text] as Claude records a long paste of it.
  String pasted(String text) =>
      '\n\n<pasted_content id="7a1c">\n$text\n</pasted_content id="7a1c">\n';

  test(
    'Given a long message of yours that Claude recorded as a paste, '
    'when its line is read, '
    'then it is yours, with the text as you sent it.',
    () {
      final words = List.filled(200, 'tide').join(' ');
      final entry = adapter.parse(
        jsonEncode({
          'type': 'user',
          'uuid': '6c1f0a52-0000-4000-8000-000000000002',
          'timestamp': '2026-11-07T21:40:00.000Z',
          'message': {'content': pasted('Summarise this: $words')},
        }),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.userText, 'Summarise this: $words'),
      );
    },
  );

  test(
    'Given a long message of yours that Claude queued as a paste, '
    'when its enqueue is read, '
    'then the queue holds the text as you sent it.',
    () {
      final words = List.filled(200, 'tide').join(' ');
      final entry = adapter.parse(
        jsonEncode({
          'type': 'queue-operation',
          'operation': 'enqueue',
          'timestamp': '2026-11-07T21:40:01.000Z',
          'content': pasted('Also check this: $words'),
        }),
      );

      expect(
        ((entry as Enqueued).text, entry.fromAgent),
        ('Also check this: $words', false),
      );
    },
  );

  test(
    'Given a long message of yours that the agent read mid-turn as a paste, '
    'when its attachment is read, '
    'then it is yours, with the text as you sent it.',
    () {
      final words = List.filled(200, 'tide').join(' ');
      final entry = adapter.parse(
        jsonEncode({
          'type': 'attachment',
          'uuid': '6c1f0a52-0000-4000-8000-000000000003',
          'timestamp': '2026-11-07T21:40:02.000Z',
          'attachment': {
            'type': 'queued_command',
            'commandMode': 'prompt',
            'delivery_id': '6c1f0a52-0000-4000-8000-000000000004',
            'prompt': pasted('Also check this: $words'),
          },
        }),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.kind, item.id, item.text),
        (
          ChatItemKind.userText,
          '6c1f0a52-0000-4000-8000-000000000004',
          'Also check this: $words',
        ),
      );
    },
  );

  test(
    'Given your Claude message has a pasted text block and an image, '
    'when its line is read, '
    'then the paste tags leave and the image remains.',
    () {
      final line = jsonEncode({
        'type': 'user',
        'uuid': 'text-and-image',
        'message': {
          'content': [
            {'type': 'text', 'text': pasted('Explain the diagram.')},
            {'type': 'image'},
          ],
        },
      });

      final item = (adapter.parse(line) as ItemEntry).item;

      expect(
        (item.kind, item.text),
        (ChatItemKind.userText, 'Explain the diagram.\n[image]'),
      );
    },
  );

  test(
    'Given Claude records an agent message as a pasted text block, '
    'when its line is read, '
    'then it names the sender and keeps only the sent text.',
    () {
      final line = jsonEncode({
        'type': 'user',
        'uuid': 'pasted-agent-block',
        'message': {
          'content': [
            {
              'type': 'text',
              'text': pasted('<hc from="t7 review">Ready.</hc>'),
            },
          ],
        },
      });

      final item = (adapter.parse(line) as ItemEntry).item;

      expect(
        (item.kind, item.text, item.fromTerminal, item.fromName),
        (ChatItemKind.fromAgent, 'Ready.', 't7', 'review'),
      );
    },
  );

  test(
    'Given your Claude message contains paste tags with different ids, '
    'when its line is read, '
    'then the whole message stays as written.',
    () {
      const text =
          '\n\n<pasted_content id="one">\n'
          'Explain these tags.\n</pasted_content id="two">\n';
      final line = jsonEncode({
        'type': 'user',
        'uuid': 'different-paste-ids',
        'message': {'content': text},
      });

      final item = (adapter.parse(line) as ItemEntry).item;

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given your Claude message continues after a complete paste record, '
    'when its line is read, '
    'then none of your text is removed.',
    () {
      final text = '${pasted('Explain these tags.')}Why are they here?';
      final line = jsonEncode({
        'type': 'user',
        'uuid': 'after-paste',
        'message': {'content': text},
      });

      final item = (adapter.parse(line) as ItemEntry).item;

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours that only mentions a paste record, '
    'when its line is read, '
    'then it stays as written.',
    () {
      const text = 'Why does <pasted_content id="7a1c"> show up in my notes?';
      final entry = adapter.parse(
        jsonEncode({
          'type': 'user',
          'uuid': '6c1f0a52-0000-4000-8000-000000000005',
          'timestamp': '2026-11-07T21:40:03.000Z',
          'message': {'content': text},
        }),
      );

      expect((entry as ItemEntry).item.text, text);
    },
  );
}
