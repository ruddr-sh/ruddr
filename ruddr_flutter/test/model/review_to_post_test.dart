import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';

// What Post review sends of a PR's review (S258; A190), as its button counts
// it from its page's thread: the latest draft in each thread after its last
// discard, or after the post that sent it; your drafts on lines waiting
// behind a review begun on GitHub, whose comments go instead.

/// A draft of [words] in [note]'s thread, as `n<number>`.
PageEntry draftOf(int number, String note, String words) => PageEntry(
  kind: PageEntryKind.draft,
  at: DateTime(2026, 11, 23, 11, number),
  id: 'n$number',
  note: note,
  words: words,
);

void main() {
  test('Given a comment drafted on lines 42 to 43, then discarded, '
      'when Post review counts what it sends, '
      'then nothing waits.', () {
    final toPost = ReviewToPost.of(PullReview.reviewOf(), [
      ReviewPage.note,
      PullReview.lineDrafted,
      PageEntry(
        kind: PageEntryKind.discard,
        at: DateTime(2026, 11, 23, 12),
        note: ReviewPage.note.id,
      ),
    ]);

    expect(
      (count: toPost.count, waits: toPost.waits),
      (count: 0, waits: false),
    );
  });

  test(
    'Given a comment drafted on lines 42 to 43, another written while Post sent the first, '
    'when Post review counts what it sends, '
    'then the later draft still waits.',
    () {
      final drafts = reviewDraftsOf([
        ReviewPage.note,
        draftOf(9, 'n1', 'Return before keeping it.'),
        draftOf(10, 'n1', 'Return before keeping it, and say why.'),
        PageEntry(
          kind: PageEntryKind.posted,
          at: DateTime(2026, 11, 23, 12),
          note: 'n1',
          sent: 'n9',
          github: 900,
        ),
      ]);

      expect(
        {for (final MapEntry(:key, :value) in drafts.entries) key: value.id},
        {'n1': 'n10'},
      );
    },
  );

  test(
    "Given a comment you posted on lines 42 to 43, which made GitHub's thread 900, and another drafted in its thread since, "
    'when Post review counts what it sends, '
    'then it counts one reply, and no comment on lines (A724).',
    () {
      final toPost = ReviewToPost.of(PullReview.reviewOf(), [
        ReviewPage.note,
        draftOf(9, 'n1', 'Return before keeping it.'),
        PageEntry(
          kind: PageEntryKind.posted,
          at: DateTime(2026, 11, 23, 12),
          note: 'n1',
          sent: 'n9',
          github: 900,
        ),
        draftOf(10, 'n1', 'Or say why it stays.'),
      ]);

      expect(
        (comments: toPost.comments, replies: toPost.replies),
        (comments: 0, replies: 1),
      );
    },
  );

  test(
    'Given your review begun on GitHub with one comment, and a comment drafted here on lines 42 to 43, '
    'when Post review counts what it sends, '
    "then it counts the review begun on GitHub's one comment, the draft here waiting.",
    () {
      final toPost = ReviewToPost.of(
        PullReview.reviewOf(
          github: PullReview.githubOf(
            pending: const ReviewPending(
              id: 77,
              commit: ReviewPage.first,
              comments: [PullReview.firstComment],
            ),
          ),
        ),
        [ReviewPage.note, PullReview.lineDrafted],
      );

      expect(
        (count: toPost.count, pending: toPost.pending),
        (count: 1, pending: true),
      );
    },
  );

  test('Given your summary drafted and nothing else, '
      'when Post review counts what it sends, '
      'then it waits, with no comment counted.', () {
    final toPost = ReviewToPost.of(PullReview.reviewOf(), [
      PullReview.summaryAsked,
      PullReview.summaryDrafted,
    ]);

    expect((count: toPost.count, waits: toPost.waits), (count: 0, waits: true));
  });
}
