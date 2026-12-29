import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CommitWaits, PagePhoneBar;

import '../shell/review_folders_test.dart' show inWorkLine;
import '../shell/review_on_github_test.dart' show measuredWork, notOnGitHubSaid;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/phone.dart' show narrowPhone;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_folders_test.dart' show showDesignPagesOnPhone;
import 'review_itself_test.dart' show phoneNote;

// Which of a review's commits aren't on GitHub yet, on the phone (S793;
// review.md, *Commits as they land*): the desktop's own words, in its bar,
// in its list and in History.

void main() {
  readsSemantics();

  group(
    "Given the review of picker's two commits on the phone, the second not on GitHub yet,",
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

      testWidgets(
        'when it opens, '
        'then its bar says its two commits, one not on GitHub, after its project.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(notOnGitHubSaid(tester, find.byType(PagePhoneBar)), [
            'kestrel · 2 commits · 1 not on GitHub',
          ]);
        },
      );

      testWidgets('when its agent pushes it, '
          'then its bar says its project alone.', (tester) async {
        await openReviewOnPhone(tester, backend);

        backend.tellReview(
          ReviewPage.reviewOf(
            commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
            state: ReviewPage.stateOf(),
          ),
        );
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: find.byType(PagePhoneBar),
            matching: find.text('kestrel'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when Note is tapped on its bar on a narrow phone, and an agent's third commit then comes, "
        'then its bar still says the two commits, one not on GitHub, whole, its project cut before them.',
        (tester) async {
          await openReviewOnPhone(tester, backend, size: narrowPhone);

          await tester.tap(phoneNote);
          await letPageSettle(tester);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          final bar = find.byType(PagePhoneBar);
          final [said] = notOnGitHubSaid(tester, bar);
          final words = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.descendant(of: bar, matching: find.text(said)),
              matching: find.byType(RichText),
            ),
          );
          expect(
            (
              waits: find
                  .descendant(of: bar, matching: find.byType(CommitWaits))
                  .evaluate()
                  .length,
              cut: !said.startsWith('kestrel'),
              said: said.substring(said.indexOf(' · ')),
              whole:
                  words.size.width >=
                  words.getMaxIntrinsicWidth(double.infinity),
            ),
            (
              waits: 1,
              cut: true,
              said: ' · 2 commits · 1 not on GitHub',
              whole: true,
            ),
          );
        },
      );

      testWidgets('when Commits is tapped, '
          'then the second commit alone says it, after its day.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        expect(notOnGitHubSaid(tester, reviewList), ['Nov 6 · not on GitHub']);
      });

      testWidgets(
        'when History is tapped, '
        'then its head counts it after the commits, and its open commit says it before its files.',
        (tester) async {
          await openHistoryOnPhone(tester, backend);

          expect(
            [
              find
                  .textContaining('2 commits · 1 not on GitHub · Nov 6')
                  .evaluate()
                  .length,
              commitFactLines(tester).join(' · '),
            ],
            [
              1,
              startsWith(
                'app-implementer · Nov 6, 13:30 · c2c2c2c · not on GitHub · 2 files',
              ),
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' work in kestrel-optimizer on the phone, a worktree it made, two commits, the last not on GitHub yet, "
    'when its line in the chat is tapped, '
    "then the folder's head says its two commits, one not on GitHub.",
    (tester) async {
      await showDesignPagesOnPhone(
        tester,
        FoldersReview.backend(
          review: measuredWork(
            notOnGitHub: {'${FoldersReview.worktree}@${FoldersReview.tested}'},
          ),
        ),
      );

      await tester.tap(inWorkLine(find.text('Its work')));
      await letPageSettle(tester);

      expect(notOnGitHubSaid(tester, reviewList), [
        '2 commits · 1 not on GitHub · a worktree it made',
      ]);
    },
  );
}
