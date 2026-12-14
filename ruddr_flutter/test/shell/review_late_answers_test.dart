import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart';

import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_code_test.dart' show pickFirst;
import 'review_details_test.dart' show detailsBackend, line42;
import 'review_fold_test.dart' show allOfTheFold, buttonOf, theFold;

// The review's reads land only under the view they were asked under (A144;
// SPEC §12.5; A136's flags): a definition still on its way as Space goes on,
// or as a click outside closes it, opens over nothing, the one a click
// outside closes folding back first; a name with nothing to show changes
// what the review shows as it closes, as Close does; and a fold's lines
// read at an older head say nothing at the new one.

/// Where `model` is on the picker's line 42, whose definition the peek asks.
const modelOn42 = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 42,
  start: 8,
);

/// Where `state` is on the picker's line 42, which its language defines
/// nowhere.
const stateOn42 = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 42,
  start: 17,
);

/// The review's view's one count now ([ReviewPlace.view]).
int viewOf(WidgetTester tester) =>
    containerOf(tester).read(reviewPlaceProvider(ReviewPage.id)).view;

void main() {
  testWidgets(
    "Given the picker's review given the window, its language slow to tell where model on line 42 is defined, "
    'when the code is clicked, model on line 42 is clicked with Ctrl held, Space is pressed, and the definition then comes, '
    'then no definition stands open over the change Space went on to.',
    (tester) async {
      final backend = detailsBackend();
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      backend.reviewLanguageHeld[modelOn42] = held.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(inReviewCode(find.text(pickFirst)));
      await tester.pump();
      await ctrlClickWord(tester, line42, 'model');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await letPageSettle(tester);
      held.complete();
      await letPageSettle(tester);

      expect(theDefinition, findsNothing);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language slow to tell where model on line 42 is defined, "
    'when model on line 42 is clicked with Ctrl held and the code outside its definition is clicked, '
    'then the definition still stands the next frame, folding back.',
    (tester) async {
      final backend = detailsBackend();
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      backend.reviewLanguageHeld[modelOn42] = held.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClickWord(tester, line42, 'model');
      await letPageSettle(tester);
      await tester.tap(inReviewCode(find.text(pickFirst)));
      await tester.pump();

      expect(theDefinition, findsOneWidget);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language slow to tell where model on line 42 is defined, "
    'when model on line 42 is clicked with Ctrl held, the code outside its definition is clicked, and the definition then comes, '
    'then the definition that stood as it was clicked stands no more.',
    (tester) async {
      final backend = detailsBackend();
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      backend.reviewLanguageHeld[modelOn42] = held.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClickWord(tester, line42, 'model');
      await letPageSettle(tester);
      final stood = theDefinition.evaluate().length;
      await tester.tap(inReviewCode(find.text(pickFirst)));
      await letPageSettle(tester);
      held.complete();
      await letPageSettle(tester);

      expect(
        (stood: stood, stands: theDefinition.evaluate().length),
        (stood: 1, stands: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, the server slow to read its fold's lines, "
    "when the fold's All 26 lines is clicked, the review comes at its third head, and the read then fails, "
    'then the fold says nothing of its read failing.',
    (tester) async {
      final backend = ReviewPage.backend();
      final read = Completer<void>();
      addTearDown(() {
        if (!read.isCompleted) read.complete();
      });
      backend.reviewLinesHeld = read.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(allOfTheFold);
      await tester.pump();
      backend.tellReview(ReviewPage.atThird());
      await letPageSettle(tester);
      read.completeError(const Refused('the review has no such head'));
      await letPageSettle(tester);

      expect(
        (
          read: backend.reviewLinesRead.length,
          failed: find.text("Couldn't read 26 lines").evaluate().length,
        ),
        (read: 1, failed: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker removed, its lines 10 and 15 taken out, the server slow to read its fold's lines, "
    "when the fold of its 4 lines between them is clicked, main moves the review's base on, its head as it was, and the read then fails, "
    'then the fold says nothing of its read failing.',
    (tester) async {
      ReviewChange removed(int line, String text) => ReviewChange(
        id: 'removed-$line',
        oldStart: line,
        oldCount: 1,
        newStart: 0,
        newCount: 0,
        lines: [
          ReviewLine(kind: ReviewLineKind.removed, oldLine: line, text: text),
        ],
      );
      final review = ReviewPage.reviewOf(
        files: [
          ReviewFile(
            path: ReviewPage.picker,
            status: ReviewFileStatus.removed,
            changes: [
              removed(10, 'removed first'),
              removed(15, 'removed last'),
            ],
          ),
        ],
      );
      final backend = ReviewPage.backend(review: review);
      final read = Completer<void>();
      addTearDown(() {
        if (!read.isCompleted) read.complete();
      });
      backend.reviewLinesHeld = read.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(buttonOf(theFold, '4 lines'));
      await tester.pump();
      backend.tellReview(
        Review(
          page: review.page,
          branch: review.branch,
          baseBranch: review.baseBranch,
          base: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          head: review.head,
          state: review.state,
          files: review.files,
          commits: review.commits,
        ),
      );
      await letPageSettle(tester);
      read.completeError(const Refused('the review has no such base'));
      await letPageSettle(tester);

      expect(
        (
          read: backend.reviewLinesRead.join(', '),
          failed: find.text("Couldn't read 4 lines").evaluate().length,
        ),
        (read: '${ReviewPage.picker} base 11–14', failed: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language slow to say it defines state on line 42 nowhere, "
    'when state on line 42 is clicked with Ctrl held and the answer then comes, '
    'then the definition that stood says state has no definition, where it stood (A251).',
    (tester) async {
      final backend = detailsBackend();
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      backend.reviewLanguageHeld[stateOn42] = held.future;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClickWord(tester, line42, 'state');
      held.complete();
      await letPageSettle(tester);

      expect(
        (
          peek: theDefinition.evaluate().length,
          none: find
              .descendant(
                of: theDefinition,
                matching: find.text('state has no definition'),
              )
              .evaluate()
              .length,
        ),
        (peek: 1, none: 1),
      );
    },
  );
}
