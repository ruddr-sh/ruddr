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
      const screen = '''
• Ready.

  Select a Model for Persistent Mode

› 1. GPT-6.3 Astra

  enter select · esc back''';

      expect(codexBox(screen), isNull);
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
}
