import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/review_find.dart';
import 'package:ruddr_flutter/src/shell/review_go_to.dart'
    show GoToLine, GoToRow;

import 'descendant.dart';
import 'go_to.dart' show foundShown;
import 'pages.dart' show letPageSettle;

// Find on a review's list on the phone (A658; design page 134): its field,
// what it lists, and a tap on a row of it.

/// Find over the review's list, and what [finder] finds in it.
Finder get reviewFind => find.byType(ReviewListFind);
Finder inReviewFind(Finder finder) =>
    descendant(of: reviewFind, matching: finder);

/// Find's field.
Finder get reviewFindBox => inReviewFind(find.byType(TextField));

/// The words in Find's field.
String wordsInReviewFind(WidgetTester tester) =>
    tester.widget<TextField>(reviewFindBox).controller!.text;

/// Types [words] in Find, in place of what it held, and waits out what they
/// find.
Future<void> typeInReviewFind(WidgetTester tester, String words) async {
  await tester.enterText(reviewFindBox, words);
  await letPageSettle(tester);
}

/// What Find lists, each heading as it reads and each row by its first
/// words, what it found, without where it is, as `Model[Pick]er`.
List<String> foundInReview(WidgetTester tester) => [
  for (final row in foundShown(tester, reviewFind)) row.split(' | ').first,
];

/// The rows of what Find found in sight, down the list: each by its name, and
/// how far down the screen it stands.
List<(String, double)> foundInSight(WidgetTester tester) => [
  for (final element in inReviewFind(
    find.byType(GoToRow),
  ).hitTestable().evaluate())
    (
      (element.widget as GoToRow).entry.name,
      tester.getTopLeft(itself(element)).dy,
    ),
];

/// The row of what Find found named [name].
Finder foundRow(String name) => inReviewFind(
  find.byWidgetPredicate(
    (widget) => widget is GoToRow && widget.entry.name == name,
  ),
);

/// Whether [row], one of what Find found, cuts its name short.
bool isCut(WidgetTester tester, Finder row) => tester
    .renderObjectList<RenderParagraph>(
      descendant(of: row, matching: find.byType(RichText)),
    )
    .first
    .didExceedMaxLines;

/// Whether the first line In files that Find found by [words] draws them whole:
/// inside its row's room, before the … that ends one cut short.
bool showsFound(WidgetTester tester, String words) {
  final paragraph = tester
      .renderObjectList<RenderParagraph>(
        descendant(
          of: inReviewFind(
            find.byWidgetPredicate(
              (widget) => widget is GoToRow && widget.entry.pick is GoToLine,
            ),
          ),
          matching: find.byType(RichText),
        ),
      )
      .firstWhere((each) => each.text.toPlainText().contains(words));
  final text = paragraph.text.toPlainText();
  final end = text.indexOf(words) + words.length;
  // The line as it's drawn, each run in its own style, up to the words' end.
  final shown = <TextSpan>[];
  var left = end;
  paragraph.text.visitChildren((span) {
    final run = (span as TextSpan).text ?? '';
    final here = left < run.length ? left : run.length;
    if (here > 0) {
      shown.add(TextSpan(text: run.substring(0, here), style: span.style));
    }
    left -= here;
    return left > 0;
  });
  if (end < text.length) {
    shown.add(TextSpan(text: '…', style: shown.last.style));
  }
  final painter = TextPainter(
    text: TextSpan(style: paragraph.text.style, children: shown),
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width <= paragraph.constraints.maxWidth;
}

/// Taps the row of what Find found named [name], and waits out what it opens.
Future<void> tapFound(WidgetTester tester, String name) async {
  await tester.tap(foundRow(name));
  await letPageSettle(tester);
}
