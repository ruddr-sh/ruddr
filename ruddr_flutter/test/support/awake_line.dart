import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/awake_line.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show HeaderChip;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, MenuPanel;

import 'decision_panel.dart' show wordsIn;
import 'descendant.dart';
import 'motion.dart';

// What keeps the computer awake, at Machine's foot (A668), on either device,
// as its tests read it and pick on it.

/// The line at Machine's foot.
final awakeLine = find.byType(AwakeLine);

/// Its pick, at its end.
final awakePick = descendant(of: awakeLine, matching: find.byType(HeaderChip));

/// What the line says, then what its pick reads.
List<String> awakeRead(WidgetTester tester) => wordsIn(tester, awakeLine);

/// The line's sign.
GlyphData awakeSign(WidgetTester tester) => tester
    .widget<Glyph>(
      find.descendant(of: awakeLine, matching: find.byType(Glyph)).first,
    )
    .data;

/// The pick's menu, over the window or in the phone's sheet.
final awakeMenu = find.byType(MenuPanel);

/// The menu's item that reads [words].
Finder awakeItem(String words) => descendant(
  of: awakeMenu,
  matching: find.byWidgetPredicate(
    (widget) => widget is MenuItem && widget.label == words,
  ),
);

/// What the menu's items read, in order, the one that stands with a ✓ before
/// it.
List<String> awakeItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(of: awakeMenu, matching: find.byType(MenuItem)),
  ))
    '${item.chosen ? '✓ ' : ''}${item.label}',
];

/// Presses the line's pick, and lets its menu come to its end.
Future<void> openAwakePick(WidgetTester tester) async {
  await tester.tap(awakePick);
  await settle(tester);
}

/// Opens the pick's menu, and picks [words] in it.
Future<void> pickAwake(WidgetTester tester, String words) async {
  await openAwakePick(tester);
  await tester.tap(awakeItem(words));
  await settle(tester);
}

/// The words in [finder] that end in …, for want of room.
List<String> endingShort(WidgetTester tester, Finder finder) => [
  for (final words in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  ))
    if (words.didExceedMaxLines) words.text.toPlainText(),
];
