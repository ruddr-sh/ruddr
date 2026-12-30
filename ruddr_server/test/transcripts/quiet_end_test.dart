import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show endsTurn;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart' show antigravityReply;
import '../chats/support/compaction_world.dart' show claudeReply;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../grok/support/grok_lines.dart' show grokReply;

/// The words of the agent's message that [entry] is, null for no message.
String? _wordsOf(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item) when item.kind == ChatItemKind.assistantText =>
    item.text,
  _ => null,
};

/// A turn the owner didn't start ends with `·` alone, which draws nothing
/// (quiet.md, The lone `·`; S53): each adapter reads an agent's message whose
/// whole text, trimmed, is `·` as its turn's quiet end, none of its words
/// (S966), and one with words beside such a line as the words alone (L751).
/// Anything else stays the agent's words.
void main() {
  group('Given single Claude lines,', () {
    const adapter = ClaudeAdapter();
    final at = DateTime.utc(2026, 11, 10, 8);

    test(
      'when Claude\'s reply of `·` alone between line breaks is read, '
      'then it is its turn\'s quiet end, with its request\'s context.',
      () {
        final entry = adapter.parse(
          claudeReply('dot-1', '\n·\n', at, tokens: 40000),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item, :final context) => (
              item.kind,
              item.text,
              context?.tokens,
            ),
            _ => null,
          },
          (ChatItemKind.quietEnd, null, 40000),
        );
      },
    );

    test(
      'when Claude\'s reply of `·` alone is read with its request\'s context, '
      'then it says that its agent has nothing more for you (S941).',
      () {
        final entry = adapter.parse(
          claudeReply('dot-1', '·', at, tokens: 40000),
        );

        expect(entry.saysNothing, isTrue);
      },
    );

    test(
      'when Claude\'s reply of `·` with other words is read, '
      'then it is the agent\'s words, as written.',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', '· Tests pass.', at, tokens: 40000),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.assistantText, '· Tests pass.'),
        );
      },
    );

    test(
      'when Claude\'s reply of a line of `·`, an empty line and words is read, '
      'then it is the words alone (L751).',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', '·\n\nTests pass.', at, tokens: 40000),
        );

        expect(_wordsOf(entry), 'Tests pass.');
      },
    );

    test(
      'when Claude\'s reply of words, an empty line and a line of `·` is read, '
      'then it is the words alone (L751).',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', 'Tests pass.\n\n·\n', at, tokens: 40000),
        );

        expect(_wordsOf(entry), 'Tests pass.');
      },
    );

    test(
      'when Claude\'s reply of words between two lines of `·` is read, '
      'then it is the words alone (L751).',
      () {
        final entry = adapter.parse(
          claudeReply(
            'words-1',
            '·\nTests pass.\n\nSo does the build.\n·',
            at,
            tokens: 40000,
          ),
        );

        expect(_wordsOf(entry), 'Tests pass.\n\nSo does the build.');
      },
    );

    test(
      'when Claude\'s reply of a line of `·` between two paragraphs is read, '
      'then it is the agent\'s words, as written (L751).',
      () {
        final entry = adapter.parse(
          claudeReply(
            'words-1',
            'Tests pass.\n\n·\n\nSo does the build.',
            at,
            tokens: 40000,
          ),
        );

        expect(_wordsOf(entry), 'Tests pass.\n\n·\n\nSo does the build.');
      },
    );

    test(
      'when Claude\'s reply of a code block whose first and last lines are `·` is read, '
      'then it is the agent\'s words, as written (L751).',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', '```text\n·\ntide\n·\n```', at, tokens: 40000),
        );

        expect(_wordsOf(entry), '```text\n·\ntide\n·\n```');
      },
    );

    test(
      'when Claude\'s reply of a list whose one item is `·` is read, '
      'then it is the agent\'s words, as written (L751).',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', '- ·', at, tokens: 40000),
        );

        expect(_wordsOf(entry), '- ·');
      },
    );

    test(
      'when Claude\'s reply of two lines of `·` alone is read, '
      'then it says that its agent has nothing more for you (L751).',
      () {
        final entry = adapter.parse(
          claudeReply('dot-1', '·\n\n·', at, tokens: 40000),
        );

        expect(entry.saysNothing, isTrue);
      },
    );
  });

  group('Given single Codex lines,', () {
    const adapter = CodexAdapter();

    String agentMessage(String text) => jsonEncode({
      'timestamp': '2026-11-10T08:00:00.000Z',
      'type': 'event_msg',
      'payload': {
        'type': 'item_completed',
        'item': {
          'type': 'AgentMessage',
          'id': 'msg_1',
          'content': [
            {'text': text},
          ],
        },
      },
    });

    test(
      'when an agent message of `·` alone is read, '
      'then it is its turn\'s quiet end.',
      () {
        expect(_drawnBy(adapter.parse(agentMessage('·'))), (
          ChatItemKind.quietEnd,
          null,
        ));
      },
    );

    test(
      'when an agent message of `·` with other words is read, '
      'then it is the agent\'s words, as written.',
      () {
        final entry = adapter.parse(agentMessage('· Tests pass.'));

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.assistantText, '· Tests pass.'),
        );
      },
    );

    test(
      'when an agent message of a line of `·` and words is read, '
      'then it is the words alone (L751).',
      () {
        final entry = adapter.parse(agentMessage('·\n\nTests pass.'));

        expect(_wordsOf(entry), 'Tests pass.');
      },
    );
  });

  test('Given a Grok session, '
      'when its reply of a line of `·` and words is read, '
      'then it is the words alone (L751).', () {
    final entry = const GrokAdapter().parse(
      grokReply('s-1', 3, '·\n\nTests pass.', DateTime.utc(2026, 11, 10, 8)),
    );

    expect(_wordsOf(entry), 'Tests pass.');
  });

  test('Given an Antigravity session, '
      'when its reply of a line of `·` and words is read, '
      'then it is the words alone (L751).', () {
    final entry = const AntigravityAdapter().parse(
      antigravityReply(3, '·\n\nTests pass.', DateTime.utc(2026, 11, 10, 8)),
    );

    expect(_wordsOf(entry), 'Tests pass.');
  });

  test(
    'Given a line of Grok\'s, '
    'when its reply of `·` alone is read, '
    'then it is its turn\'s quiet end.',
    () {
      final entry = const GrokAdapter().parse(
        grokReply('s-1', 2, '·', DateTime.utc(2026, 12, 29, 10)),
      );

      expect(_drawnBy(entry), (ChatItemKind.quietEnd, null));
    },
  );

  test(
    'Given a step of Antigravity\'s model with no call, '
    'when its reply of `·` alone is read, '
    'then it is its turn\'s quiet end, which ends the turn.',
    () {
      final entry = const AntigravityAdapter().parse(
        antigravityStep(
          3,
          'PLANNER_RESPONSE',
          DateTime.utc(2026, 12, 29, 10),
          content: '·',
          model: 'gemini-4-hydrogen-low',
        ),
      );

      expect(
        (_drawnBy(entry), endsTurn(entry)),
        ((ChatItemKind.quietEnd, null), true),
      );
    },
  );
}

/// What [entry]'s line draws, by its item's kind and words; null for none
/// (mechanics only).
(ChatItemKind, String?)? _drawnBy(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item) => (item.kind, item.text),
  _ => null,
};
