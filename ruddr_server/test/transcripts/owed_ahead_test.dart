import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/sent_form.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudeImagePrompt, claudePrompt, codexPrompt;
import '../grok/support/grok_lines.dart' show grokUser;

/// What Ruddr had for an agent, which goes ahead of its next work in the same
/// message (S782; startup.md, *The agents after a restart*): that message
/// reads as its sender wrote it, theirs alone, and Ruddr's text as the line
/// it always drew.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const grok = GrokAdapter();
  final at = DateTime.utc(2026, 12, 25, 17);
  const skills = '<ruddr-skills>\n## ruddr: Run your team.\n</ruddr-skills>';
  const role = '<ruddr-role>\nYou implement the task.\n</ruddr-role>\n$skills';
  const changed =
      '<ruddr-watch>\n'
      'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
      'load it again with the Skill tool.\n'
      '</ruddr-watch>';

  /// The lines [entry] draws, each one's kind and words, in their order.
  List<(ChatItemKind, String?)> drawnIn(TranscriptEntry entry) =>
      switch (entry) {
        ItemEntry(:final item, :final after) => [
          for (final it in [item, ...after]) (it.kind, it.text),
        ],
        _ => const [],
      };

  test(
    'Given your "Look at the parser." with the line of a skill that changed ahead of it, '
    'when Claude\'s line of it is read, '
    'then it draws your words alone.',
    () {
      final entry = claude.parse(
        claudePrompt('u1', '$changed\nLook at the parser.', at),
      );

      expect(drawnIn(entry), [
        (ChatItemKind.userText, 'Look at the parser.'),
      ]);
    },
  );

  test(
    'Given your "Look at the parser." with Codex\'s skills ahead of it, '
    'when Codex\'s line of it is read, '
    'then it draws your words alone, then Ruddr\'s line of the skills.',
    () {
      final entry = codex.parse(
        codexPrompt('u1', '$skills\nLook at the parser.', at),
      );

      expect(drawnIn(entry), [
        (ChatItemKind.userText, 'Look at the parser.'),
        (ChatItemKind.notice, 'Ruddr\'s skills, taught at its relaunch'),
      ]);
    },
  );

  test(
    'Given another agent\'s "The release is cut." with Grok\'s role and skills ahead of it, '
    'when Grok\'s line of it is read, '
    'then it draws that agent\'s words alone first.',
    () {
      final entry = grok.parse(
        grokUser(
          's782',
          1,
          '$role\n<hc from="t7 coordinator">The release is cut.</hc>',
          at,
        ),
      );

      expect(drawnIn(entry).first, (
        ChatItemKind.fromAgent,
        'The release is cut.',
      ));
    },
  );

  group(
    'Given your blue.png with no words, typed into Claude with the line of a skill that changed ahead of it,',
    () {
      const recorded = '[Image #1] $changed';

      test(
        'when Claude\'s line of it is read, '
        'then it draws your image, known as it was typed.',
        () {
          final entry = claude.parse(
            claudeImagePrompt('u1', recorded, at, images: 1),
          );

          expect(
            [
              ...drawnIn(entry),
              switch (entry) {
                ItemEntry(:final item) => takenWords(item),
                _ => null,
              },
            ],
            [
              (ChatItemKind.userText, '[image]'),
              typedWords('$changed\n', images: 1),
            ],
          );
        },
      );

      test(
        'when Claude queues it, '
        'then it shows as yours.',
        () {
          final entry = claude.parse(claudeEnqueue(recorded, at)) as Enqueued;

          expect(
            [entry.yourWords, entry.typedNote, entry.notice],
            ['[Image #1] ', false, false],
          );
        },
      );
    },
  );

  test(
    'Given your blue.png with no words, typed into Codex with its skills ahead of it, '
    'when Codex\'s line of it is read, '
    'then it draws your image, known as it was typed, then Ruddr\'s line of the skills.',
    () {
      final entry = codex.parse(
        jsonEncode({
          'timestamp': at.toIso8601String(),
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'UserMessage',
              'id': 'u1',
              'content': [
                {'type': 'text', 'text': '$skills\n[Image #1]'},
                {'type': 'local_image', 'path': '/images/blue.png'},
              ],
            },
          },
        }),
      );

      expect(
        [
          ...drawnIn(entry),
          switch (entry) {
            ItemEntry(:final item) => takenWords(item),
            _ => null,
          },
        ],
        [
          (ChatItemKind.userText, '[image]'),
          (ChatItemKind.notice, 'Ruddr\'s skills, taught at its relaunch'),
          typedWords('$skills\n', images: 1),
        ],
      );
    },
  );

  test(
    'Given the server\'s note of yours "Too small" on a page, with its image, typed into Claude with the line of a skill that changed ahead of it, '
    'when Claude\'s line of it is read, '
    'then it draws nothing: the image is the note\'s.',
    () {
      final note = typedNote(['P4 · n2 on #top: "Too small", with its image.']);
      final entry = claude.parse(
        claudeImagePrompt('u1', '[Image #1] $changed\n$note', at, images: 1),
      );

      expect(drawnIn(entry), [(ChatItemKind.quietStart, null)]);
    },
  );

  test(
    'Given the line of your wake with Codex\'s skills ahead of it, '
    'when Codex\'s line of it is read, '
    'then no bubble is drawn of it.',
    () {
      final entry = codex.parse(
        codexPrompt('u1', '$skills\n${typedNote(['It is 17:00.'])}', at),
      );

      expect(
        [for (final (kind, _) in drawnIn(entry)) kind],
        [ChatItemKind.notice],
      );
    },
  );

  test(
    'Given your "Look at the parser." typed into Codex with its skills ahead of it, '
    'when its line is read, '
    'then what was typed and what was read are known by your words alone.',
    () {
      const typed = '$skills\nLook at the parser.';

      final read = codex.parse(codexPrompt('u1', typed, at)) as ItemEntry;

      expect(
        [typedWords(typed), takenWords(read.item)],
        ['Look at the parser.', 'Look at the parser.'],
      );
    },
  );

  test(
    'Given your message that quotes another typed note first, then asks "What is it?", '
    'when Codex\'s line of it is read, '
    'then it stays yours, as written.',
    () {
      final written = '${typedNote(['It is 17:00.'])}\nWhat is it?';

      expect(owedAheadIn(written), (ahead: null, work: written));
    },
  );
}
