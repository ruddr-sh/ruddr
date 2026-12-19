import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide, ReviewGroup;

import '../shell/review_waiting_file_test.dart'
    show pickerRows, replyOf, viewWith;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A file under Waiting on you on the phone (A215; the coordinator's answer,
// 2026-12-04): its row opens the file at its first thread that waits on
// you, that thread's sheet over its lines, as a pick of the thread does; one
// outdated, in the sheet alone (review.md, *The phone*).

/// The picker's line 42, the first of your note's.
const line42 = '    if (model == state) return;';

void main() {
  readsSemantics();

  testWidgets(
    "Given the review open on the phone, the picker under Waiting on you for its agent's answer to your note on its lines 42 to 43, which you haven't read, "
    'when its row under Waiting on you is tapped, '
    "then the code shows the picker at line 42, and the sheet comes up on your note's thread over it.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          view: viewWith(
            [
              ReviewPage.note,
              replyOf('n1', 'n2', 'Yes: it returns first now.'),
            ],
            {'n1'},
          ),
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
          ),
        ),
      );

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(
        (
          line42: tester
              .getRect(phoneCode)
              .overlaps(tester.getRect(phoneLine(line42.trimLeft()))),
          thread: inReviewSheet(
            find.textContaining(ReviewPage.note.words!),
          ).evaluate().length,
        ),
        (line42: true, thread: 1),
      );
    },
  );

  testWidgets(
    "Given the review open on the phone, the picker under Waiting on you for its agent's answer to your note on its line 12 as the first commit wrote it, which you haven't read, the agent having resolved the note, and the second commit having changed the line since, "
    'when its row under Waiting on you is tapped, '
    "then the sheet comes up on your note's thread over the list, which stays.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          view: viewWith(
            [
              ReviewPage.changedNote,
              replyOf('n1', 'n2', 'Done in c2c2c2c.'),
              PageEntry(
                kind: PageEntryKind.resolve,
                at: DateTime(2026, 11, 6, 14, 1),
                note: 'n1',
                upTo: 2,
              ),
            ],
            {'n1'},
          ),
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              pickerGroup: ReviewGroup.waitingOnYou,
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(
        (
          thread: inReviewSheet(
            find.textContaining(ReviewPage.changedNote.words!),
          ).evaluate().length,
          list: reviewList.evaluate().length,
          code: phoneCode.evaluate().length,
        ),
        (thread: 1, list: 1, code: 0),
      );
    },
  );
}
