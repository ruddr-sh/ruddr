import 'package:flutter_test/flutter_test.dart';

import '../support/across_bars.dart';

// No bar lies on words (A773; wide/p1 A; scroll.md, *What's wider than its
// room*): a scroll across that stands by itself, where the app's bar would lie
// on its last line, is refused wherever it's written.

void main() {
  test("Given a widget's code that scrolls its words across by itself, "
      'when the guard reads it, '
      'then it names the line the scroll begins on (wide/p1 A).', () {
    const source = '''
final row = SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Text(words),
);
''';

    final found = barsAcrossIn('lib/src/shell/row.dart', source);

    expect(found, [
      'lib/src/shell/row.dart:1: final row = SingleChildScrollView(',
    ]);
  });

  test(
    "Given a widget's code whose scroll down holds a roll across with no bar, "
    'when the guard reads it, '
    'then it names none (wide/p1 A).',
    () {
      const source = '''
final list = SingleChildScrollView(
  child: GlideScrollView(
    scrollDirection: Axis.horizontal,
    child: row,
  ),
);
''';

      final found = barsAcrossIn('lib/src/shell/list.dart', source);

      expect(found, isEmpty);
    },
  );

  test(
    "Given the app's code in lib, "
    'when the guard reads it, '
    'then nothing in it scrolls across with a bar on its words (wide/p1 A).',
    () {
      final found = barsAcrossInLib();

      expect(found, isEmpty);
    },
  );
}
