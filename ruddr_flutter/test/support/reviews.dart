import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';

import 'app.dart' show showChat;
import 'captures.dart';
import 'pages.dart';
import 'review_fixtures.dart';

// A review in the side panel, as its tests show it (A101).

/// Starts the app as a desktop drawing on [backend], [size] big, with
/// Design pages open, as a page's tests do.
Future<void> startWithReview(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
}) => startWithPage(tester, backend, FakePageWeb(), size: size);

/// Opens the review in the side panel, docked, and waits out what it moves.
Future<void> openReviewDocked(WidgetTester tester) =>
    openPageIn(tester, id: ReviewPage.id);

/// Opens the review given the window, as Expand does, and waits out what it
/// moves.
Future<void> openReviewExpanded(WidgetTester tester) =>
    openPageExpanded(tester, id: ReviewPage.id);

/// The review's pane.
Finder get theReview => find.byType(ReviewPane);

/// What [finder] finds in the review's pane.
Finder inReview(Finder finder) =>
    find.descendant(of: theReview, matching: finder);

/// The review's list, and what [finder] finds in it.
Finder get reviewList => inReview(find.byType(ReviewList));
Finder inReviewList(Finder finder) =>
    find.descendant(of: reviewList, matching: finder);

/// The review's code, and what [finder] finds in it.
Finder get reviewCode => inReview(find.byType(ReviewCode));
Finder inReviewCode(Finder finder) =>
    find.descendant(of: reviewCode, matching: finder);

/// Every text of the review's list, in its order: its keys, then each
/// group's heading and count, each row's name and count; not a file's
/// folder, which its width cuts.
List<String> reviewListed(WidgetTester tester) => [
  for (final element in inReviewList(find.byType(Text)).evaluate())
    if (element.findAncestorWidgetOfExactType<MiddleCut>() == null)
      switch (element.widget as Text) {
        final text => text.data ?? text.textSpan!.toPlainText(),
      },
];

/// Every text of [finder]'s, joined by spaces, but the empty ones.
String _textsOf(WidgetTester tester, Finder finder) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: finder, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].where((text) => text.trim().isNotEmpty).join(' ');

/// Each row of the code, in its order: a line as its gutter's number, its
/// sign and its text read, a fold as how many lines it folds, a file's head
/// as its path and how many changes show.
List<String> codeShown(WidgetTester tester) {
  final rows = inReviewCode(
    find.byWidgetPredicate(
      (widget) =>
          widget is ReviewLineRow ||
          widget is ReviewFoldRow ||
          widget is ReviewHeadRow,
    ),
  );
  return [
    for (var at = 0; at < rows.evaluate().length; at++)
      _textsOf(tester, rows.at(at)),
  ];
}

/// The line row of the code reading [text].
Finder codeLine(String text) => inReviewCode(
  find.ancestor(of: find.text(text), matching: find.byType(ReviewLineRow)),
);

/// How the line reading [text] is drawn: whether its change is marked,
/// whether it's the change in front of you, and whether its gutter is
/// ringed.
ReviewLineRow lineRowOf(WidgetTester tester, String text) =>
    tester.widget<ReviewLineRow>(codeLine(text));

/// The numbers of the lines whose gutter is ringed, in their order.
List<int?> ringedLines(WidgetTester tester) => [
  for (final row in tester.widgetList<ReviewLineRow>(
    inReviewCode(find.byType(ReviewLineRow)),
  ))
    if (row.ringed) row.row.line.number,
];

/// The pill at the code's foot, and what it reads, as `1 of 2`.
Finder get reviewPill => inReview(find.byType(ReviewPill));
String pillOf(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: reviewPill,
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && widget.textSpan != null,
        ),
      ),
    )
    .textSpan!
    .toPlainText();

/// The change's box on the line reading [text], its change's first.
Finder boxOn(String text) => find.descendant(
  of: codeLine(text),
  matching: find.bySemanticsLabel(RegExp(r'^(Mark reviewed|Reviewed)$')),
);

/// How opaque the line reading [text] is drawn, through every fade between
/// its text and the code.
double lineOpacityOf(WidgetTester tester, String text) {
  var opacity = 1.0;
  tester.element(inReviewCode(find.text(text))).visitAncestorElements((
    ancestor,
  ) {
    final widget = ancestor.widget;
    if (widget is Opacity) opacity *= widget.opacity;
    return widget is! ReviewCode;
  });
  return opacity;
}

/// The bar's Since your review, with how many commits came since.
Finder get sinceLens =>
    inReview(find.bySemanticsLabel(RegExp('^Since your review')));

// The review on the phone (A103).

/// Opens Design pages on the phone, on [backend], and taps the review's
/// card's Open review, which opens the review full screen on its list, and
/// waits out what that moves.
Future<void> openReviewOnPhone(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, ReviewPage.chat.id);
  await tester.tap(find.text('Open review'));
  await letPageSettle(tester);
}

/// Taps the review's row reading [name] in its list on the phone, which
/// opens its code there, and waits out what that moves.
Future<void> openOnPhone(WidgetTester tester, String name) async {
  await tester.tap(inReviewList(find.text(name)));
  await letPageSettle(tester);
}

/// The review's code on the phone, and what [finder] finds in it.
Finder get phoneCode => inReview(find.byType(ReviewPhoneCode));
Finder inPhoneCode(Finder finder) =>
    find.descendant(of: phoneCode, matching: finder);

/// The phone's line of the code reading [text], and its text.
Finder phoneLine(String text) => inPhoneCode(
  find.ancestor(of: find.text(text), matching: find.byType(ReviewPhoneLine)),
);
Finder phoneText(String text) => inPhoneCode(find.text(text));

/// The sheet the review's threads and a new note come up in on the phone,
/// and what [finder] finds in it.
Finder get reviewSheet => inReview(find.bySemanticsLabel("The page's sheet"));
Finder inReviewSheet(Finder finder) =>
    find.descendant(of: reviewSheet, matching: finder);
