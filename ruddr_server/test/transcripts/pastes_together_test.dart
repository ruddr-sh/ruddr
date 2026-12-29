import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePasted, claudePrompt;
import 'support/fixtures.dart';

/// t7's mail and t8's, each recorded as a paste, as every message hc types is.
final _built = claudePasted('<hc from="t7 builder">done: U1 ready</hc>');
final _passed = claudePasted('<hc from="t8 reviewer">passed: U2</hc>');

/// t9's, after them.
final _drawn = claudePasted('<hc from="t9 designer">done: U3 drawn</hc>');

/// What a chat draws whose transcript holds [message] alone, a message as
/// Claude recorded it: each item's kind, its sender's terminal and its text
/// (mechanics only).
Future<List<(ChatItemKind, String?, String?)>> _drawnOf(String message) async {
  final path = '${(await scratchFolder()).path}/claude.jsonl';
  await writeLines(path, [
    claudePrompt(
      '6c1f0a52-0000-4000-8000-000000000710',
      message,
      DateTime.utc(2026, 12, 28, 13, 11),
    ),
  ]);
  final page = await const TranscriptPager(
    adapter: ClaudeAdapter(),
  ).page([TranscriptFile(key: 'chat', path: path)]);
  return [
    for (final item in page.items) (item.kind, item.fromTerminal, item.text),
  ];
}

/// Messages that reach Claude Code together go into its transcript as one,
/// each a paste, with one to several line breaks between them (L710): the chat
/// draws each as its sender's, and what's yours is what you wrote, with none
/// of the marks or of the line breaks between.
void main() {
  test(
    'Given two mails that Claude recorded together, one line break between them, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude recorded together, two line breaks between them, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude recorded together, three line breaks between them, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude recorded together, four line breaks between them, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude recorded together, five line breaks between them, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n\n\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given three mails that Claude recorded together, one line break between each, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n$_passed\n$_drawn'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        (ChatItemKind.fromAgent, 't9', 'done: U3 drawn'),
      ]);
    },
  );

  test(
    'Given three mails that Claude recorded together, two line breaks between each, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n$_passed\n\n$_drawn'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        (ChatItemKind.fromAgent, 't9', 'done: U3 drawn'),
      ]);
    },
  );

  test(
    'Given three mails that Claude recorded together, three line breaks between each, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n$_passed\n\n\n$_drawn'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        (ChatItemKind.fromAgent, 't9', 'done: U3 drawn'),
      ]);
    },
  );

  test(
    'Given three mails that Claude recorded together, four line breaks between each, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n\n$_passed\n\n\n\n$_drawn'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        (ChatItemKind.fromAgent, 't9', 'done: U3 drawn'),
      ]);
    },
  );

  test(
    'Given three mails that Claude recorded together, five line breaks between each, '
    'when their chat is read, '
    'then each is its sender\'s, and nothing is yours.',
    () async {
      expect(await _drawnOf('$_built\n\n\n\n\n$_passed\n\n\n\n\n$_drawn'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        (ChatItemKind.fromAgent, 't9', 'done: U3 drawn'),
      ]);
    },
  );

  test(
    'Given two mails with your "Look at both." typed between them, that Claude recorded together, '
    'when their chat is read, '
    'then your line alone is yours, and each mail its sender\'s.',
    () async {
      expect(await _drawnOf('$_built\n\nLook at both.\n\n$_passed'), [
        (ChatItemKind.userText, null, 'Look at both.'),
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails and your words after them, two blank lines among those, that Claude recorded together, '
    'when their chat is read, '
    'then your words are yours with both blank lines, and each mail its sender\'s.',
    () async {
      expect(
        await _drawnOf(
          '$_built\n\n\n$_passed\n\nFirst the header.\n\n\nThen the footer.',
        ),
        [
          (
            ChatItemKind.userText,
            null,
            'First the header.\n\n\nThen the footer.',
          ),
          (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
          (ChatItemKind.fromAgent, 't8', 'passed: U2'),
        ],
      );
    },
  );

  test(
    'Given a note of Ruddr\'s between two mails, that Claude recorded together, three line breaks between each, '
    'when their chat is read, '
    'then it draws the two mails alone, each its sender\'s.',
    () async {
      final note = claudePasted(
        '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>',
      );

      expect(await _drawnOf('$_built\n\n\n$note\n\n\n$_passed'), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given a paste of yours that quotes two pastes of another session, three line breaks between them, '
    'when its chat is read, '
    'then it is yours, the quoted marks and line breaks as you pasted them.',
    () async {
      final quoted =
          'Why do these show?\n\n'
          '${claudePasted('done: U1 ready', id: 'c3d4')}\n\n\n'
          '${claudePasted('passed: U2', id: 'c3d4')}\n\n'
          'Both came at once.';

      expect(await _drawnOf('\n\n${claudePasted(quoted)}\n'), [
        (ChatItemKind.userText, null, quoted),
      ]);
    },
  );

  test(
    'Given two pastes of yours, one after the other, with blank lines you typed before and after them, '
    'when their chat is read, '
    'then your words keep those blank lines.',
    () async {
      expect(
        await _drawnOf(
          'The header:\n\n\n\n${claudePasted('Atlas')}\n\n\n'
          '${claudePasted(' Harbor')}\n\n\n\nWhich one?',
        ),
        [
          (
            ChatItemKind.userText,
            null,
            'The header:\n\nAtlas Harbor\n\nWhich one?',
          ),
        ],
      );
    },
  );
}
