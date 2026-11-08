import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// Claude Code 2.1.319 records a long paste between paste marks,
/// `<pasted_content id="…">` and its closing tag, with a blank line before
/// them (SPEC §9.4, the probes in fixtures/README.md): the chat reads the
/// text inside, as it was sent, wherever the message comes.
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
    'Given your words around a paste of hc\'s whole wrapper, '
    'when Claude\'s line for them is read, '
    'then they stay yours, with the pasted wrapper in place of the marks.',
    () {
      final line = jsonEncode({
        'type': 'user',
        'uuid': 'words-around-a-pasted-wrapper',
        'message': {
          'content':
              'Forwarding: \n\n<pasted_content id="7a1c">\n'
              '<hc from="t7 review">Two bugs in x.rs</hc>\n'
              '</pasted_content id="7a1c">\n\n Please check.',
        },
      });

      final item = (adapter.parse(line) as ItemEntry).item;

      expect(
        (item.kind, item.fromTerminal, item.text),
        (
          ChatItemKind.userText,
          null,
          'Forwarding: <hc from="t7 review">Two bugs in x.rs</hc> Please check.',
        ),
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
