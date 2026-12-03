import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show DraftCommentChip, SheetGitHubThread, ThreadDraft;

import '../shell/review_notes_test.dart' show line42;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A PR's threads on GitHub on the phone (A197; review.md, *The phone*: "a
// tap on ringed lines opens their thread as the phone's sheet, with reply,
// Resolve and Draft comment"): the same thread as on the desktop, in the
// page's sheet.

/// The GitHub thread the sheet shows, and what [finder] finds in it.
Finder get sheetGitHubThread => inReviewSheet(find.byType(SheetGitHubThread));
Finder inSheetThread(Finder finder) =>
    find.descendant(of: sheetGitHubThread, matching: finder);

void main() {
  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then the sheet comes up on the thread, tvaldez's comment on GitHub, with Draft comment under its box.",
        (tester) async {
          await openReviewOnPhone(tester, PullReview.backend());

          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              comment: inSheetThread(
                find.textContaining(
                  'Why return when the model is picked already?',
                  findRichText: true,
                ),
              ).evaluate().length,
              onGitHub: inSheetThread(find.text('on GitHub')).evaluate().length,
              draft: inReviewSheet(
                find.text(DraftCommentChip.label),
              ).evaluate().length,
            ),
            (comment: 1, onGitHub: 1, draft: 1),
          );
        },
      );

      testWidgets('when the picker and its lines 42 to 43 are tapped, '
          "then the sheet comes up on tvaldez's thread.", (tester) async {
        await openReviewOnPhone(tester, PullReview.backend());
        await openOnPhone(tester, 'picker.dart');

        await tester.tap(phoneLine(line42.trimLeft()));
        await letPageSettle(tester);

        expect(sheetGitHubThread, findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, your note on the picker's lines 42 to 43 and the comment its agent drafted on them, "
    "when its list's Threads and the note's row are tapped, "
    'then the sheet shows the draft as your comment, drafted by its agent, and Drafted under its box.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: [ReviewPage.note, PullReview.lineDrafted]),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(
          find.textContaining('Return before keeping it?', findRichText: true),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          draft: find
              .descendant(
                of: inReviewSheet(find.byType(ThreadDraft)),
                matching: find.textContaining('your comment, drafted by '),
              )
              .evaluate()
              .length,
          drafted: inReviewSheet(
            find.text(DraftCommentChip.draftedLabel),
          ).evaluate().length,
        ),
        (draft: 1, drafted: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub waiting on you, and your note on the picker's lines 12 to 13, answered, "
    "when its list's Threads, your note's row and the thread after on its sheet are tapped, "
    "then the sheet shows tvaldez's thread.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n1',
              note: 'n1',
              words: 'Why watch the pick here?',
              path: '${ReviewPage.picker}:12-13',
              address: ReviewPage.second,
            ),
          ],
        ),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Lines 12–13  picker.dart')));
      await letPageSettle(tester);
      await tester.tap(inReviewSheet(find.byTooltip('The thread after')));
      await letPageSettle(tester);

      expect(sheetGitHubThread, findsOneWidget);
    },
  );
}
