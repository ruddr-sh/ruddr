import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/model/review.dart';

import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// A comment on a removed line of a renamed file, as GitHub has it (A730): on
// the base's side, its file by the name it has at the head.

/// tvaldez's thread on GitHub on the removed line 12 of old_picker.dart,
/// which PR #212 renamed to picker.dart.
final removedLineThread = ReviewGitHubThread(
  id: 501,
  path: ReviewPage.picker,
  line: 12,
  side: CodeSide.base,
  commit: ReviewPage.second,
  comments: [
    ReviewGitHubComment(
      id: 501,
      who: 'tvaldez',
      at: DateTime.utc(2026, 11, 22, 16),
      body: 'Why not keep this one?',
    ),
  ],
);

/// PR #212's review, the picker renamed in it, GitHub's thread on its removed
/// line, and [thread] on its page.
FakeBackend renamedPull({List<PageEntry> thread = const []}) =>
    ReviewPage.backend(
      view: ReviewPage.viewOf(thread),
      review: ReviewPage.reviewOf(
        files: [ReviewPage.renamedPicker],
        source: ReviewSource.pr,
        url: PullReview.url,
        title: PullReview.title,
        github: PullReview.githubOf(
          threads: [removedLineThread],
          login: 'you-there',
        ),
      ),
    );
