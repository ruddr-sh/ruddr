import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';

import 'motion.dart';

// A list's Find (navigation.md, *Doors, menus and keys*, rule 4; doors/p2
// A: every list has Find), as its tests reach it in whatever holds it: a
// list, a door or a screen's app bar.

/// The Find in what [of] finds.
Finder findIn(Finder of) =>
    find.descendant(of: of, matching: find.byType(FindField));

/// Types [words] in the Find in what [of] finds, and lets what it narrows
/// come to rest.
Future<void> typeInFind(WidgetTester tester, Finder of, String words) async {
  await tester.enterText(
    find.descendant(of: findIn(of), matching: find.byType(EditableText)),
    words,
  );
  await settle(tester);
}

/// What the Find in what [of] finds says it found, as `1 found`; null while
/// it says nothing.
String? foundSaid(WidgetTester tester, Finder of) {
  final said = find.descendant(
    of: findIn(of),
    matching: find.textContaining(RegExp(r'^\d+ found$')),
  );
  return said.evaluate().isEmpty ? null : tester.widget<Text>(said).data;
}

/// Whether the Find in what [of] finds has the keys.
bool findHasKeys(WidgetTester tester, Finder of) => tester
    .widget<EditableText>(
      find.descendant(of: findIn(of), matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;
