import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_presses_test.dart' show letServer, press, toastSays;

// What you mark reviewed shows from the frame you mark it (A519), whatever
// it is: a file, a commit, a change or a test. The mark, the list's counts
// and the bar's stand as the server will tell them; one it refuses comes
// back, the toast saying what you pressed over its words; and one lost with
// the connection goes again once the server is reached.

void main() {
  readsSemantics();

  group(
    "Given the picker's review given the window, picker.dart picked in its list, its 2 changes of 3 to review, the server holding what you press, with reduced motion,",
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() => backend = ReviewPage.backend());

      Future<void> open(WidgetTester tester) async {
        setReducedMotion(tester);
        held = holdPageActs(backend);
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
      }

      /// The head's mark, and what the list says is left to review.
      (String?, String) reads(WidgetTester tester) =>
          (headMarkSays(tester), progressShown(tester).words);

      testWidgets(
        'when Mark file reviewed is clicked, '
        'then in the frame after, its mark is the green check, and 1 change is left to review.',
        (tester) async {
          await open(tester);

          await press(tester, headMark);

          expect(reads(tester), (
            'Mark file not reviewed, a green check',
            '1 change to review',
          ));
        },
      );

      testWidgets('when Mark file reviewed is clicked and the server takes it, '
          'then its mark is the green check still, and 1 change is left.', (
        tester,
      ) async {
        await open(tester);
        await press(tester, headMark);

        await letServer(tester, held);

        expect(reads(tester), (
          'Mark file not reviewed, a green check',
          '1 change to review',
        ));
      });

      testWidgets(
        'when Mark file reviewed is clicked and the server refuses it, '
        "then it reads Mark file reviewed again, 3 changes left, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('The review is closed.');
          await open(tester);
          await press(tester, headMark);

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(reads(tester), (
            'Mark file reviewed, in words',
            '3 changes to review',
          ));
          expect(toastSays(tester), [
            'Mark file reviewed',
            'The review is closed.',
          ]);
        },
      );

      testWidgets(
        'when Mark file reviewed is clicked, and its green check before the server answers, and it takes both, '
        'then its mark reads Mark file reviewed, each asked in turn.',
        (tester) async {
          await open(tester);

          await press(tester, headMark);
          await press(tester, headMark);
          await letServer(tester, held);

          expect(reads(tester), (
            'Mark file reviewed, in words',
            '3 changes to review',
          ));
          expect(wholesAsked(backend), [
            'file picker.dart, 2',
            'file picker.dart, 2, taken back',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given the review given the window, its first commit's changes made the lens from History, the server holding what you press, with reduced motion, "
    'when Mark commit reviewed is clicked, '
    'then in the frame after, its mark is the green check.',
    (tester) async {
      setReducedMotion(tester);
      final backend = ReviewPage.backend();
      holdPageActs(backend);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await reviewCommitOf(tester, 'Pick a model by its name');

      await press(tester, headMark);

      expect(headMarkSays(tester), 'Mark commit not reviewed, a green check');
    },
  );

  group(
    'Given a review whose tests add six and reword one, given the window, the server holding what you press, with reduced motion,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() => backend = TestsPage.backend());

      Future<void> open(WidgetTester tester) async {
        setReducedMotion(tester);
        held = holdPageActs(backend);
        await openTestsExpanded(tester, backend);
      }

      /// What the group with nothing picked reads as: its row, or the fold
      /// of its two tests reviewed.
      ({int group, int reviewed}) reads() => (
        group: testRow(TestsPage.nothingPicked).evaluate().length,
        reviewed: testRow('2 tests reviewed').evaluate().length,
      );

      testWidgets(
        'when Tests is clicked and the mark of the group with nothing picked is clicked, '
        'then in the frame after, the group and its two tests fold into one line, 2 tests reviewed.',
        (tester) async {
          await open(tester);

          await press(tester, markOf(TestsPage.nothingPicked));
          await tester.pump();

          expect(reads(), (group: 0, reviewed: 1));
        },
      );

      testWidgets(
        'when Tests is clicked, the mark of the group with nothing picked is clicked and the server takes it, '
        'then the group and its two tests are the one line still, 2 tests reviewed.',
        (tester) async {
          await open(tester);
          await press(tester, markOf(TestsPage.nothingPicked));

          await letServer(tester, held);

          expect(reads(), (group: 0, reviewed: 1));
        },
      );

      testWidgets(
        'when Tests is clicked, the mark of the group with nothing picked is clicked and the server refuses it, '
        "then the group stands again, not reviewed, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('The review is closed.');
          await open(tester);
          await press(tester, markOf(TestsPage.nothingPicked));

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(reads(), (group: 1, reviewed: 0));
          expect(toastSays(tester).last, 'The review is closed.');
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, picker.dart picked in its list, its server out of reach, "
    'when Mark file reviewed is clicked, and the server is reached again, '
    'then its mark is the green check all along, and the server has both its changes marked.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      losePageActs(backend);
      await letPageSettle(tester);

      await pressHeadMark(tester);
      final meanwhile = headMarkSays(tester);
      takePageActsAgain(backend);
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        [meanwhile, headMarkSays(tester)],
        [
          'Mark file not reviewed, a green check',
          'Mark file not reviewed, a green check',
        ],
      );
      expect(progressShown(tester).words, '1 change to review');
    },
  );
}
