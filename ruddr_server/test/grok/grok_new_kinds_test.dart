import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:test/test.dart';

import 'support/grok_kit.dart';

/// A step or a turn of a kind that Grok's reader knows none of, as a new Grok
/// may write in its store, is given as a line of its name alone (S848), which
/// the server's log then tells; a command you ran in its own shell is left out
/// on purpose.
void main() {
  test(
    'Given each session its kit holds as Grok\'s own store has it, '
    'when the reader reads it, '
    'then it gives no line of a kind it doesn\'t know.',
    () async {
      final node = grokNode();
      final unread = <Object?>[];
      final kinds = <Object?>{};
      for (final (phase, id) in [
        ('background', '4e1ea49c-4373-483e-bef7-ff6a089c8101'),
        ('goal', 'fbcd94d2-8b1d-4b5e-b818-06c8f9694417'),
        ('image', '8cd064c0-d6b0-4345-8351-548bfd753347'),
        ('loop', 'ddc31157-a3ea-4e8c-a28c-c454a3dcb173'),
        ('loop-again', '21d1d55d-8cda-4d21-9dff-3acd32ffbcce'),
        ('notices', '2c217070-d26e-4b03-8120-0cc0de1d631e'),
        ('notices-failed', '22204711-a17f-4c8c-a9fb-0784e4abd253'),
        ('permission', 'fdb6f2b8-829e-4e79-9d2d-071100b11cbe'),
        ('wake-again', 'b1f73918-fc3a-414e-952b-b607409f7d8d'),
      ]) {
        final reader = GrokReader(
          node: node,
          sessions: await sessionsAt(phase, id),
        );
        for (final line in await reader.read(id)) {
          kinds.add(line['type']);
          if (line['type'] == 'unread') unread.add(line);
        }
      }

      expect(
        [
          unread,
          kinds.containsAll(['userText', 'toolCall']),
        ],
        [<Object?>[], true],
      );
    },
  );

  test(
    'Given a turn with a step whose kind is a path of yours, '
    'when the reader makes its lines, '
    'then the step\'s line holds none of the path.',
    () async {
      final lines = await grokLinesOfTurns([
        {
          'agentConversationTurn': {
            'userMessage': {'text': 'Look around.', 'messageId': 'm1'},
            'steps': [
              {'/work/atlas/private.json': <String, Object?>{}},
            ],
          },
        },
      ]);

      expect(lines.last, {
        'type': 'unread',
        'id': 'm1:0',
        'reader': 'turn step',
        'name': '',
      });
    },
  );

  test(
    'Given a turn whose steps are its words, one of the new kind "sideNote" and its words again, '
    'when the reader makes its lines, '
    'then the new step is a line of its kind\'s name, with nothing it holds, between the words.',
    () async {
      final lines = await grokLinesOfTurns([
        {
          'agentConversationTurn': {
            'userMessage': {'text': 'Look around.', 'messageId': 'm1'},
            'steps': [
              {
                'assistantMessage': {'text': 'First.'},
              },
              {
                'sideNote': {'text': 'Between us.'},
              },
              {
                'assistantMessage': {'text': 'Second.'},
              },
            ],
          },
        },
      ]);

      expect(
        [
          for (final line in lines.skip(1))
            [line['type'], line['text'], line['reader'], line['name']],
        ],
        [
          ['assistantText', 'First.', null, null],
          ['unread', null, 'turn step', 'sideNote'],
          ['assistantText', 'Second.', null, null],
        ],
      );
    },
  );

  test(
    'Given a command you ran in Grok\'s own shell, then a turn of the new kind "voiceConversationTurn", '
    'when the reader makes its lines, '
    'then they hold the new turn\'s name alone.',
    () async {
      final lines = await grokLinesOfTurns([
        {
          'shellConversationTurn': {
            'shellCommand': {'command': 'ls'},
          },
        },
        {
          'voiceConversationTurn': {'words': 'Between us.'},
        },
      ]);

      expect(lines, [
        {
          'type': 'unread',
          'id': 'turn-1',
          'reader': 'turn',
          'name': 'voiceConversationTurn',
        },
      ]);
    },
  );
}
