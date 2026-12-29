import 'package:ruddr_server/src/grok/grok_box.dart';
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart';

/// Grok's input box as hc reads its screen (S661's look at 2.0.25): what the
/// server looks for a message left there in (S752).
void main() {
  test(
    'Given Grok\'s screen with nothing in its box, '
    'when its box is read, '
    'then the box is empty.',
    () {
      expect(grokBox(grokScreen('')), '');
    },
  );

  test(
    'Given Grok\'s screen with "/foo" and a line after it in its box, '
    'when its box is read, '
    'then the box holds both.',
    () {
      expect(grokBox(grokScreen('/foo\nand more')), '/foo\nand more');
    },
  );

  test(
    'Given Grok\'s screen with a permission\'s options in its box\'s place, '
    'when its box is read, '
    'then there is none.',
    () {
      const screen = '''
   ◆ Write probe to notes.txt… 0.3s

  ┃  ›  Write probe to notes.txt
  ┃  2 (●) Yes, proceed
  ┃  3 (○) No, reject (type to add feedback)

  2/4:select  │  Tab:next option  │  Esc:scrollback''';

      expect(grokBox(screen), isNull);
    },
  );
}
