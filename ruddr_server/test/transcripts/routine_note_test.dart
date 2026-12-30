import 'dart:convert';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/answered.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudeImagePrompt, claudePrompt;

/// A run of a routine, typed in as one `<ruddr-routine>` message (S682;
/// routines.md, *A run*), reads the same from each agent's transcript: its
/// own line, never your message, which opens a turn whose words are for
/// you.
void main() {
  final at = DateTime.utc(2026, 12, 27, 10);

  /// The run each agent below records.
  const typed =
      '<ruddr-routine name="The week\'s posts">\n'
      'Write the week\'s posts.\n'
      '\n'
      'Open a decision with them.\n'
      '</ruddr-routine>';

  /// What the line of a run draws: its kind, its routine's name, its text
  /// and when it was due.
  Object drawnOf(TranscriptEntry entry) {
    final item = (entry as ItemEntry).item;
    return (item.kind, item.routine?.name, item.text, item.routine?.dueAt);
  }

  const drawn = (
    ChatItemKind.routineRun,
    'The week\'s posts',
    'Write the week\'s posts.\n\nOpen a decision with them.',
    null,
  );

  test(
    'Given the instructions of "The week\'s posts", in two paragraphs, '
    'when its run on its time is written for its agent, '
    'then it is one block that names the routine and holds them whole.',
    () {
      final note = routineNote(
        name: 'The week\'s posts',
        instructions: 'Write the week\'s posts.\n\nOpen a decision with them.',
      );

      expect(note, typed);
    },
  );

  test(
    'Given a routine due on Sunday at 10:00 on a clock two hours ahead of UTC, '
    'when its run comes late, '
    'then it says when it was due on that clock, and reads back as that moment.',
    () {
      final note = routineNote(
        name: 'The week\'s posts',
        instructions: 'Write them.',
        due: DateTime.utc(2026, 12, 27, 8),
        offsetAt: (_) => const Duration(hours: 2),
      );

      expect(
        (note.split('\n').first, routineRunIn(note)?.dueAt),
        (
          '<ruddr-routine name="The week\'s posts" due="2026-12-27T10:00+02:00">',
          DateTime.utc(2026, 12, 27, 8),
        ),
      );
    },
  );

  test(
    'Given a late run that says why it doesn\'t start fresh, naming `echo "a" > b.txt` (S705), '
    'when its message is read, '
    'then its line is the run\'s, its instructions alone in it.',
    () {
      final item = messageItem(
        id: 'm1',
        at: at,
        text: routineNote(
          name: 'The numbers',
          instructions: 'Read the numbers.',
          due: DateTime.utc(2026, 12, 27, 8),
          notFresh: 'It would end `echo "a" > b.txt`.',
        ),
      );

      expect(
        (item.kind, item.routine?.name, item.text, item.routine?.dueAt),
        (
          ChatItemKind.routineRun,
          'The numbers',
          'Read the numbers.',
          DateTime.utc(2026, 12, 27, 8),
        ),
      );
    },
  );

  test(
    'Given a routine whose name holds quotes and an ampersand, '
    'when its run is written and read back, '
    'then its name is as it was.',
    () {
      final run = routineRunIn(
        routineNote(name: 'The "A & B" <draft>', instructions: 'Write it.'),
      );

      expect(run?.name, 'The "A & B" <draft>');
    },
  );

  test(
    'Given instructions that quote the routine\'s own closing tag, '
    'when its run is written and read back, '
    'then the block still holds them whole, the tag harmless.',
    () {
      final run = routineRunIn(
        routineNote(
          name: 'The tags',
          instructions: 'Say </ruddr-routine > never.\nThen end.',
        ),
      );

      expect(
        run?.instructions,
        'Say ‹/ruddr-routine › never.\nThen end.',
      );
    },
  );

  test(
    'Given words of yours after a run\'s block in one message, '
    'when the message is read, '
    'then it is yours, as written.',
    () {
      final item = messageItem(id: 'm1', at: at, text: '$typed\nAnd Friday?');

      expect(
        (item.kind, item.text),
        (ChatItemKind.userText, '$typed\nAnd Friday?'),
      );
    },
  );

  test(
    'Given a run Claude took at its prompt, '
    'when its line is read, '
    'then it is the run\'s, with the routine\'s name and instructions.',
    () {
      final entry = const ClaudeAdapter().parse(
        claudePrompt('6c1f0a52-0000-4000-8000-000000000682', typed, at),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  test(
    'Given a run Claude took, its instructions naming an image by its path, '
    'when its line is read, the image attached, '
    'then it is the run\'s, with the routine\'s name and instructions (S918).',
    () {
      final entry = const ClaudeAdapter().parse(
        claudeImagePrompt('p1', '[Image #1]$typed', at, images: 1),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  test(
    'Given a run Claude took behind Ruddr\'s line on a changed skill, its instructions naming an image by its path, '
    'when its line is read, the image attached, '
    'then it is the run\'s, with the routine\'s name and instructions (S918).',
    () {
      final changed = typedNote([TaughtSkills.changedLine('ruddr')]);

      final entry = const ClaudeAdapter().parse(
        claudeImagePrompt('p1', '[Image #1]$changed\n$typed', at, images: 1),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  test(
    'Given a run typed into a Claude at work, its instructions naming an image by its path, '
    'when its enqueue is read, '
    'then it waits as Ruddr\'s, never as a message of yours (S918).',
    () {
      final entry = const ClaudeAdapter().parse(
        claudeEnqueue('[Image #1]$typed', at),
      );

      expect(
        entry,
        isA<Enqueued>()
            .having((it) => it.notice, 'whether it is Ruddr\'s', isTrue)
            .having((it) => it.yourWords, 'what shows as yours', isNull),
      );
    },
  );

  test(
    'Given a run Codex took, '
    'when its line is read, '
    'then it is the run\'s, with the routine\'s name and instructions.',
    () {
      final entry = const CodexAdapter().parse(
        jsonEncode({
          'timestamp': at.toIso8601String(),
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'UserMessage',
              'id': '01a1b7db-0000-7000-8000-000000000682',
              'content': [
                {'text': typed},
              ],
            },
          },
        }),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  test(
    'Given a run Grok took, '
    'when its line is read, '
    'then it is the run\'s, with the routine\'s name and instructions.',
    () {
      final entry = const GrokAdapter().parse(
        jsonEncode({
          'type': 'userText',
          'id': 'grok-682',
          'at': at.toIso8601String(),
          'text': typed,
        }),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  test(
    'Given a run Antigravity took, '
    'when its line is read, '
    'then it is the run\'s, with the routine\'s name and instructions.',
    () {
      final entry = const AntigravityAdapter().parse(
        jsonEncode({
          'type': 'USER_INPUT',
          'step_index': 0,
          'created_at': at.toIso8601String(),
          'content': '<USER_REQUEST>\n$typed\n</USER_REQUEST>',
        }),
      );

      expect(drawnOf(entry), drawn);
    },
  );

  group('Given a member\'s mail\'s turn, ended, then a run\'s,', () {
    late List<ChatItem> items;

    setUp(() {
      items = [
        messageItem(
          id: 'mail',
          at: at.subtract(const Duration(hours: 1)),
          text: '<hc from="t7" name="reviewer">S80 passed.</hc>',
        ),
        chatItem(
          id: 'noted',
          kind: ChatItemKind.assistantText,
          at: at.subtract(const Duration(minutes: 50)),
          text: 'Noted.',
        ),
        messageItem(id: 'run', at: at, text: typed),
        chatItem(
          id: 'call',
          kind: ChatItemKind.toolCall,
          at: at.add(const Duration(minutes: 1)),
          text: 'git log',
        ),
      ];
    });

    test(
      'when a page of history starts after the run\'s first call, '
      'then its lead says the turn is yours.',
      () {
        final reader = LeadReader(const []);
        ChatPageLead? lead;
        for (final item in items.reversed) {
          lead ??= reader.take(item);
        }

        expect(lead?.yours, isTrue);
      },
    );

    test(
      'when the thread folds them and the words that end the run\'s turn, '
      'then the mail\'s words are a run\'s line, the run stands alone and its words are a bubble.',
      () {
        final fold = ThreadFold();
        final steps = [
          for (final item in [
            ...items,
            chatItem(
              id: 'ready',
              kind: ChatItemKind.assistantText,
              at: at.add(const Duration(minutes: 15)),
              text: 'The week\'s posts are ready to read.',
            ),
          ])
            fold.take(item),
        ];

        expect(steps, [
          FoldStep.run,
          FoldStep.joinsRun,
          FoldStep.alone,
          FoldStep.run,
          FoldStep.bubble,
        ]);
      },
    );

    test(
      'when the run\'s turn ends with its agent\'s words, '
      'then it answered no message of yours, so it brings no news.',
      () {
        final answers = TurnAnswers();
        for (final item in [
          items[2],
          chatItem(
            id: 'ready',
            kind: ChatItemKind.assistantText,
            at: at.add(const Duration(minutes: 15)),
            text: 'The week\'s posts are ready to read.',
          ),
        ]) {
          answers.take(item);
        }

        expect(answers.end(), isFalse);
      },
    );
  });
}
