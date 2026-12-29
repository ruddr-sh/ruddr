import 'package:ruddr_server/src/claude/claude_box.dart';
import 'package:test/test.dart';

import '../chats/support/limit_screens.dart' show claudeHeldScreen;
import 'support/agent_boxes.dart' show claudeSettings;

/// Claude's input box as hc reads its screen (S57's probe): the lines
/// between its two rules, which a pull reads before Up goes in.
void main() {
  final rule = '─' * 40;

  test(
    'Given Claude\'s screen with "❯" alone between its rules, '
    'when its box is read, '
    'then the box is empty.',
    () {
      final screen = ['✻ Baked for 24s', '', rule, '❯', rule, '  Haiku'];

      expect(claudeBox(screen.join('\n')), '');
    },
  );

  test(
    'Given Claude\'s screen with its hint for its queue between its rules, '
    'when its box is read, '
    'then the box is empty.',
    () {
      final screen = [
        '· Gusting… (5s)',
        '',
        rule,
        '❯ Press up to edit queued messages',
        rule,
        '  Haiku',
      ];

      expect(claudeBox(screen.join('\n')), '');
    },
  );

  test(
    'Given Claude\'s screen with "draft" typed in its box, '
    'when its box is read, '
    'then the box holds "draft".',
    () {
      final screen = ['· Gusting… (8s)', '', rule, '❯ draft', rule, '  Haiku'];

      expect(claudeBox(screen.join('\n')), 'draft');
    },
  );

  test(
    'Given Claude\'s screen with two messages pulled back in its box, a paste among them, '
    'when its box is read, '
    'then the box holds both lines.',
    () {
      final screen = [
        '· Gusting… (6s)',
        '',
        rule,
        '❯ Reply with one word: one.',
        '  [Pasted text #1 +5 lines]',
        rule,
        '  Haiku',
      ];

      expect(
        claudeBox(screen.join('\n')),
        'Reply with one word: one.\n[Pasted text #1 +5 lines]',
      );
    },
  );

  test(
    'Given Claude\'s screen with a prompt recalled from history, its top rule labelled, '
    'when its box is read, '
    'then the box holds the prompt.',
    () {
      final screen = [
        '● seven',
        '─── History 2/2 ${'─' * 30}',
        '❯ Reply with one word: seven.',
        rule,
        '  Haiku',
      ];

      expect(claudeBox(screen.join('\n')), 'Reply with one word: seven.');
    },
  );

  test(
    'Given a screen with no rules, '
    'when its box is read, '
    'then there is no box.',
    () {
      expect(claudeBox('Do you want to proceed?\n❯ 1. Yes\n  2. No'), isNull);
    },
  );

  test(
    'Given Claude\'s screen with its settings in its box\'s place, "esc to go back" among their keys, '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      expect(claudePanelOn(claudeSettings), isTrue);
    },
  );

  test(
    'Given Claude\'s screen as it waits for its limit, "Esc to cancel" under its box, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      expect(claudePanelOn(claudeHeldScreen()), isFalse);
    },
  );

  test(
    'Given Claude\'s screen at work, "esc to interrupt" under its box, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      const screen = '''
────────────────────────────────────────
❯
────────────────────────────────────────
  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt''';

      expect(claudePanelOn(screen), isFalse);
    },
  );
}
