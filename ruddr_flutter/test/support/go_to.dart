import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/review_go_to.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/section_label.dart';

import 'descendant.dart';
import 'keys.dart';
import 'pages.dart' show letPageSettle;

// Go to (A155; review.md, *Round 4*, Go to): its sheet, what it lists and
// the letters it marks, and the keys that open it.

/// Go to's sheet, and what [finder] finds in it.
Finder get goTo => find.byType(ReviewGoTo);
Finder inGoTo(Finder finder) => descendant(of: goTo, matching: finder);

/// Go to's box.
Finder get goToBox => inGoTo(find.byType(TextField));

/// Presses Ctrl K, and waits out what it moves.
Future<void> pressCtrlK(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
  await letPageSettle(tester);
}

/// Types [words] in Go to's box, in place of what it held, and waits out
/// what they find.
Future<void> typeInGoTo(WidgetTester tester, String words) async {
  await tester.enterText(goToBox, words);
  await letPageSettle(tester);
}

/// Each heading and row Go to lists, in its order: a heading as it reads;
/// a row as its parts read, each but the empty ones, ` | ` between them,
/// the letters it marks strong in the app's gold in brackets, as
/// `Model[Pick]er | class | model_picker.dart · 3`; the row chosen with
/// `> ` first.
List<String> goToShown(WidgetTester tester) => foundShown(tester, goTo);

/// What a review's Find lists in [place], as [goToShown] reads Go to's: the
/// desktop's sheet, or the phone's list (A658).
List<String> foundShown(WidgetTester tester, Finder place) {
  final shown = descendant(
    of: place,
    matching: find.byWidgetPredicate(
      (widget) => widget is GoToRow || widget is SectionLabel,
    ),
  );
  // n38's `--hl`: the accent mixed with a third of the ink on light, the
  // accent itself on dark.
  final at = tester.element(place);
  final palette = Palette.of(at);
  final gold = Theme.of(at).brightness == Brightness.dark
      ? palette.accent
      : Color.lerp(palette.ink, palette.accent, .66)!;
  return [
    for (final element in shown.evaluate())
      switch (element.widget) {
        final SectionLabel label => label.text.toUpperCase(),
        final GoToRow row =>
          '${row.chosen ? '> ' : ''}'
              '${_partsOf(tester, find.byWidget(row), gold).join(' | ')}',
        _ => '',
      },
  ];
}

/// The texts of the row [row] finds, each with its letters strong in
/// [gold] in brackets, but the empty ones.
List<String> _partsOf(WidgetTester tester, Finder row, Color gold) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: row, matching: find.byType(Text)),
  ))
    if (_marked(text, gold) case final words when words.trim().isNotEmpty)
      words,
];

/// [text] as it reads, the spans it draws strong in [gold] in brackets.
String _marked(Text text, Color gold) {
  final span = text.textSpan;
  if (span == null) return text.data ?? '';
  final out = StringBuffer();
  void walk(InlineSpan each) {
    if (each is! TextSpan) return;
    final strong =
        each.style?.fontWeight == FontWeight.w600 && each.style?.color == gold;
    if (each.text case final words?) {
      out.write(strong ? '[$words]' : words);
    }
    for (final child in each.children ?? const <InlineSpan>[]) {
      walk(child);
    }
  }

  walk(span);
  return out.toString();
}
