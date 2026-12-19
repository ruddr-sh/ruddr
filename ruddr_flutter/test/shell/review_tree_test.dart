import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../support/app.dart' show mouseIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_code_test.dart' show keepBox, pickBox;

// The review's files as the review's first design draws them (review.md, round
// 4's *Files*; A149): a tree built from the review's flat list, a folder
// holding one folder alone joined to it, each folder's line closing on its last
// row; a file's dot until it's reviewed, then its green check; each row's
// changes left, and a file's lines added and removed while the pointer rests on
// it; your open threads' count beside a file's name.

void main() {
  readsSemantics();

  group("Given the picker's review given the window, none of its 3 changes marked,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when it opens, '
      'then its tree reads ruddr_flutter, lib/src/shell under it holding the picker, then test/shell holding its test.',
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(treeShown(tester), [
          'ruddr_flutter',
          '  lib/src/shell',
          '    picker.dart',
          '  test/shell',
          '    picker_test.dart',
        ]);
      },
    );

    testWidgets(
      'when it opens, '
      "then ruddr_flutter's line closes on test/shell, and lib/src/shell's on the picker.",
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(treeLinesShown(tester), [
          'ruddr_flutter',
          'lib/src/shell runs',
          'picker.dart runs closes',
          'test/shell closes',
          'picker_test.dart gone closes',
        ]);
      },
    );

    testWidgets(
      'when it opens, '
      'then In the review reads its 2 files and the 7 lines they add and the 1 they remove, over its tree.',
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          reviewListed(
            tester,
          ).sublist(reviewListed(tester).indexOf('In the review')),
          [
            'In the review',
            '2 files · +7 −1',
            'ruddr_flutter',
            '3',
            'lib/src/shell',
            '2',
            'picker.dart',
            '2',
            'test/shell',
            '1',
            'picker_test.dart',
            '1',
          ],
        );
      },
    );

    testWidgets(
      "when the pointer rests on the picker's row, where its count stands, "
      'then its 2 changes left give their place to the 4 lines its changes add and the 1 they remove.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(
          tester.getCenter(
            find.descendant(
              of: treeRowOf('picker.dart'),
              matching: find.byType(ReviewFileCounts),
            ),
          ),
        );
        await letPageSettle(tester);

        expect(listRowOf(tester, 'picker.dart'), ['picker.dart', '+4 −1']);
      },
    );

    testWidgets(
      "when the pointer rests on the picker's row, where its count stands, and its motion is midway, "
      'then its changes left are fading out as its lines added and removed fade in.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(
          tester.getCenter(
            find.descendant(
              of: treeRowOf('picker.dart'),
              matching: find.byType(ReviewFileCounts),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(midMotion);

        final fades = [
          for (final fade in tester.widgetList<Opacity>(
            find.descendant(
              of: find.descendant(
                of: treeRowOf('picker.dart'),
                matching: find.byType(ReviewFileCounts),
              ),
              matching: find.byType(Opacity),
            ),
          ))
            fade.opacity > 0 && fade.opacity < 1,
        ];
        expect(fades, [true, true]);
      },
    );

    testWidgets(
      'when lib/src/shell is clicked, '
      'then the picker folds away into it, its row reading lib alone, as a folded folder in Files does, test/shell under it.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(treeRowOf('lib/src/shell'));
        await letPageSettle(tester);

        expect(treeShown(tester), [
          'ruddr_flutter',
          '  lib',
          '  test/shell',
          '    picker_test.dart',
        ]);
      },
    );

    testWidgets('when lib/src/shell is clicked and its motion is midway, '
        'then test/shell is gliding up as the picker folds away.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final from = tester.getTopLeft(treeRowOf('test/shell')).dy;

      await tester.tap(treeRowOf('lib/src/shell'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(treeRowOf('test/shell')).dy;
      await letPageSettle(tester);
      final to = tester.getTopLeft(treeRowOf('test/shell')).dy;

      expect(midway, inExclusiveRange(to, from));
    });
  });

  testWidgets(
    "Given the picker's review given the window, its first change marked, "
    "when the box on the picker's last change is clicked, "
    'then its dot gives its place to a green check.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);

      await tester.tap(boxOn(keepBox));
      await letPageSettle(tester);

      expect(markShown(tester, 'picker.dart'), 'green check');
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its 3 changes marked, "
    "when the box on the picker's first change is clicked, "
    'then its dot stays, one of its 2 changes left.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);

      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      expect(
        (
          mark: markShown(tester, 'picker.dart'),
          row: listRowOf(tester, 'picker.dart').join(' '),
        ),
        (mark: 'dot', row: 'picker.dart 1'),
      );
    },
  );

  testWidgets(
    'Given a review that replaces the file docs/help with a folder of its name holding index.md, '
    'when it opens, '
    'then its tree holds the folder help, index.md under it, then the file help.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(
                path: 'docs/help',
                status: ReviewFileStatus.removed,
                changes: [
                  ReviewChange(
                    id: 'h1',
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.removed,
                        oldLine: 1,
                        text: 'Help',
                      ),
                    ],
                  ),
                ],
              ),
              ReviewFile(
                path: 'docs/help/index.md',
                status: ReviewFileStatus.added,
                changes: [
                  ReviewChange(
                    id: 'h2',
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 1,
                        text: '# Help',
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      await openReviewExpanded(tester);

      expect(treeShown(tester), ['docs', '  help', '    index.md', '  help']);
    },
  );

  testWidgets(
    "Given the picker's review given the window, your open note on the picker's lines 42 to 43, and your note on its line 20 resolved, "
    'when it opens, '
    "then the picker's row shows 1 thread beside its name, before its 2 changes left.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.foldedNote,
            PageEntry(
              kind: PageEntryKind.resolve,
              at: DateTime(2026, 11, 6, 14),
              note: ReviewPage.foldedNote.id,
              upTo: 3,
            ),
          ]),
        ),
      );

      await openReviewExpanded(tester);

      expect(
        (
          threads: find
              .descendant(
                of: treeRowOf('picker.dart'),
                matching: find.byType(ReviewThreads),
              )
              .evaluate()
              .length,
          row: listRowOf(tester, 'picker.dart').join(' '),
        ),
        (threads: 1, row: 'picker.dart 1 2'),
      );
    },
  );
}
