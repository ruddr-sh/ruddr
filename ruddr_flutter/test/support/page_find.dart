import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/page_find.dart' show PageFindOver;
import 'package:ruddr_flutter/src/widgets/found_words.dart';

import 'descendant.dart';
import 'pages.dart' show letPageSettle;
import 'read_page.dart' show drawnPage;

// The Find over a page the app draws (docs.md, *You type into the page*; A756).

/// Its field, over the page where you look; none while it's shut.
Finder get pageFind => find.byWidgetPredicate(
  (widget) => widget is FindField && widget.hint == PageFindOver.hint,
  description: "the page's own Find",
);
Finder get _typesIn =>
    descendant(of: pageFind, matching: find.byType(EditableText));

/// What it says at its end, as `3 of 12`.
String? pageFindSays(WidgetTester tester) =>
    tester.widget<FindField>(pageFind).says;

/// Whether what you type goes in it.
bool pageFindHasKeys(WidgetTester tester) =>
    tester.widget<EditableText>(_typesIn).focusNode.hasFocus;

/// Types [words] in it, and waits until it looked and went there.
Future<void> findOnPage(WidgetTester tester, String words) async {
  await tester.enterText(_typesIn, words);
  await tester.pump(const Duration(milliseconds: 400));
  await letPageSettle(tester);
}

/// The paragraph the page's Find is on, whose words are lit the stronger, by all
/// it says; null while it's on none that's drawn.
String? foundOnPage(WidgetTester tester) {
  final page = tester.renderObject<RenderBox>(drawnPage);
  final at = RenderFoundWords.strongIn(page);
  if (at == null) return null;
  for (final words in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: drawnPage, matching: find.byType(RichText)),
  )) {
    final box = MatrixUtils.transformRect(
      words.getTransformTo(page),
      Offset.zero & words.size,
    );
    if (box.contains(at.center)) return words.text.toPlainText();
  }
  return null;
}
