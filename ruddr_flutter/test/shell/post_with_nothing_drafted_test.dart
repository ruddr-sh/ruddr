import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewVerdict;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftSummaryButton;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/begun.dart' show heldIn;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_comment.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Post review on somebody else's pull request with nothing drafted (A784;
// design page 153): its card opens, so that you can approve at once, Draft
// comment in its summary's box. On yours it stays faded.

/// Draft comment, in the summary's box on Post review's card.
Finder get draftOnCard =>
    inPostSheet(find.widgetWithText(Button, DraftSummaryButton.label));

/// The words of the card's summary.
String summaryIn(WidgetTester tester) =>
    heldIn(tester, inPostSheet(find.byType(EditableText)));

/// The review's agent drafts its summary, asked for on the card: its thread
/// holds it, and what Post would send.
void summaryComes(FakeBackend backend, {required String login}) {
  backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
    login: login,
    comments: const [],
    replies: const [],
    summary: PullReview.summaryDrafted.words,
  );
  backend.tellPage(
    ReviewPage.id,
    ReviewPage.viewOf([PullReview.summaryAsked, PullReview.summaryDrafted]),
  );
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review, fxschwartz's, you signed in as you-there and nothing of yours drafted,",
    () {
      late FakeBackend backend;

      setUp(() => backend = answering());

      Future<void> opensCard(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);
      }

      testWidgets(
        'when Post review is clicked, Approve picked on its card and Post review clicked there, '
        'then your approval goes, with no words and no comment.',
        (tester) async {
          await opensCard(tester);

          await tester.tap(inPostSheet(find.text('Approve')));
          await letPageSettle(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.verdict, post.summary),
            ],
            [(ReviewVerdict.approve, '')],
          );
        },
      );

      testWidgets('when Post review is clicked, '
          "then Draft comment stands in its summary's empty box.", (
        tester,
      ) async {
        await opensCard(tester);

        expect(
          (summary: summaryIn(tester), drafts: draftOnCard.evaluate().length),
          (summary: '', drafts: 1),
        );
      });

      testWidgets('when Post review is clicked, and Draft comment on its card, '
          "then the review's agent is asked for its summary.", (tester) async {
        await opensCard(tester);

        await tester.tap(draftOnCard);
        await letPageSettle(tester);

        expect(
          [
            for (final (page, entry) in backend.pageNotes)
              (page, entry.kind, entry.path, entry.asksDraft),
          ],
          [(ReviewPage.id, PageEntryKind.note, 'summary', true)],
        );
      });

      testWidgets(
        'when Post review is clicked, and the summary its agent drafts comes while its card is open, '
        "then it's in the box, and Draft comment is gone.",
        (tester) async {
          await opensCard(tester);

          summaryComes(backend, login: 'you-there');
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(
            (summary: summaryIn(tester), drafts: draftOnCard.evaluate().length),
            (summary: PullReview.summaryDrafted.words, drafts: 0),
          );
        },
      );

      testWidgets(
        'when Post review is clicked, Ready to land. written on its card, and the summary its agent drafts comes, '
        'then the box holds yours.',
        (tester) async {
          await opensCard(tester);
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'Ready to land.',
          );
          await letPageSettle(tester);

          summaryComes(backend, login: 'you-there');
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(summaryIn(tester), 'Ready to land.');
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, your own as fxschwartz, nothing drafted, "
    'when it opens given the window, '
    'then Post review takes no click.',
    (tester) async {
      await startWithReview(tester, answering(login: 'fxschwartz'));

      await openReviewExpanded(tester);

      expect(tester.widget<Button>(postOnHead).onPressed, isNull);
    },
  );
}
