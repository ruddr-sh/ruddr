import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../support/app.dart' show mouseIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// The tree's marks (review.md, *Round 6*'s *The tree's marks*; page 93's
// #tree, rules 20 to 22; A363): a folder under the pointer shows its lines
// added and removed, then its check, which marks every change in it and
// folds it; a file's dot grows into its check under the pointer, which
// marks the file; a green check, a folder's or a file's, takes the marks
// back; marked, their names go muted and their counts go. The phone, with
// no pointer, keeps its own way.

void main() {
  readsSemantics();

  group("Given the picker's review given the window, none of its 3 changes marked,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when the pointer rests on lib/src/shell's row, "
      'then its end reads the 4 lines it adds and the 1 it removes, then its check in its ring, in place of its 2 changes left.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
        await letPageSettle(tester);

        expect(
          [
            listRowOf(tester, 'lib/src/shell'),
            folderCheckShown(tester, 'lib/src/shell'),
          ],
          [
            ['lib/src/shell', '+4 −1'],
            'check in its ring',
          ],
        );
      },
    );

    testWidgets(
      "when the pointer rests on lib/src/shell's row, and its motion is midway, "
      'then its changes left are fading out as its lines and its check fade in.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
        await tester.pump();
        await tester.pump(midMotion);

        final fades = [
          for (final fade in tester.widgetList<Opacity>(
            find.descendant(
              of: folderEndOf('lib/src/shell'),
              matching: find.byType(Opacity),
            ),
          ))
            fade.opacity > 0 && fade.opacity < 1,
        ];
        expect(fades, [true, true]);
      },
    );

    testWidgets("when lib/src/shell's check is clicked, "
        'then its 2 changes are marked reviewed.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
      await letPageSettle(tester);

      await mouse.moveTo(tester.getCenter(folderCheckOf('lib/src/shell')));
      await tester.tap(folderCheckOf('lib/src/shell'));
      await letPageSettle(tester);

      expect(
        [
          for (final mark in backend.reviewMarks) [mark.changes, mark.marked],
        ],
        [
          [
            ['c1', 'c2'],
            true,
          ],
        ],
      );
    });

    testWidgets("when lib/src/shell's check is clicked, "
        'then the count of changes to review drops by its 2, to 1.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
      await letPageSettle(tester);

      await tester.tap(folderCheckOf('lib/src/shell'));
      await letPageSettle(tester);

      expect(progressShown(tester).words, '1 change to review');
    });

    testWidgets(
      "when lib/src/shell's check is clicked, "
      'then it folds, the picker folding away into it, its row reading lib alone, test/shell under it.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
        await letPageSettle(tester);

        await tester.tap(folderCheckOf('lib/src/shell'));
        await letPageSettle(tester);

        expect(treeShown(tester), [
          'ruddr_flutter',
          '  lib',
          '  test/shell',
          '    picker_test.dart',
        ]);
      },
    );

    testWidgets("when the pointer rests on picker_test.dart's dot, "
        'then its dot has grown into its check in the accent\'s ring.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
      await letPageSettle(tester);

      expect(markShown(tester, 'picker_test.dart'), 'check in its accent ring');
    });

    testWidgets(
      "when the pointer rests on picker_test.dart's dot, and its motion is midway, "
      'then its dot is growing into its ring, partway.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
        await tester.pump();
        await tester.pump(midMotion);

        final grown = tester
            .widget<ReviewRingCheck>(
              find.descendant(
                of: fileMarkOf('picker_test.dart'),
                matching: find.byType(ReviewRingCheck),
              ),
            )
            .grown;
        expect(grown, inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when it opens, '
      "then picker_test.dart's dot is named in its tip, Mark picker_test.dart reviewed.",
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          tipOf(tester, fileMarkOf('picker_test.dart')),
          'Mark picker_test.dart reviewed',
        );
      },
    );

    testWidgets("when the pointer rests on lib/src/shell's row, "
        'then its check is named in its tip, Mark lib/src/shell reviewed.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
      await letPageSettle(tester);

      expect(
        tipOf(tester, folderEndOf('lib/src/shell')),
        'Mark lib/src/shell reviewed',
      );
    });

    testWidgets(
      "when picker_test.dart's dot is clicked, "
      'then its file is marked reviewed, as the bar\'s Mark file reviewed marks it.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
        await letPageSettle(tester);

        await tester.tap(fileMarkOf('picker_test.dart'));
        await letPageSettle(tester);

        expect(
          [
            for (final mark in backend.reviewMarks) [mark.file, mark.marked],
          ],
          [
            [ReviewPage.pickerTest, true],
          ],
        );
      },
    );

    testWidgets("when picker_test.dart's dot is clicked, "
        'then its green check stands in its place, 2 changes left to review.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
      await letPageSettle(tester);

      await tester.tap(fileMarkOf('picker_test.dart'));
      await letPageSettle(tester);

      expect(
        [markShown(tester, 'picker_test.dart'), progressShown(tester).words],
        ['green check', '2 changes to review'],
      );
    });

    testWidgets(
      "when picker_test.dart's dot is clicked, "
      'then the picker stays the file shown, picker_test.dart not opened by the click.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('picker.dart')));
        await letPageSettle(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
        await letPageSettle(tester);

        await tester.tap(fileMarkOf('picker_test.dart'));
        await letPageSettle(tester);

        expect(filesSelected(tester), [ReviewPage.picker]);
      },
    );
  });

  group(
    "Given the picker's review given the window, the picker's 2 changes marked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1', 'c2'}),
          ),
        ),
      );

      testWidgets(
        'when it opens, '
        'then lib/src/shell reads muted, its green check at its end and no count.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              nameMuted(tester, 'lib/src/shell'),
              listRowOf(tester, 'lib/src/shell'),
              folderCheckShown(tester, 'lib/src/shell'),
            ],
            [
              true,
              ['lib/src/shell'],
              'green check',
            ],
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then the picker reads muted, its green check in its dot\'s place and no count.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              nameMuted(tester, 'picker.dart'),
              listRowOf(tester, 'picker.dart'),
              markShown(tester, 'picker.dart'),
            ],
            [
              true,
              ['picker.dart'],
              'green check',
            ],
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then the picker's green check and lib/src/shell's are each named in their tips, Mark picker.dart not reviewed and Mark lib/src/shell not reviewed.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              tipOf(tester, fileMarkOf('picker.dart')),
              tipOf(tester, folderEndOf('lib/src/shell')),
            ],
            [
              'Mark picker.dart not reviewed',
              'Mark lib/src/shell not reviewed',
            ],
          );
        },
      );

      testWidgets(
        "when the pointer rests on lib/src/shell's row, "
        'then its end reads the 4 lines it adds and the 1 it removes, then its green check.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
          await letPageSettle(tester);

          expect(
            [
              listRowOf(tester, 'lib/src/shell'),
              folderCheckShown(tester, 'lib/src/shell'),
            ],
            [
              ['lib/src/shell', '+4 −1'],
              'green check',
            ],
          );
        },
      );

      testWidgets(
        "when lib/src/shell's green check is clicked, "
        'then the marks of its 2 changes are taken back, 3 changes to review.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
          await letPageSettle(tester);

          await tester.tap(folderCheckOf('lib/src/shell'));
          await letPageSettle(tester);

          expect(
            [
              for (final mark in backend.reviewMarks)
                [mark.changes, mark.marked],
              progressShown(tester).words,
            ],
            [
              [
                ['c1', 'c2'],
                false,
              ],
              '3 changes to review',
            ],
          );
        },
      );

      testWidgets("when lib/src/shell's green check is clicked, "
          'then it stays open, the picker under it.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
        await letPageSettle(tester);

        await tester.tap(folderCheckOf('lib/src/shell'));
        await letPageSettle(tester);

        expect(treeShown(tester), [
          'ruddr_flutter',
          '  lib/src/shell',
          '    picker.dart',
          '  test/shell',
          '    picker_test.dart',
        ]);
      });

      testWidgets("when the picker's green check is clicked, "
          'then its marks are taken back, 3 changes to review.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(fileMarkOf('picker.dart')));
        await letPageSettle(tester);

        await tester.tap(fileMarkOf('picker.dart'));
        await letPageSettle(tester);

        expect(
          [
            for (final mark in backend.reviewMarks) [mark.file, mark.marked],
            progressShown(tester).words,
          ],
          [
            [ReviewPage.picker, false],
            '3 changes to review',
          ],
        );
      });
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker waiting on you, none of its 3 changes marked, "
    "when the pointer rests on the dot of the picker's row under Waiting on you, and it's clicked, "
    'then the picker is marked reviewed, as the bar\'s Mark file reviewed marks it.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(fileMarkOf('picker.dart')));
      await letPageSettle(tester);

      await tester.tap(fileMarkOf('picker.dart'));
      await letPageSettle(tester);

      expect(
        [
          for (final mark in backend.reviewMarks) [mark.file, mark.marked],
        ],
        [
          [ReviewPage.picker, true],
        ],
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker generated, none of its 3 changes marked, its list on Files and Generated opened, "
    "when the pointer rests on the dot of the picker's row under Generated, and it's clicked, "
    'then the picker is marked reviewed, as the bar\'s Mark file reviewed marks it.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.generated),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Files')));
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(find.bySemanticsLabel(RegExp(r'^Generated, \d+$'))),
      );
      await letPageSettle(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(fileMarkOf('picker.dart')));
      await letPageSettle(tester);

      await tester.tap(fileMarkOf('picker.dart'));
      await letPageSettle(tester);

      expect(
        [
          for (final mark in backend.reviewMarks) [mark.file, mark.marked],
        ],
        [
          [ReviewPage.picker, true],
        ],
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker's review open on its list, none of its 3 changes marked, "
    "when picker_test.dart's dot is tapped, "
    'then its file opens, as a tap on its row does, none of its changes marked.',
    (tester) async {
      final backend = ReviewPage.backend();
      await openReviewOnPhone(tester, backend);

      await tester.tap(fileMarkOf('picker_test.dart'));
      await letPageSettle(tester);

      expect([phoneCode.evaluate().length, backend.reviewMarks.length], [1, 0]);
    },
  );
}
