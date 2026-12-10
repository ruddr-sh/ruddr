import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show GitHubThreadCard;

import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_outdated_test.dart' show clickRowInThreads, quotedIn;

// A PR's GitHub threads quote their lines as they were, as your outdated
// notes do (A223; review.md, *A GitHub thread*: an outdated thread shows
// its lines as they were): one outdated in its file's pile, and one whose
// file left the review under its row in Threads, each as the server read
// its lines at the commit its first comment was written on (S323); one
// whose lines still stand in the code quotes none.

void main() {
  group(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub outdated, written on the picker's lines 12 to 13 at the first commit, which the second changed since,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: ReviewGitHub(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                originalLine: 13,
                originalStartLine: 12,
                side: CodeSide.head,
                commit: ReviewPage.first,
                text:
                    '    final chosen = ref.watch(chosenProvider);\n'
                    '    return ModelList(models, chosen: chosen);',
                outdated: true,
                comments: PullReview.thread.comments,
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when its pile at the picker's foot is clicked, and its thread opened whole, "
        'then its card quotes lines 12 and 13 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await takeCodeToFoot(tester);

          await tester.tap(
            inReviewCode(find.text('1 outdated, its lines since changed')),
          );
          await letPageSettle(tester);
          await openGitHubThread(tester);

          expect(
            quotedIn(tester, gitHubCard),
            '12     final chosen = ref.watch(chosenProvider);\n'
            '13     return ModelList(models, chosen: chosen);',
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub on the model list's lines 5 to 6, a file the first commit added and the second took out of the review, "
    'when Threads and its row are clicked in its list, '
    'then its card opens under its row, quoting lines 5 and 6 as the first commit wrote them.',
    (tester) async {
      final backend = PullReview.backend(
        github: ReviewGitHub(
          threads: [
            ReviewGitHubThread(
              id: 501,
              path: ReviewPage.modelList,
              originalLine: 6,
              originalStartLine: 5,
              side: CodeSide.head,
              commit: ReviewPage.first,
              text: '  final List<Model> models;\n  final Model? picked;',
              outdated: true,
              comments: PullReview.thread.comments,
            ),
          ],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

      final card = inReviewList(find.byType(GitHubThreadCard));
      expect(
        (
          under:
              tester.getTopLeft(card).dy >=
              tester
                  .getRect(
                    inReviewList(findWords('Lines 5–6  model_list.dart')),
                  )
                  .bottom,
          quoted: quotedIn(tester, card),
        ),
        (
          under: true,
          quoted:
              '5   final List<Model> models;\n'
              '6   final Model? picked;',
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub on the picker's lines 42 to 43, which the head still holds, its text read with it, "
    'when it is opened whole, '
    'then its card quotes no lines, as the code shows them above it.',
    (tester) async {
      final backend = PullReview.backend(
        github: ReviewGitHub(
          threads: [
            ReviewGitHubThread(
              id: 501,
              path: ReviewPage.picker,
              line: 43,
              startLine: 42,
              originalLine: 43,
              originalStartLine: 42,
              side: CodeSide.head,
              commit: ReviewPage.second,
              text: '    if (model == state) return;\n    state = model;',
              comments: PullReview.thread.comments,
            ),
          ],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openGitHubThread(tester);

      expect(
        (
          card: gitHubCard.evaluate().length,
          quoted: quotedIn(tester, gitHubCard),
        ),
        (card: 1, quoted: ''),
      );
    },
  );
}
