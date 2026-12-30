import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;

import '../shell/posted_comment_test.dart' show commentIn;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_pull_test.dart' show postAtFoot;

// On the phone, a comment you post with your review stays in its thread too
// (A724), whose tests on the desktop are in test/shell/posted_comment_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review open on the phone, the comment its agent drafted in your note's thread on the picker's lines 42 to 43, "
    "when Post review is tapped at its list's foot and on its sheet, and then the note's row in Threads, "
    "then the page's sheet holds the comment, once, on GitHub, a draft no more (A724).",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const [], login: 'you-there'),
          sheet: PullReview.sheetOf(
            comments: const [
              ReviewPostComment(
                note: 'n1',
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                body:
                    'Return before keeping it, so a second pick keeps nothing.',
              ),
            ],
            replies: const [],
            summary: null,
          ),
        ),
      );

      await tester.tap(postAtFoot);
      await letPageSettle(tester);
      await tester.tap(postOnSheet);
      await letPageSettle(tester);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(
          find.textContaining('Return before keeping it?', findRichText: true),
        ),
      );
      await letPageSettle(tester);

      expect(commentIn(tester, inReviewSheet(find.byType(SheetThread))), (
        words: 1,
        drafts: 0,
        marks: 'on GitHub',
      ));
    },
  );
}
