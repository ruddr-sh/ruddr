import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileCounts;

import '../support/app.dart' show deliver, mouseIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_code_test.dart' show firstWrote, lensHeads, pickBox, secondWrote;
import 'review_generated_test.dart' show generatedHead;

// The review's list as page 4 drew it (A135; review-speed/p1 (6)): its
// progress at its top, how many changes are left to review over a bar of
// those reviewed, generated code's left out; under Commits, History's head
// and its radios, All changes a lens over every change, then History's
// line (A154), a commit on two lines, its type and subject over its sha
// and date; and each file's changes left, its lines added and removed
// while the pointer rests on it (A149), with no tip of its path, which the
// tree gives (L281).

void main() {
  readsSemantics();

  group("Given the picker's review given the window, none of its 3 changes marked,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when it opens, '
        'then its progress reads 3 changes to review over an empty bar.', (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(progressShown(tester), (words: '3 changes to review', filled: 0));
    });

    testWidgets(
      "when the box on the picker's first change is clicked, "
      'then its progress reads 2 changes to review, a third of its bar filled.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        expect(progressShown(tester), (
          words: '2 changes to review',
          filled: 33,
        ));
      },
    );

    testWidgets(
      "when the box on the picker's first change is clicked and its motion is midway, "
      'then its progress bar has filled part of the way to a third.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        final (:words, :filled) = progressShown(tester);
        expect(
          (words: words, partway: filled > 0 && filled < 33),
          (words: '2 changes to review', partway: true),
        );
      },
    );

    testWidgets(
      'when it opens, '
      "then the picker's row reads its 2 changes left, and its test's its 1.",
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          (
            picker: listRowOf(tester, 'picker.dart').join(' '),
            test: listRowOf(tester, 'picker_test.dart').join(' '),
          ),
          (picker: 'picker.dart 2', test: 'picker_test.dart 1'),
        );
      },
    );

    testWidgets(
      "when it opens and the pointer rests on the picker's name in its row, "
      'then the row reads its lines added and removed, and no tip shows its path.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(
          tester.getCenter(inReviewList(find.text('picker.dart'))),
        );
        await letPageSettle(tester);

        expect(
          (
            row: listRowOf(tester, 'picker.dart').join(' '),
            tip: find
                .text(ReviewPage.picker, findRichText: true)
                .evaluate()
                .length,
          ),
          (row: 'picker.dart +4 −1', tip: 0),
        );
      },
    );

    testWidgets(
      'when Commits is clicked, '
      'then its second commit reads fix, Keep the picked model once over c2c2c2c and Nov 6, with its 3 changes left.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        expect(listRowOf(tester, 'Keep the picked model once'), [
          'fix',
          'Keep the picked model once',
          'c2c2c2c',
          'Nov 6',
          '3',
        ]);
      },
    );

    testWidgets(
      'when Commits is clicked, '
      'then History, then All changes counting the 3 changes, stand over its commits.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        expect(reviewListed(tester).sublist(1, 9), [
          'Files',
          'Threads',
          'Commits',
          'History',
          'All changes',
          '3',
          'COMMITS',
          '2',
        ]);
      },
    );

    testWidgets(
      'when Commits and then History are clicked, '
      "then the code's place lists the second commit open, its header saying who wrote it, when and its sha, then the first with its type and subject over its sha, who, when and its changes, and how many are left (round 5: a commit opens with its header).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        await tester.tap(inReviewList(find.text('History')));
        await letPageSettle(tester);

        expect(historyShown(tester), [
          [
            'left',
            'fix',
            'Keep the picked model once',
            'app-implementer · Nov 6, 13:30 · c2c2c2c',
          ],
          [
            'left',
            'feat',
            'Pick a model by its name',
            'a1a1a1a',
            'app-implementer · 13:10 · 1 change',
            '1',
          ],
        ]);
      },
    );

    testWidgets(
      'when Commits, History, the first commit in it and its Review its changes are clicked, '
      'then the code shows its one change, the line the second commit wrote in it faded.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('History')));
        await letPageSettle(tester);

        await tester.tap(inHistory(find.text('Pick a model by its name')));
        await letPageSettle(tester);
        await tester.tap(reviewItsChanges);
        await letPageSettle(tester);

        expect(
          (
            heads: lensHeads(tester).join(' / '),
            other: lineOpacityOf(tester, secondWrote) < 1,
          ),
          (heads: '${ReviewPage.picker} 1 change', other: true),
        );
      },
    );

    testWidgets(
      'when Commits and then All changes are clicked, '
      "then the code shows the picker's changes and its test's, each commit's lines bright.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);

        expect(
          (
            heads: lensHeads(tester).join(' / '),
            first: lineOpacityOf(tester, firstWrote),
            second: lineOpacityOf(tester, secondWrote),
          ),
          (
            heads:
                '${ReviewPage.picker} 2 changes / '
                '${ReviewPage.pickerTest} 1 change',
            first: 1.0,
            second: 1.0,
          ),
        );
      },
    );
  });

  testWidgets(
    "Given the picker's review given the window, each of its 3 changes marked, "
    'when it opens, '
    'then its progress reads All 3 reviewed over a full bar.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1', 'c2', 'c3'}),
          ),
        ),
      );

      await openReviewExpanded(tester);

      expect(progressShown(tester), (words: 'All 3 reviewed', filled: 100));
    },
  );

  group(
    "Given the picker's review given the window, with a generated file beside it whose one change adds 5 lines and removes 2, none of them marked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: withGeneratedFile()));

      testWidgets(
        'when it opens, '
        "then its progress reads the picker's and its test's 3 changes to review alone.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(progressShown(tester), (
            words: '3 changes to review',
            filled: 0,
          ));
        },
      );

      testWidgets(
        'when Commits is clicked, '
        "then All changes counts the picker's and its test's 3 changes alone.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(listRowOf(tester, 'All changes'), ['All changes', '3']);
        },
      );

      testWidgets(
        "when Generated is clicked and the pointer rests on the generated file's row, where its count stands, "
        'then it reads the 5 lines its change adds and the 2 it removes.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(generatedHead);
          await letPageSettle(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(
            tester.getCenter(
              find.descendant(
                of: treeRowOf('brake.g.dart'),
                matching: find.byType(ReviewFileCounts),
              ),
            ),
          );
          await letPageSettle(tester);

          expect(listRowOf(tester, 'brake.g.dart'), ['brake.g.dart', '+5 −2']);
        },
      );

      testWidgets(
        'when Commits and then History are clicked, '
        "then the second commit's Review its changes counts the picker's and its test's 3 changes alone (round 5: its count on Review its changes).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          expect(historyHeadShown(tester).last, 'Review its changes · 3');
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its 3 changes marked, the system's animations off, "
    "when the box on the picker's first change is clicked, "
    'then a third of its progress bar fills in the frame that marks it.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await tester.pump();
      await tester.pump();

      expect(progressShown(tester), (words: '2 changes to review', filled: 33));
    },
  );

  testWidgets(
    "Given the picker's review given the window, its first change of 3 marked, "
    'when an agent commits a fourth change and its reading comes, '
    'then in the frame it comes its progress reads 3 changes to review over a quarter of its bar.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      backend.tellReview(withFourthChange());
      await deliver(tester);

      expect(progressShown(tester), (words: '3 changes to review', filled: 25));
    },
  );

  testWidgets(
    "Given the picker's review given the window beside a file of 98 more changes, none of the 101 marked, "
    "when the box on the picker's first change is clicked, "
    'then its progress bar fills by its 1 percent.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(review: withManyChanges(98)),
      );
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      expect(progressShown(tester), (
        words: '100 changes to review',
        filled: 1,
      ));
    },
  );
}

