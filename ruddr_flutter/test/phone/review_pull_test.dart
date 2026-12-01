import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A PR's review on the phone (S258; A190; review.md, *The phone*: "Post
// review has the same sheet"): Conversation first in its list, opening in
// the code's place, and Post review at its list's foot, whose sheet lists
// what leaves in order, as on the desktop.

/// Post review at the phone's list's foot.
Finder get postAtFoot =>
    inReview(find.widgetWithText(Button, PostReviewSheet.title));

void main() {
  group("Given the phone's review of PR #212, your summary and a comment on lines 42 to 43 drafted, "
      "and Post's sheet holding two comments on lines and a reply,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PullReview.summaryAsked,
          PullReview.summaryDrafted,
          PullReview.lineDrafted,
        ],
        sheet: PullReview.sheetOf(),
      ),
    );

    testWidgets(
      'when Post review at its list\'s foot is tapped, '
      'then its sheet lists the comment on lines 12 to 13, the one on lines 42 to 43, then the reply, in that order.',
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(postAtFoot);
        await letPageSettle(tester);

        final tops = topsOf(tester, [
          inPostSheet(
            find.textContaining('Watch the pick here', findRichText: true),
          ),
          inPostSheet(
            find.textContaining('Return before keeping it', findRichText: true),
          ),
          inPostSheet(
            find.textContaining(
              'a second pick of the same model',
              findRichText: true,
            ),
          ),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );

    testWidgets(
      "when Post review at its list's foot is tapped, and then Post review on its sheet, "
      "then the review is posted once, with the sheet's stamp.",
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await tester.tap(postAtFoot);
        await letPageSettle(tester);

        await tester.tap(postOnSheet);
        await letPageSettle(tester);

        expect(
          [for (final post in backend.reviewsPosted) post.stamp],
          ['stamp-212'],
        );
      },
    );

    testWidgets(
      "when Post review at its list's foot is tapped, its summary tapped and the keyboard takes 320 points of a 360 by 640 phone, "
      "then the sheet's Post review stands above the keyboard.",
      (tester) async {
        await openReviewOnPhone(tester, backend, size: const Size(360, 640));
        await tester.tap(postAtFoot);
        await letPageSettle(tester);

        await tester.tap(inPostSheet(find.byType(EditableText)));
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        addTearDown(tester.view.resetViewInsets);
        await letPageSettle(tester);

        expect(
          tester.getBottomLeft(postOnSheet).dy,
          lessThanOrEqualTo(640 - 320),
        );
      },
    );

    testWidgets(
      "when Conversation is tapped in its list, and tvaldez's link to lines 42 to 43, "
      "then the phone's code shows the picker's line 42.",
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openConversation(tester);

        final link = inConversation(
          find.textContaining('Lines 42–43', findRichText: true),
        );
        await tester.ensureVisible(link);
        await tester.tap(link);
        await letPageSettle(tester);

        expect(phoneLine('    if (model == state) return;'), findsOneWidget);
      },
    );

    testWidgets(
      'when Conversation is tapped in its list, '
      "then fxschwartz's description, tvaldez's review and the comment stand in that order.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await openConversation(tester);

        final tops = topsOf(tester, [
          inConversation(
            find.textContaining('keeps the model you pick', findRichText: true),
          ),
          inConversation(
            find.textContaining('One question on the pick', findRichText: true),
          ),
          inConversation(
            find.textContaining('Answered on the lines', findRichText: true),
          ),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );
  });
}
