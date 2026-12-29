import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/handover_note.dart';
import 'package:ruddr_server/src/transcripts/sent_form.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeImagePrompt, claudeSkillCommand, codexPrompt;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;

/// What a message typed into an agent and its line are known by is the same
/// (S740), as each agent records it: a thread on words in Grok's store and
/// Antigravity's transcript; the message that moved a chat, its image and
/// the note of the move with it, in Claude's and Codex's; the server's note
/// with an image in Claude's; and the skills it types, whose line says only
/// that it did.
void main() {
  final at = DateTime.utc(2026, 12, 24, 17);

  /// The words [text], typed into an agent with [images], is known by, in
  /// the form they're compared in (mechanics only).
  String typedAs(String text, {int images = 0}) =>
      lineForm(typedWords(text, images: images));

  /// The words [line]'s message is known by as [adapter] reads it, in that
  /// form, its chat's thread t1 on the words "answer"; null for a line that
  /// draws no message (mechanics only).
  String? knownBy(TranscriptAdapter adapter, String line) {
    final entry = ThreadsMarked(
      adapter,
      (number) => number == 1
          ? (id: 7, words: QuotedWords(text: 'answer', start: 4))
          : null,
    ).parse(line);
    final words = entry is ItemEntry ? takenWords(entry.item) : null;
    return words == null ? null : lineForm(words);
  }

  /// [message] with the note of its chat's move from Codex ahead of it, as
  /// the server types the message that moved it (mechanics only).
  String moved(String message) => handoverNote(
    back: false,
    from: 'Codex',
    runsOn: null,
    since: at,
    ended: null,
    said: null,
    transcripts: const [],
    message: message,
  );

  test(
    'Given "Which answer came?" typed into Grok in thread t1, then "on the words “answer”", '
    'when its store\'s line of it is read, '
    'then both are known by your words alone.',
    () {
      const typed =
          '[thread t1 · The answer] Which answer came?\n\n'
          'on the words “answer”';

      final read = knownBy(
        const GrokAdapter(),
        jsonEncode({
          'type': 'userText',
          'id': 'turn-1',
          'at': at.toIso8601String(),
          'text': typed,
        }),
      );

      expect(
        (read: read, typed: typedAs(typed)),
        (read: 'Which answer came?', typed: 'Which answer came?'),
      );
    },
  );

  test(
    'Given "Which answer came?" typed into Antigravity in thread t1, then "on the words “answer”", '
    'when its transcript\'s line of it is read, '
    'then both are known by your words alone.',
    () {
      const typed =
          '[thread t1 · The answer] Which answer came?\n\n'
          'on the words “answer”';

      final read = knownBy(
        const AntigravityAdapter(),
        antigravityStep(0, 'USER_INPUT', at, content: typed),
      );

      expect(
        (read: read, typed: typedAs(typed)),
        (read: 'Which answer came?', typed: 'Which answer came?'),
      );
    },
  );

  test(
    'Given "Look at this" with an image, which moved its chat to Claude, typed with the note of the move ahead of it, '
    'when Claude\'s line of it is read, its image first and its blank lines gone, '
    'then both are known by your words and an image\'s mark.',
    () {
      final recorded = moved('Look at this').replaceAll('\n\n', '\n');

      final read = knownBy(
        const ClaudeAdapter(),
        claudeImagePrompt('p1', '[Image #1] $recorded', at, images: 1),
      );

      expect(
        (read: read, typed: typedAs(moved('Look at this'), images: 1)),
        (read: 'Look at this [image]', typed: 'Look at this [image]'),
      );
    },
  );

  test(
    'Given "Look at this" with an image, which moved its chat to Codex, typed with the note of the move ahead of it, '
    'when Codex\'s line of it is read, the image attached, '
    'then both are known by your words and an image\'s mark.',
    () {
      final read = knownBy(
        const CodexAdapter(),
        jsonEncode({
          'timestamp': at.toIso8601String(),
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'UserMessage',
              'id': 'p1',
              'content': [
                {'type': 'text', 'text': moved('Look at this')},
                {'type': 'local_image', 'path': '/images/blue.png'},
              ],
            },
          },
        }),
      );

      expect(
        (read: read, typed: typedAs(moved('Look at this'), images: 1)),
        (read: 'Look at this [image]', typed: 'Look at this [image]'),
      );
    },
  );

  test(
    'Given the server\'s note of yours "Too small" on a page, typed with its image, '
    'when Claude\'s line of it is read, its image first and its path gone, '
    'then both are known by the note alone.',
    () {
      final note = typedNote(['shell/p1 note n1 on A · “Too small”']);

      final notes = noteLinesOf(
        const ClaudeAdapter().parse(
          claudeImagePrompt('p1', '[Image #1] $note', at, images: 1),
        ),
      );

      const words =
          '<ruddr-watch> shell/p1 note n1 on A · “Too small” </ruddr-watch>';
      expect([for (final (:text, at: _) in notes) typedAs(text)], [words]);
      expect(typedAs(note, images: 1), words);
    },
  );

  test('Given Ruddr\'s skills typed into Codex, '
      'when Codex\'s line of them is read, '
      'then both are known by the line that says it taught them.', () {
    final typed = skillsNote('# Work through Ruddr');

    final read = knownBy(const CodexAdapter(), codexPrompt('p1', typed, at));

    expect(
      (read: read, typed: typedAs(typed)),
      (read: skillsLine, typed: skillsLine),
    );
  });

  test('Given the note of a chat\'s move typed into Codex by itself, '
      'when Codex\'s line of it is read, '
      'then both are known by the line that says what it gave.', () {
    final typed = moveNote('You take this chat over from Claude.');

    final read = knownBy(const CodexAdapter(), codexPrompt('p1', typed, at));

    expect(
      (read: read, typed: typedAs(typed)),
      (
        read: 'What was said before, given in a message',
        typed: 'What was said before, given in a message',
      ),
    );
  });

  test('Given "/greet" typed into Claude, a skill with no words after it, '
      'when Claude\'s line of it is read, '
      'then both are known by "/greet".', () {
    final read = knownBy(
      const ClaudeAdapter(),
      claudeSkillCommand('p1', 'greet', at),
    );

    expect(
      (read: read, typed: typedAs('/greet')),
      (read: '/greet', typed: '/greet'),
    );
  });
}
