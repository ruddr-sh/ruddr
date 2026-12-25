import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show KindEdge;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/keys.dart' show findTip;
import '../support/pages.dart' show letPageSettle, theSheet;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sheet_pulls.dart' show scrollTo;
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_phone_test.dart' show phoneThreads;
import 'sheet_pulls_down_test.dart' show longThreadBackend, showN4;

// A thread whole on the phone's sheet is its card with no box of its own
// (A534): its head stays over its messages as they scroll, as the card's
// does (L170), and a review's keeps its kind's colour at its left side
// (review-r6/p3 A). What it says over a page, a file and a review is held
// by test/shell/page_threads_one_view_test.dart.

/// The colour the left side of the thread in the review's sheet stands in.
Color? edgeInSheet(WidgetTester tester) =>
    tester.widget<KindEdge>(inReviewSheet(find.byType(KindEdge))).edge;

void main() {
  readsSemantics();

  testWidgets(
    "Given n4's thread of thirty paragraphs whole in the page's sheet on the phone, "
    'when it is scrolled to its foot, '
    'then its Resolve stays in sight over its messages.',
    (tester) async {
      await showN4(tester, longThreadBackend());

      await scrollTo(tester, theSheet, 1);

      expect(
        find
            .descendant(of: theSheet, matching: findTip('Resolve'))
            .hitTestable(),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given your note on the review's lines 42 to 43 on the phone, "
      "when it is opened whole from its list's Threads, "
      "then its left side stands in a note's pink (review-r6/p3 A).", (
    tester,
  ) async {
    await openReviewOnPhone(
      tester,
      ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
    );
    await tester.tap(phoneThreads);
    await letPageSettle(tester);

    await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
    await letPageSettle(tester);

    expect(edgeInSheet(tester), Palette.of(tester.element(reviewSheet)).kind3);
  });

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, "
    "when it is opened whole from its list's Threads, "
    "then its left side stands in GitHub's blue (review-r6/p3 A).",
    (tester) async {
      await openReviewOnPhone(tester, PullReview.backend());

      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      expect(
        edgeInSheet(tester),
        Palette.of(tester.element(reviewSheet)).github,
      );
    },
  );
}
