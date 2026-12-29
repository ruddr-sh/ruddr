import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;

import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Which of a review's commits aren't on GitHub yet (S793; review.md,
// *Commits as they land*): how many after each count of them, in its bar,
// at a folder's head and at History's, and each such commit saying so last,
// in the list and in History.

/// Every text in [within] that says anything isn't on GitHub, in their order.
List<String> notOnGitHubSaid(WidgetTester tester, Finder within) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: within, matching: find.byType(Text)),
  ))
    if (text.data ?? text.textSpan!.toPlainText() case final words
        when words.contains('not on GitHub'))
      words,
];

void main() {
  readsSemantics();

  group(
    "Given the review of picker's two commits given the window, the second not on GitHub yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
            state: ReviewPage.stateOf(notOnGitHub: {ReviewPage.second}),
          ),
          commitDiffs: [ReviewPage.secondDiff],
        ),
      );

      testWidgets('when it opens, '
          'then its bar says its two commits, one not on GitHub.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(notOnGitHubSaid(tester, find.byType(PageBar)), [
          'c2c2c2c · 2 commits · 1 not on GitHub',
        ]);
      });

      testWidgets('when Commits is clicked, '
          'then the second commit alone says it, after its day.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        expect(historyListShown(tester), [
          [
            'left',
            'fix',
            'Keep the picked model once',
            'c2c2c2c',
            'Nov 6 · not on GitHub',
            '3',
          ],
          ['left', 'feat', 'Pick a model by its name', 'a1a1a1a', 'Nov 6', '1'],
        ]);
      });

      testWidgets(
        'when History is clicked, '
        'then its head counts it after the commits, and its open commit says it last, after its files.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          final files = tester.getRect(
            inHistory(find.textContaining('2 files')),
          );
          final said = tester.getRect(inHistory(find.text('not on GitHub')));
          expect(
            (
              head: find
                  .textContaining('2 commits · 1 not on GitHub · Nov 6')
                  .evaluate()
                  .length,
              commits: notOnGitHubSaid(tester, reviewHistory),
              afterItsFiles:
                  said.left >= files.right &&
                  said.top < files.bottom &&
                  files.top < said.bottom,
            ).toString(),
            (
              head: 1,
              commits: ['not on GitHub'],
              afterItsFiles: true,
            ).toString(),
          );
        },
      );

      testWidgets('when History is clicked, then its first commit, '
          'then the second, closed, says it after how many changes it holds.', (
        tester,
      ) async {
        await openHistoryExpanded(tester, backend);

        await tester.tap(inHistory(find.text('Pick a model by its name')));
        await letPageSettle(tester);

        expect(notOnGitHubSaid(tester, reviewHistory), [
          'app-implementer · 13:30 · 3 changes · not on GitHub',
        ]);
      });

      testWidgets(
        "when its agent pushes it as you read History, "
        "then nothing says it any more, and the open commit's files stay where they stood.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final files = inHistory(find.textContaining('2 files'));
          final stood = tester.getRect(files);

          backend.tellReview(
            ReviewPage.reviewOf(
              commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
              state: ReviewPage.stateOf(),
            ),
          );
          await letPageSettle(tester);

          expect(
            [notOnGitHubSaid(tester, theReview), tester.getRect(files)],
            [isEmpty, stood],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review's card in Design pages' chat, one of its two commits not on GitHub yet, "
    'when Design pages shows, '
    'then the card says its two commits alone.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(notOnGitHub: {ReviewPage.second}),
        ),
      );

      await startWithReview(tester, backend);

      expect(find.text('c2c2c2c · 2 commits'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' work in kestrel-optimizer, a worktree it made, its measure and the measure's test in two commits, the test's not on GitHub yet, "
    'when its review opens given the window, '
    "then the folder's head says its two commits, one not on GitHub.",
    (tester) async {
      final backend = FoldersReview.backend(
        review: measuredWork(
          notOnGitHub: {'${FoldersReview.worktree}@${FoldersReview.tested}'},
        ),
      );
      await startWithReview(tester, backend);

      await openPageExpanded(tester, id: FoldersReview.id);

      expect(notOnGitHubSaid(tester, reviewList), [
        '2 commits · 1 not on GitHub · a worktree it made',
      ]);
    },
  );
}

/// Design pages' work in one folder, kestrel-optimizer, a worktree it made:
/// its measure, then the measure's test, a commit each, those GitHub lacks
/// [notOnGitHub], by their keys.
Review measuredWork({required Set<String> notOnGitHub}) =>
    FoldersReview.reviewOf(
      folders: const [
        ReviewFolder(
          key: FoldersReview.worktree,
          name: 'kestrel-optimizer',
          branch: 'measure-tokens',
          base: FoldersReview.base,
          head: FoldersReview.tested,
        ),
      ],
      files: [
        ReviewFile(
          path: FoldersReview.measure,
          folderKey: FoldersReview.worktree,
          folderPath: 'ruddr_server/tool/measure_tokens.dart',
          status: ReviewFileStatus.added,
          changes: [
            FoldersReview.added('m1', [
              'int measureTokens() => 0;',
            ], FoldersReview.measured),
          ],
        ),
        ReviewFile(
          path: FoldersReview.measureTest,
          folderKey: FoldersReview.worktree,
          folderPath: 'ruddr_server/test/tool/measure_tokens_test.dart',
          status: ReviewFileStatus.added,
          changes: [
            FoldersReview.added('t1', [
              "void main() => test('measures', () {});",
            ], FoldersReview.tested),
          ],
        ),
      ],
      commits: [
        ReviewCommit(
          sha: FoldersReview.measured,
          key: '${FoldersReview.worktree}@${FoldersReview.measured}',
          folderKey: FoldersReview.worktree,
          subject: 'feat: Measure each turn in tokens',
          author: 'app-implementer',
          at: DateTime.utc(2026, 11, 6, 16, 40),
          files: const [FoldersReview.measure],
          changes: const ['m1'],
        ),
        ReviewCommit(
          sha: FoldersReview.tested,
          key: '${FoldersReview.worktree}@${FoldersReview.tested}',
          folderKey: FoldersReview.worktree,
          subject: 'test: The measure',
          author: 'app-implementer',
          at: DateTime.utc(2026, 11, 6, 16, 50),
          files: const [FoldersReview.measureTest],
          changes: const ['t1'],
        ),
      ],
      notOnGitHub: notOnGitHub,
    );
