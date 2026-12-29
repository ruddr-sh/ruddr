import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show Review;

import '../support/begun_in_review.dart';
import '../support/cut_off.dart' show SendsOnDevice, closeWindow;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'code_hold_test.dart' show holdOn, lift;

// A note begun on a review's lines keeps its place by their words on the
// phone too (A639), its box in the sheet.

const words = 'Why here?';

void main() {
  readsSemantics();

  group(
    "Given a note begun on the line 42 that the picker's second commit put in, and Ruddr closed on the phone,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = ReviewPage.backend(review: pickerAtSecond);
        sends = SendsOnDevice();
      });

      Future<void> given(WidgetTester tester) async {
        await openRuddrOnReviewOnPhone(tester, backend, sends);
        await openOnPhone(tester, 'picker.dart');
        await lift(tester, await holdOn(tester, phoneText(addedLine42.trim())));
        await tester.enterText(inReviewSheet(find.byType(EditableText)), words);
        await tester.pump(const Duration(seconds: 1));
        await closeWindow(tester);
      }

      Future<void> openAgainOn(WidgetTester tester, Review since) async {
        backend.tellReview(since);
        await openRuddrOnReviewOnPhone(tester, backend, sends);
        await settle(tester);
      }

      testWidgets(
        'when a third commit writes three lines over it, and Ruddr is opened again, '
        "then its sheet says line 45, where that line is.",
        (tester) async {
          await given(tester);

          await openAgainOn(tester, threeOverThePick);

          expect(saidOn(tester, reviewSheet), 'picker.dart 45');
        },
      );

      testWidgets(
        'when a third commit writes that line anew, and Ruddr is opened again, '
        "then its sheet says it's outdated.",
        (tester) async {
          await given(tester);

          await openAgainOn(tester, line42Rewritten);

          expect(saidOn(tester, reviewSheet), 'picker.dart 42 · outdated');
        },
      );
    },
  );

  testWidgets(
    "Given the picker's line 13 as its second commit has it, line 15 in the review since, and History open on that commit on the phone, "
    'when a finger is held on it there and lifted, '
    "then the new note's sheet says line 13, the one you read.",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: rebasedOnTwoLines,
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      await lift(
        tester,
        await holdOn(
          tester,
          historyLine('    return ModelList(models, picked: picked);'),
        ),
      );

      expect(saidOn(tester, reviewSheet), 'picker.dart 13');
    },
  );
}
