import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_threads.dart';

import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';

// A review's threads as its notes and GitHub's threads make them (A197;
// A362): your comment on lines once posted is GitHub's thread it made, and
// a suggestion's lines in an outdated thread of GitHub's are those GitHub
// gave.

void main() {
  test(
    "Given your note n1 on the picker's line 44, begun with no words, holding your comment, which Add single comment posted as GitHub's thread 601, "
    "when the review's threads are read with GitHub's, thread 601 among them, "
    "then the line holds one thread, GitHub's, your note in it (S516).",
    () {
      final at = DateTime.utc(2026, 12, 19);
      final notes = pageNotesOf([
        PageEntry(
          kind: PageEntryKind.note,
          at: at,
          id: 'n1',
          text: '',
          path: '${ReviewPage.picker}:44',
          address: ReviewPage.second,
        ),
        PageEntry(
          kind: PageEntryKind.draft,
          at: at,
          id: 'n2',
          note: 'n1',
          words: 'Keep it once.',
          byYou: true,
        ),
        PageEntry(
          kind: PageEntryKind.posted,
          at: at,
          note: 'n1',
          github: 601,
          sent: 'n2',
          url: 'https://github.com/atlas/review/pull/1#discussion_r601',
        ),
      ]);
      final review = PullReview.reviewOf(
        github: PullReview.githubOf(
          threads: [
            ReviewGitHubThread(
              id: 601,
              path: ReviewPage.picker,
              line: 44,
              commit: ReviewPage.second,
              side: CodeSide.head,
              comments: [
                ReviewGitHubComment(
                  id: 601,
                  at: at,
                  who: 'you',
                  body: 'Keep it once.',
                ),
              ],
            ),
          ],
        ),
      );

      final threads = reviewThreadsOf(review, notes);

      expect(
        [for (final thread in threads) (thread.key, thread.note?.id)],
        [('gh601', 'n1')],
      );
    },
  );

  test(
    "Given GitHub's thread 601 on the picker, outdated, its original line as GitHub gave it, \"  _keep(model);\", "
    'when the lines a suggestion in it changes are read, '
    'then they are that original line.',
    () {
      const thread = ReviewGitHubThread(
        id: 601,
        path: ReviewPage.picker,
        side: CodeSide.head,
        commit: ReviewPage.first,
        originalLine: 44,
        text: '  _keep(model);',
        outdated: true,
      );

      final lines = suggestedLinesOf(
        const ReviewThread.ofGitHub(thread),
        PullReview.reviewOf(),
      );

      expect(lines?.text, '  _keep(model);');
    },
  );
}
