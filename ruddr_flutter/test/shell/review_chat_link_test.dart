import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/thread.dart' show PageLine;
import 'package:ruddr_flutter/src/shell/page_card.dart' show PageLineView;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_itself_test.dart' show itselfRow;

// L347: a note's line in the chat opens its thread by the one path a row of
// Threads opens it by (review.md, *The chat*: each of its lines opens its
// thread in the page), so that it does all the row does: its card shows,
// the list beside the chat folding away, in an open review and a closed
// one (review/p7 A).

/// The notes whose threads you're in in the review, their cards in their
/// rings, by their ids, in order: every thread not resolved stands open
/// (review-threads/p1 A), the one you opened in its ring.
String cardsIn(WidgetTester tester) => [
  for (final card in tester.widgetList<NoteCard>(
    inReview(find.byType(NoteCard)),
  ))
    if (card.focused) card.thread.note!.id,
].join(', ');

/// The words [link] that link to its thread in [line]'s row in Design
/// pages' chat, which a click opens it by.
FinderBase<TextRangeContext> linkIn(PageLine line, String link) =>
    find.textRange.ofSubstring(
      link,
      descendentOf: find.byWidgetPredicate(
        (widget) => widget is PageLineView && widget.line.id == line.id,
      ),
    );

void main() {
  group(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43, then your note on the review itself, and none of its code, both notes' lines in Design pages' chat, "
    'and the review docked beside its chat, your note on the picker read from its row in Threads, and the list shown again with its button,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.itselfNote,
            PullReview.closeAs(ReviewClose.merged),
          ]),
          lines: [ReviewPage.noteLine, ReviewPage.itselfLine],
        ),
      );

      /// The Given's review, docked, your note on the picker read and the
      /// list shown again.
      Future<void> readNoteAndShowList(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await tester.tap(
          inReviewList(find.textContaining(ReviewPage.note.words!)),
        );
        await letPageSettle(tester);
        await showReviewList(tester);
      }

      testWidgets(
        "when your note on the review itself's line is clicked in the chat, "
        "then its card stands in the code's place, the list folded away.",
        (tester) async {
          await readNoteAndShowList(tester);

          await tester.tapOnText(linkIn(ReviewPage.itselfLine, 'the review'));
          await letPageSettle(tester);

          expect(
            (cards: cardsIn(tester), list: reviewList.evaluate().length),
            (cards: ReviewPage.itselfNote.id, list: 0),
          );
        },
      );

      testWidgets(
        "when your note on the review itself's row is clicked in Threads, "
        "then its card stands in the code's place, the list folded away.",
        (tester) async {
          await readNoteAndShowList(tester);

          await tester.tap(itselfRow);
          await letPageSettle(tester);

          expect(
            (cards: cardsIn(tester), list: reviewList.evaluate().length),
            (cards: ReviewPage.itselfNote.id, list: 0),
          );
        },
      );
    },
  );

  group(
    "Given the review, your note on the removed line 12, then your note on the picker's lines 42 to 43, both notes' lines in Design pages' chat, "
    'and the review docked beside its chat, your note on line 12 read from its row in Threads, and the list shown again with its button,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.removedNote, ReviewPage.note]),
          lines: [
            PageLine(
              id: 'page:7:n4',
              at: DateTime(2026, 11, 6, 13, 58),
              page: ReviewPage.id,
              entry: ReviewPage.removedNote,
            ),
            ReviewPage.noteLine,
          ],
        ),
      );

      /// The Given's review, docked, your note on line 12 read and the list
      /// shown again.
      Future<void> readNoteAndShowList(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showReviewList(tester);
        await tester.tap(threadsKey);
        await letPageSettle(tester);
        await tester.tap(
          inReviewList(find.textContaining(ReviewPage.removedNote.words!)),
        );
        await letPageSettle(tester);
        await showReviewList(tester);
      }

      testWidgets(
        "when your note on lines 42 to 43's line is clicked in the chat, "
        'then its card shows under its lines, the list folded away.',
        (tester) async {
          await readNoteAndShowList(tester);

          await tester.tapOnText(
            linkIn(ReviewPage.noteLine, 'picker.dart 42–43'),
          );
          await letPageSettle(tester);

          expect(
            (cards: cardsIn(tester), list: reviewList.evaluate().length),
            (cards: ReviewPage.note.id, list: 0),
          );
        },
      );

      testWidgets(
        "when your note on lines 42 to 43's row is clicked in Threads, "
        'then its card shows under its lines, the list folded away.',
        (tester) async {
          await readNoteAndShowList(tester);

          await tester.tap(
            inReviewList(find.textContaining(ReviewPage.note.words!)),
          );
          await letPageSettle(tester);

          expect(
            (cards: cardsIn(tester), list: reviewList.evaluate().length),
            (cards: ReviewPage.note.id, list: 0),
          );
        },
      );
    },
  );
}
