import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// PR #212's threads with nothing in them for its agent (A715), as the server
// keeps them: each begins with a note of yours with no words.

/// Your comment on the picker's line 44, written for GitHub at 11:00, waiting
/// for Post review (S516): the note it began there, and the comment.
final commentWaits = [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime.utc(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: '',
    path: '${ReviewPage.picker}:44',
    address: ReviewPage.second,
  ),
  PageEntry(
    kind: PageEntryKind.draft,
    at: DateTime.utc(2026, 11, 23, 11),
    id: 'n5',
    note: 'n4',
    words: 'Keep it once.',
    byYou: true,
  ),
];

/// tvaldez's thread on GitHub, on the picker's lines 42 to 43, that you
/// resolved in Ruddr at 11:10 with no words of yours in it (S304): the note
/// that began there, and the resolve.
final resolvedWithNoWords = [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime.utc(2026, 11, 23, 11, 10),
    id: 'n7',
    note: 'n7',
    words: '',
    path: '${ReviewPage.picker}:42-43',
    github: 501,
  ),
  PageEntry(
    kind: PageEntryKind.resolve,
    at: DateTime.utc(2026, 11, 23, 11, 10),
    note: 'n7',
    upTo: 7,
    byYou: true,
  ),
];

/// What you wrote for its agent in that thread at 11:20, which opens it again
/// and waits for Send notes.
final writtenSince = PageEntry(
  kind: PageEntryKind.write,
  at: DateTime.utc(2026, 11, 23, 11, 20),
  id: 'n8',
  note: 'n7',
  words: 'Say why in a comment.',
);

/// GitHub's side of it, tvaldez commenting again at 12:00, which opens the
/// thread again.
final commentedSince = PullReview.githubOf(
  threads: [
    ReviewGitHubThread(
      id: 501,
      path: ReviewPage.picker,
      line: 43,
      startLine: 42,
      side: CodeSide.head,
      commit: ReviewPage.second,
      comments: [
        ...PullReview.thread.comments,
        ReviewGitHubComment(
          id: 502,
          who: 'tvaldez',
          at: DateTime.utc(2026, 11, 23, 12),
          body: 'Does a second pick ever come?',
        ),
      ],
    ),
  ],
);
