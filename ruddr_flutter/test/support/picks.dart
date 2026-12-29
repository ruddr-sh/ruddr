import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

import 'mentions.dart' show mentionList;
import 'motion.dart' show settle;
import 'shortcuts.dart';

// What you pick with `$` and `#` in any box, as it goes to the agent
// (S757; A551; shortcuts.md, *The agent gets each chip in its own form*).

/// Writes [typed] after what the box [field] holds and presses Enter, which
/// picks the first its list shows.
Future<void> pickIn(WidgetTester tester, Finder field, String typed) async {
  await writeAfter(tester, field, typed);
  await pressIn(tester, LogicalKeyboardKey.enter);
}

/// Writes [typed] after what the box [field] holds and taps [row] in its
/// list, as a thumb picks.
Future<void> tapPickIn(
  WidgetTester tester,
  Finder field,
  String typed,
  String row,
) async {
  await writeAfter(tester, field, typed);
  await tester.tap(
    find.descendant(
      of: mentionList,
      matching: find.text(row, findRichText: true),
    ),
  );
  await settle(tester);
}

/// Your [text] as it was sent with [chips], each pick in braces where it
/// stands in it, its kind before what it names: `Run {skill test} on it`.
String sentAs(String? text, List<MessageChip> chips) {
  var said = text ?? '';
  for (final chip in [...chips]..sort((a, b) => b.start - a.start)) {
    said = said.replaceRange(
      chip.start,
      chip.end,
      '{${chip.kind.name} ${chip.value}}',
    );
  }
  return said;
}
