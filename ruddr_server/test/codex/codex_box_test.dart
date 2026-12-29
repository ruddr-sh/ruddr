import 'package:ruddr_server/src/codex/codex_box.dart';
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart';

/// Codex's input box as hc reads its screen (S752's probe of 0.180.0): what a
/// command Codex doesn't know leaves in it.
void main() {
  test(
    'Given Codex\'s screen with its hint alone in its box, '
    'when its box is read, '
    'then the box is empty.',
    () {
      expect(codexBox(codexScreen('')), '');
    },
  );

  test(
    'Given Codex\'s screen with "/foo" left in its box, '
    'when its box is read, '
    'then the box holds "/foo".',
    () {
      expect(codexBox(codexScreen('/foo')), '/foo');
    },
  );

  test(
    'Given Codex\'s screen with three lines in its box, a blank one among them, '
    'when its box is read, '
    'then the box holds them all.',
    () {
      expect(
        codexBox(codexScreen('/foo one\n\ntwo\nthree')),
        '/foo one\n\ntwo\nthree',
      );
    },
  );

  test(
    'Given Codex\'s screen with its status panel in its box\'s place, '
    'when its box is read, '
    'then there is none.',
    () {
      expect(codexBox(codexPanel), isNull);
    },
  );

  test(
    'Given Codex\'s screen with a menu in its box\'s place, "› 1. GPT-6.3 Astra" its first choice, '
    'when its box is read, '
    'then there is none.',
    () {
      expect(codexBox(codexModelPicker), isNull);
    },
  );

  test(
    'Given Codex\'s screen in its persistent mode, whose stars move over its empty box, '
    'when its box is read, '
    'then the box is empty.',
    () {
      const screen = '''
• Ready.

⠂   ⠈      ⢀  ⠈   ⠁
›⠁Ask Codex to do anything   ⠈     ⠂
⠄        ⠠ ⠄⠂        ⠈
  GPT-6.3 Astra persistent · Context 0% used
  ← for agents · ? for shortcuts''';

      expect(codexBox(screen), '');
    },
  );

  test(
    'Given Codex\'s screen with your message "› Ready?" and its answer above no box, '
    'when its box is read, '
    'then there is none.',
    () {
      const screen = '''
› Ready?

• Ready.''';

      expect(codexBox(screen), isNull);
    },
  );

  test(
    'Given Codex\'s screen with its status panel in its box\'s place, '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      expect(codexPanelOn(codexPanel), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with a menu over its thread and its empty box under it, '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      expect(codexPanelOn(codexMenuOver), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with its diff beside its thread, the key that closes it named first, '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      const screen = '''
• Ready.                  │ Working tree clean
                          │
                          │
│ esc close · ↑/↓ read · f3 find · ^x [ select''';

      expect(codexPanelOn(screen), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with its list of sessions to resume, its keys on two lines, the one that leaves it on the first, '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      expect(codexPanelOn(codexResumePicker), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with its list of sessions to resume, "› Fix the parser" the one it stands at, '
    'when its box is read, '
    'then there is none.',
    () {
      expect(codexBox(codexResumePicker), isNull);
    },
  );

  test(
    'Given Codex\'s screen with its warnings in its box\'s place, a key that closes them named "esc dismiss & close", '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      const screen = '''
  Warning 1 of 1

  The history file could not be read.

  k keep & next · esc dismiss & close · ⌃o copy''';

      expect(codexPanelOn(screen), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with its transcript open over it, closed by "q", '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      const screen = '''
/ T R A N S C R I P T / / / / / / /

› Ready?

• Ready.

 ↑/↓ to scroll · pgup/pgdn to page · home/end to jump
 q close · f3 find · esc browse prompts''';

      expect(codexPanelOn(screen), isTrue);
    },
  );

  test(
    'Given Codex\'s screen in a narrow terminal, a menu\'s keys broken after "esc", '
    'when it\'s looked at for a panel, '
    'then there is one.',
    () {
      const screen = '''
  Update available

› 1. Update now
  2. Skip

  enter continue · esc
  skip''';

      expect(codexPanelOn(screen), isTrue);
    },
  );

  test(
    'Given Codex\'s screen with its empty box, "esc again to edit previous message" under it, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      const screen = '''
• Ready.

› Ask Codex to do anything

  esc again to edit previous message''';

      expect(codexPanelOn(screen), isFalse);
    },
  );

  test(
    'Given Codex\'s screen scrolled up in its thread, "esc latest" under its box, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      const screen = '''
• Ready.

› Ask Codex to do anything

  GPT-6 Luna low · Context 0% used
  esc latest  ⚠ 1 warning · f2 to view''';

      expect(codexPanelOn(screen), isFalse);
    },
  );

  test(
    'Given Codex\'s screen with "/foo" left in its box, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      expect(codexPanelOn(codexScreen('/foo')), isFalse);
    },
  );

  test(
    'Given Codex\'s screen at work, a changed line "enter select · esc back" in its thread, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      const screen = '''
• Edited test/menu_test.dart (+1 -0)
    12 +  enter select · esc back

• Working (3s • esc to interrupt)

› Ask Codex to do anything

  GPT-6 Luna low · Context 4% used''';

      expect(codexPanelOn(screen), isFalse);
    },
  );

  test(
    'Given Codex\'s screen, its box under an answer that quotes a menu and its keys, '
    'when it\'s looked at for a panel, '
    'then there is none.',
    () {
      const screen = '''
• The menu reads:

  › 1. Yes, archive
    2. No, don't

  enter select · esc back

› Ask Codex to do anything

  GPT-6 Luna low · Context 0% used
  ← for agents · ? for shortcuts''';

      expect(codexPanelOn(screen), isFalse);
    },
  );
}
