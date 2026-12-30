import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show notesLineHint;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;

import 'motion.dart';

// The fields in the box of Ask an agent's sheet, or Start's: the ask, and
// while notes of yours go with it, the line after them (A675).

/// The ask's field in [sheet].
Finder askFieldIn(Finder sheet) => _fieldIn(sheet, line: false);

/// The field of the line after your notes in [sheet]; none while it has none.
Finder lineFieldIn(Finder sheet) => _fieldIn(sheet, line: true);

Finder _fieldIn(Finder sheet, {required bool line}) => find.descendant(
  of: sheet,
  matching: find.byElementPredicate((element) {
    if (element.widget is! EditableText) return false;
    final box = element.findAncestorWidgetOfExactType<MessageBox>();
    return (box?.hint == notesLineHint) == line;
  }),
);

/// Whether the caret is in [field].
bool caretIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).focusNode.hasPrimaryFocus;

/// Writes [words] in [field] in place of what it holds, and lets what follows
/// end.
Future<void> writeIn(WidgetTester tester, Finder field, String words) async {
  await tester.enterText(field, words);
  await settle(tester);
}
