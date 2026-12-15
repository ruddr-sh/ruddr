import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/review_conversation.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'pages.dart' show letPageSettle;
import 'descendant.dart';
import 'reviews.dart';

// A PR's review's own parts (S258; A190): Conversation in its list and in
// the code's place, and Post review on its head and its sheet.

/// Conversation's row in the review's list.
Finder get conversationRow => inReviewList(find.text('Conversation'));

/// The PR's Conversation in the code's place, and what [finder] finds in
/// it.
Finder get conversation => inReview(find.byType(ReviewConversation));
Finder inConversation(Finder finder) =>
    descendant(of: conversation, matching: finder);

/// Clicks Conversation in the review's list, and waits out what that moves.
Future<void> openConversation(WidgetTester tester) async {
  await tester.tap(conversationRow);
  await letPageSettle(tester);
}

/// Post review on the review's head.
Finder get postOnHead => find.descendant(
  of: inReview(find.byType(PageBar)),
  matching: find.widgetWithText(Button, PostReviewSheet.title),
);

/// Post review at your review's foot in Conversation.
Finder get postInConversation =>
    inConversation(find.widgetWithText(Button, PostReviewSheet.title));

/// Post's sheet, and what [finder] finds in it.
Finder get postSheet => find.byType(PostReviewSheet);
Finder inPostSheet(Finder finder) =>
    descendant(of: postSheet, matching: finder);

/// Post review on Post's sheet, which sends it.
Finder get postOnSheet =>
    inPostSheet(find.widgetWithText(Button, PostReviewSheet.title));

/// Clicks Post review on the review's head, and waits out what that moves,
/// the sheet read.
Future<void> openPostSheet(WidgetTester tester) async {
  await tester.tap(postOnHead);
  await letPageSettle(tester);
}

/// The tops of what [finders] find, each one widget, in their order.
List<double> topsOf(WidgetTester tester, List<Finder> finders) => [
  for (final finder in finders) tester.getTopLeft(finder).dy,
];
