import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_unit_scope_test.dart'
    show openTeamReviewOnPhone, pressBack, tapInList;

// On the phone too, the whole of a file, a commit, a unit or a folder is
// marked reviewed at once, and taken back (A504): from the check last in the
// code's head, as the desktop's narrow head has it, and from its row's menu,
// which a long press opens in a sheet.

void main() {
  readsSemantics();

  group(
    'Given steps.dart open in its review on the phone, a file of 40 changes, none of them marked,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: reviewOfChanges('lib/steps.dart', 40),
        ),
      );

      testWidgets('when its code shows, '
          'then its head ends with a check that says Mark file reviewed.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'steps.dart');

        expect(headMarkSays(tester), 'Mark file reviewed, a check');
      });

      testWidgets(
        'when its check is tapped, '
        'then its 40 changes are marked in one act, and its check is green.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'steps.dart');

          await pressHeadMark(tester);

          expect(
            (
              asked: wholesAsked(backend).join(' / '),
              says: headMarkSays(tester),
            ),
            (
              asked: 'file steps.dart, 40',
              says: 'Mark file not reviewed, a green check',
            ),
          );
        },
      );

      testWidgets('when its check is tapped, '
          'then the file still shows, its first change where it was.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'steps.dart');
        final before = tester.getTopLeft(phoneText('step(1);')).dy;

        await pressHeadMark(tester);

        expect(
          tester.getTopLeft(phoneText('step(1);')).dy,
          moreOrLessEquals(before),
        );
      });

      testWidgets('when its check is tapped, and then its green check, '
          'then the server takes its 40 marks back in one act too.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'steps.dart');

        await pressHeadMark(tester);
        await pressHeadMark(tester);

        expect(
          (asked: wholesAsked(backend).last, says: headMarkSays(tester)),
          (
            asked: 'file steps.dart, 40, taken back',
            says: 'Mark file reviewed, a check',
          ),
        );
      });

      testWidgets('when its check is tapped, '
          "then midway its colour is between a mark's and the green check's.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'steps.dart');
        final palette = Palette.of(tester.element(headMark));

        await tester.tap(headMark);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        final check = tester.widget<Glyph>(
          find.descendant(of: headMark, matching: find.byType(Glyph)),
        );
        expect(
          check.color,
          isNot(anyOf(isNull, palette.ink2, palette.positive)),
        );
      });

      testWidgets('when another device marks them all, '
          'then its check is green here too, with nothing asked from here.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'steps.dart');

        await backend.markReviewFile(ReviewPage.id, 'lib/steps.dart', true);
        await letPageSettle(tester);

        expect(
          (asked: wholesAsked(backend).length, says: headMarkSays(tester)),
          (asked: 1, says: 'Mark file not reviewed, a green check'),
        );
      });

      testWidgets(
        'when another device marks 39 of them, and its check is tapped, '
        'then all 40 stand reviewed, its check green.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'steps.dart');

          await backend.markReview(ReviewPage.id, [
            for (var at = 1; at < 40; at++) 'm$at',
          ], true);
          await letPageSettle(tester);
          await pressHeadMark(tester);

          expect(
            (asked: wholesAsked(backend).last, says: headMarkSays(tester)),
            (
              asked: 'file steps.dart, 40',
              says: 'Mark file not reviewed, a green check',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, its first commit's changes made the lens from History, "
    "when its head's check is tapped, and then its green check, "
    "then the server took both, the second taking the commit's marks back.",
    (tester) async {
      final backend = ReviewPage.backend();
      await openReviewOnPhone(tester, backend);
      await pressReviewKey(tester, 'Commits');
      await reviewCommitOf(tester, 'Pick a model by its name');

      await pressHeadMark(tester);
      await pressHeadMark(tester);

      expect(wholesAsked(backend), [
        'commit a1a1a1a, 1',
        'commit a1a1a1a, 1, taken back',
      ]);
    },
  );

  testWidgets(
    "Given Sync v2's team's review on the phone, S128 fixing round 1's findings with a change in each of two files, its row tapped, "
    "when its head's check is tapped, and then its green check, "
    'then both its changes were marked, and then taken back.',
    (tester) async {
      final backend = TeamReview.backend(review: TwoUnits.review());
      await openTeamReviewOnPhone(tester, backend);
      await tapInList(tester, "S128 The server's timing tests hold");

      await pressHeadMark(tester);
      await pressHeadMark(tester);

      expect(wholesAsked(backend), ['t1 t2, 2', 't1 t2, 2, taken back']);
    },
  );

  group(
    "Given the picker's review open on the phone's list, none of its changes marked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when picker.dart's row is held, "
          'then a sheet names it over its folder, with Mark file reviewed.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await holdRow(tester, 'picker.dart');

        expect(rowMenuSays(tester), [
          'picker.dart',
          'ruddr_flutter/lib/src/shell',
          'Mark file reviewed',
        ]);
      });

      testWidgets(
        "when Mark file reviewed is picked in picker.dart's sheet, "
        'then the file is marked whole, and the list still shows, its row where it was.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          final before = tester.getTopLeft(treeRowOf('picker.dart'));
          await holdRow(tester, 'picker.dart');

          await pickInRowMenu(tester, 'Mark file reviewed');

          expect(
            (
              asked: wholesAsked(backend).join(' / '),
              mark: markShown(tester, 'picker.dart'),
              at: tester.getTopLeft(treeRowOf('picker.dart')),
            ),
            (asked: 'file picker.dart, 2', mark: 'green check', at: before),
          );
        },
      );

      testWidgets(
        "when Mark folder reviewed is picked in the sheet of lib/src/shell's row, "
        'then its 2 changes are marked, and it folds.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await holdRow(tester, 'lib/src/shell');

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
        "when Mark commit reviewed is picked in the sheet of the first commit's row, "
        'then the server marks the commit whole.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await pressReviewKey(tester, 'Commits');
          await holdRow(tester, 'Pick a model by its name');

          await pickInRowMenu(tester, 'Mark commit reviewed');

          expect(wholesAsked(backend), ['commit a1a1a1a, 1']);
        },
      );
    },
  );

  group(
    "Given the picker's review open on the phone's list, picker.dart's 2 changes marked,",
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
        "when Mark file not reviewed is picked in picker.dart's sheet, "
        'then the server takes its marks back.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await holdRow(tester, 'picker.dart');

          await pickInRowMenu(tester, 'Mark file not reviewed');

          expect(wholesAsked(backend), ['file picker.dart, 2, taken back']);
        },
      );

      testWidgets(
        "when Mark folder not reviewed is picked in the sheet of lib/src/shell's row, "
        'then its 2 marks are taken back, and it stays open.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          final before = treeShown(tester);
          await holdRow(tester, 'lib/src/shell');

          await pickInRowMenu(tester, 'Mark folder not reviewed');

          expect(
            [...wholesAsked(backend), ...treeShown(tester)],
            ['c1 c2, 2, taken back', ...before],
          );
        },
      );

      testWidgets(
        "when Mark commit not reviewed is picked in the sheet of the first commit's row, "
        "then the server takes the commit's marks back.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await pressReviewKey(tester, 'Commits');
          await holdRow(tester, 'Pick a model by its name');

          await pickInRowMenu(tester, 'Mark commit not reviewed');

          expect(wholesAsked(backend), ['commit a1a1a1a, 1, taken back']);
        },
      );
    },
  );

  group(
    "Given the picker's review open on the phone's list, picker.dart moved to lib/src/shell and not changed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: movedPicker()));

      testWidgets("when picker.dart's row is held, "
          'then no sheet opens.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await holdRow(tester, 'picker.dart');

        expect(rowMenuSays(tester), isEmpty);
      });

      testWidgets("when lib/src/shell's row is held, "
          'then no sheet opens.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await holdRow(tester, 'lib/src/shell');

        expect(rowMenuSays(tester), isEmpty);
      });
    },
  );

  testWidgets(
    "Given Sync v2's team's review open on the phone's list, S128 fixing round 1's findings with a change in each of two files, "
    "when Mark unit reviewed is picked in the sheet of S128's row, "
    'then both its changes are marked.',
    (tester) async {
      final backend = TeamReview.backend(review: TwoUnits.review());
      await openTeamReviewOnPhone(tester, backend);
      await holdRow(tester, "S128 The server's timing tests hold");

      await pickInRowMenu(tester, 'Mark unit reviewed');

      expect(wholesAsked(backend), ['t1 t2, 2']);
    },
  );

  testWidgets(
    "Given Sync v2's team's review open on the phone's list, both S128's changes marked, "
    "when Mark unit not reviewed is picked in the sheet of S128's row, under Reviewed, "
    'then both its marks are taken back.',
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(marked: const {'t1', 't2'}),
      );
      await openTeamReviewOnPhone(tester, backend);
      await openListGroup(tester, 'REVIEWED');
      await holdRow(tester, "S128 The server's timing tests hold");

      await pickInRowMenu(tester, 'Mark unit not reviewed');

      expect(wholesAsked(backend), ['t1 t2, 2, taken back']);
    },
  );

  group(
    "Given Sync v2's team's review open on the phone's list, S128 with a change in timing_test.dart and one in clock_test.dart, which is generated,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          review: TwoUnits.review(
            generated: const {'S128/test/clock_test.dart'},
          ),
        ),
      );

      testWidgets(
        "when Mark unit reviewed is picked in the sheet of S128's row, "
        "then timing_test.dart's change alone is marked.",
        (tester) async {
          await openTeamReviewOnPhone(tester, backend);
          await holdRow(tester, "S128 The server's timing tests hold");

          await pickInRowMenu(tester, 'Mark unit reviewed');

          expect(wholesAsked(backend), ['t1, 1']);
        },
      );

      testWidgets(
        "when its head's check is tapped, and then S128's row, under Reviewed, is held, "
        'then its sheet has Mark unit not reviewed, as its head does.',
        (tester) async {
          await openTeamReviewOnPhone(tester, backend);
          await tapInList(tester, "S128 The server's timing tests hold");
          await pressHeadMark(tester);
          final head = headMarkSays(tester);
          await pressBack(tester);
          await pressBack(tester);

          await openListGroup(tester, 'REVIEWED');
          await holdRow(tester, "S128 The server's timing tests hold");

          expect(
            [head, rowMenuSays(tester).last],
            ['Mark unit not reviewed, a green check', 'Mark unit not reviewed'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's review open on the phone's list, both S128's files generated code, "
    "when Mark unit reviewed is picked in the sheet of S128's row, under Generated, "
    'then both its changes are marked.',
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(
          generated: const {
            'S128/test/timing_test.dart',
            'S128/test/clock_test.dart',
          },
        ),
      );
      await openTeamReviewOnPhone(tester, backend);
      await openListGroup(tester, 'GENERATED');
      await holdRow(tester, "S128 The server's timing tests hold");

      await pickInRowMenu(tester, 'Mark unit reviewed');

      expect(wholesAsked(backend), ['t1 t2, 2']);
    },
  );
}