/// The picker's review once an agent's third commit added
/// `lib/models.dart`, one line in one change, beside the picker and its
/// test; the picker's first change marked.
Review withFourthChange() {
  final review = ReviewPage.atThird(
    files: [
      ...ReviewPage.reviewOf().files,
      ReviewFile(
        path: 'lib/models.dart',
        status: ReviewFileStatus.added,
        changes: [
          ReviewChange(
            id: 'c4',
            newStart: 1,
            newCount: 1,
            commits: const [ReviewPage.third],
            lines: [
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: 1,
                text: 'final models = <Model>[];',
                commit: ReviewPage.third,
              ),
            ],
          ),
        ],
      ),
    ],
  );
  return review.standing(
    ReviewState(
      head: review.state.head,
      seenHead: review.state.seenHead,
      marked: const {'c1'},
      files: [
        ...review.state.files,
        const ReviewRow(
          key: 'lib/models.dart',
          group: ReviewGroup.toReview,
          changes: 1,
        ),
      ],
      commits: review.state.commits,
    ),
  );
}

/// The picker's review with a file beside the picker and its test,
/// `lib/models.dart`, whose [count] changes, of the second commit, each
/// add one line; none of its changes marked.
Review withManyChanges(int count) {
  final review = ReviewPage.reviewOf();
  const path = 'lib/models.dart';
  return Review(
    page: review.page,
    branch: review.branch,
    baseBranch: review.baseBranch,
    base: review.base,
    head: review.head,
    files: [
      ...review.files,
      ReviewFile(
        path: path,
        changes: [
          for (var at = 1; at <= count; at++)
            ReviewChange(
              id: 'm$at',
              oldStart: at * 10 - at,
              newStart: at * 10,
              newCount: 1,
              commits: const [ReviewPage.second],
              lines: [
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: at * 10,
                  text: 'final model$at = Model($at);',
                  commit: ReviewPage.second,
                ),
              ],
            ),
        ],
      ),
    ],
    commits: review.commits,
    state: ReviewState(
      head: review.state.head,
      seenHead: review.state.seenHead,
      files: [
        ...review.state.files,
        ReviewRow(key: path, group: ReviewGroup.toReview, changes: count),
      ],
      commits: review.state.commits,
    ),
  );
}

