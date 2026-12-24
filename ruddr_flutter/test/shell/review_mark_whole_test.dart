import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'team_review_test.dart' show openTeamReview;

// The whole of a file, a commit, a unit or a folder marked reviewed at once,
// and taken back (A504): from the mark at the end of the code's head, which is
// the green check once all of it is reviewed, and from the menu of its row in
// the list. The phone's are test/phone/review_mark_whole_test.dart's.

void main() {
  readsSemantics();

  group(
    "Given the picker's review given the window, picker.dart picked in its list, its 2 changes to review,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when it shows, "
          'then its head\'s mark reads Mark file reviewed, in words.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker.dart');

        expect(headMarkSays(tester), 'Mark file reviewed, in words');
      });

      testWidgets(
        'when Mark file reviewed is clicked, '
        'then its mark is the green check, which says Mark file not reviewed.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await pressHeadMark(tester);

          expect(headMarkSays(tester), 'Mark file not reviewed, a green check');
        },
      );

      testWidgets(
        'when Mark file reviewed is clicked, and then its green check, '
        'then the server took both, the second taking its marks back.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await pressHeadMark(tester);
          await pressHeadMark(tester);

          expect(
            [...wholesAsked(backend), headMarkSays(tester)],
            [
              'file picker.dart, 2',
              'file picker.dart, 2, taken back',
              'Mark file reviewed, in words',
            ],
          );
        },
      );

      testWidgets('when Mark file reviewed is clicked, '
          'then its words fade out as the green check fades in.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await tester.tap(headMark);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        final fades = [
          for (final mark in headMark.evaluate())
            tester
                .widget<FadeTransition>(
                  find
                      .ancestor(
                        of: find.byWidget(mark.widget),
                        matching: find.byType(FadeTransition),
                      )
                      .first,
                )
                .opacity
                .value,
        ];
        expect(fades, [inExclusiveRange(0, 1), inExclusiveRange(0, 1)]);
      });
    },
  );

  testWidgets(
    "Given the picker's review given the window, no file of it picked, its first to review, picker.dart, shown, "
    'when Mark file reviewed is clicked, '
    'then the next to review shows, picker_test.dart, with Mark file reviewed.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await pressHeadMark(tester);

      expect(
        [
          ...wholesAsked(backend),
          headMarkSays(tester),
          inReview(find.text('picker_test.dart')).evaluate().length > 1,
        ],
        ['file picker.dart, 2', 'Mark file reviewed, in words', true],
      );
    },
  );

  group(
    "Given the review given the window, its first commit's changes made the lens from History,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when Mark commit reviewed is clicked, and then its green check, '
        "then the server took both, the second taking the commit's marks back.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await reviewCommitOf(tester, 'Pick a model by its name');

          await pressHeadMark(tester);
          await pressHeadMark(tester);

          expect(wholesAsked(backend), [
            'commit a1a1a1a, 1',
            'commit a1a1a1a, 1, taken back',
          ]);
        },
      );
    },
  );

  group(
    "Given Sync v2's team's review given the window, S128 fixing round 1's findings with a change in each of two files, its row clicked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TeamReview.backend(review: TwoUnits.review()));

      testWidgets(
        'when Mark unit reviewed is clicked, and then its green check, '
        'then both its changes were marked, and then taken back.',
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text("S128 The server's timing tests hold")),
          );
          await letPageSettle(tester);

          await pressHeadMark(tester);
          await pressHeadMark(tester);

          expect(wholesAsked(backend), ['t1 t2, 2', 't1 t2, 2, taken back']);
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, none of its changes marked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when picker.dart's row is right-clicked, "
          'then its menu has Mark file reviewed alone.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await askRow(tester, treeRowOf('picker.dart'));

        expect(rowMenuSays(tester), ['Mark file reviewed']);
      });

      testWidgets(
        "when Mark folder reviewed is picked in the menu of lib/src/shell's row, "
        'then its 2 changes are marked, and it folds, as its check does.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await askRow(tester, treeRowOf('lib/src/shell'));

          await pickInRowMenu(tester, 'Mark folder reviewed');

          expect(
            (
              asked: wholesAsked(backend).join(' / '),
              tree: treeShown(tester).join(' / '),
            ),
            (
              asked: 'c1 c2, 2',
              tree:
                  'ruddr_flutter /   lib /   test/shell /     picker_test.dart',
            ),
          );
        },
      );

      testWidgets(
        'when Mark commit reviewed is picked in the menu of the first commit\'s row, '
        'then the server marks the commit whole.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await askRow(
            tester,
            inReviewList(find.text('Pick a model by its name')),
          );

          await pickInRowMenu(tester, 'Mark commit reviewed');

          expect(wholesAsked(backend), ['commit a1a1a1a, 1']);
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, picker.dart's 2 changes marked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: const {'c1', 'c2'}),
          ),
        ),
      );

      testWidgets(
        "when Mark file not reviewed is picked in the menu of picker.dart's row, "
        'then the server takes its marks back.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await askRow(tester, treeRowOf('picker.dart'));

          await pickInRowMenu(tester, 'Mark file not reviewed');

          expect(wholesAsked(backend), ['file picker.dart, 2, taken back']);
        },
      );

      testWidgets(
        "when Mark folder not reviewed is picked in the menu of lib/src/shell's row, "
        'then its 2 marks are taken back, and it stays open.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final before = treeShown(tester);
          await askRow(tester, treeRowOf('lib/src/shell'));

          await pickInRowMenu(tester, 'Mark folder not reviewed');

          expect(
            [...wholesAsked(backend), ...treeShown(tester)],
            ['c1 c2, 2, taken back', ...before],
          );
        },
      );

      testWidgets(
        "when Mark commit not reviewed is picked in the menu of the first commit's row, "
        "then the server takes the commit's marks back.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await askRow(
            tester,
            inReviewList(find.text('Pick a model by its name')),
          );

          await pickInRowMenu(tester, 'Mark commit not reviewed');

          expect(wholesAsked(backend), ['commit a1a1a1a, 1, taken back']);
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, picker.dart moved to lib/src/shell and not changed, "
    "when lib/src/shell's row is right-clicked, "
    'then no menu opens.',
    (tester) async {
      final backend = ReviewPage.backend(review: movedPicker());
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await askRow(tester, treeRowOf('lib/src/shell'));

      expect(rowMenuSays(tester), isEmpty);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, S128 fixing round 1's findings with a change in each of two files, "
    "when Mark unit reviewed is picked in the menu of S128's row, "
    'then both its changes are marked.',
    (tester) async {
      final backend = TeamReview.backend(review: TwoUnits.review());
      await openTeamReview(tester, backend);
      await askRow(
        tester,
        inReviewList(find.text("S128 The server's timing tests hold")),
      );

      await pickInRowMenu(tester, 'Mark unit reviewed');

      expect(wholesAsked(backend), ['t1 t2, 2']);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, both S128's changes marked, "
    "when Mark unit not reviewed is picked in the menu of S128's row, under Reviewed, "
    'then both its marks are taken back.',
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(marked: const {'t1', 't2'}),
      );
      await openTeamReview(tester, backend);
      await openListGroup(tester, 'REVIEWED');
      await askRow(
        tester,
        inReviewList(find.text("S128 The server's timing tests hold")),
      );

      await pickInRowMenu(tester, 'Mark unit not reviewed');

      expect(wholesAsked(backend), ['t1 t2, 2, taken back']);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, S128 with a change in timing_test.dart and one in clock_test.dart, which is generated, its row clicked, "
    "when its head's Mark unit reviewed is clicked, and then S128's row, under Reviewed, is right-clicked, "
    'then its menu has Mark unit not reviewed, as its head does.',
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(generated: const {'S128/test/clock_test.dart'}),
      );
      await openTeamReview(tester, backend);
      final row = listedRow("S128 The server's timing tests hold");
      await tester.tap(row);
      await letPageSettle(tester);

      await pressHeadMark(tester);
      await openListGroup(tester, 'REVIEWED');
      await askRow(tester, row);

      expect(
        [headMarkSays(tester), ...rowMenuSays(tester)],
        ['Mark unit not reviewed, a green check', 'Mark unit not reviewed'],
      );
    },
  );
}