/// The picker's review with a generated file beside the picker and its
/// test, `lib/brake.g.dart`, whose one change, of the second commit,
/// removes 2 lines and adds 5, which the server counts and sends with no
/// lines until its fold opens; none of its changes marked.
Review withGeneratedFile() {
  final review = ReviewPage.reviewOf();
  final generated = ReviewFile(
    path: 'lib/brake.g.dart',
    generated: true,
    changes: [
      ReviewChange(
        id: 'g1',
        oldStart: 1,
        oldCount: 2,
        newStart: 1,
        newCount: 5,
        commits: const [ReviewPage.second],
        lines: [
          for (var line = 1; line <= 2; line++)
            ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: line,
              text: 'final brake$line = 0;',
              commit: ReviewPage.second,
            ),
          for (var line = 1; line <= 5; line++)
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: line,
              text: 'final brake$line = 1;',
              commit: ReviewPage.second,
            ),
        ],
      ),
    ],
  );
  return Review(
    page: review.page,
    branch: review.branch,
    baseBranch: review.baseBranch,
    base: review.base,
    head: review.head,
    files: [...review.files, generated],
    commits: [
      ReviewPage.firstCommit,
      ReviewCommit(
        sha: ReviewPage.second,
        subject: ReviewPage.secondCommit.subject,
        author: ReviewPage.secondCommit.author,
        at: ReviewPage.secondCommit.at,
        files: [...ReviewPage.secondCommit.files, generated.path],
        changes: [...?ReviewPage.secondCommit.changes, 'g1'],
      ),
    ],
    state: ReviewState(
      head: review.state.head,
      seenHead: review.state.seenHead,
      files: [
        ...review.state.files,
        const ReviewRow(
          key: 'lib/brake.g.dart',
          group: ReviewGroup.generated,
          changes: 1,
        ),
      ],
      commits: review.state.commits,
    ),
  );
}
