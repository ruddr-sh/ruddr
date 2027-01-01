import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show PageCard;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;

import 'pull_says.dart';
import 'review_named.dart' show TwinReviews;
import 'work_fixtures.dart' show CodeWork;

/// The four PRs of harbor as design page 158 draws them (review-card/p1 A), on
/// Thursday, 19 November.
abstract final class FourPulls {
  /// Merged on Monday, your threads on it read.
  static final merged = SaidPull(
    number: 470,
    title: 'fix: Read a tide table with an hour missing',
    head: 'dd5deef5e4d3c2b1a09f8e7d6c5b4a3928170650',
    commits: 3,
    size: (files: 6, added: 218, removed: 48),
    pull: const ReviewPull(state: PullState.merged),
    group: ReviewGroup.reviewed,
    at: DateTime(2026, 11, 16, 11),
  );

  /// Open, tvaldez's approval in, its checks passed; you've read it.
  static final approved = SaidPull(
    number: 476,
    title: 'feat: Depths beside each `chart`',
    head: 'a41c9e2b1a09f8e7d6c5b4a39281706555443322',
    commits: 5,
    size: (files: 9, added: 412, removed: 96),
    pull: const ReviewPull(
      state: PullState.open,
      checks: PullChecks(checks: 48),
      move: 'Approved · tvaldez',
      approved: true,
    ),
    group: ReviewGroup.reviewed,
    at: DateTime(2026, 11, 18, 16),
  );

  /// Open, its changes requested, which is your move, three checks failed;
  /// its agent answered your note.
  static final yours = SaidPull(
    number: 479,
    title: 'docs: `wasm` in Safari',
    head: '74271bd0a1b2c3d4e5f60718293a4b5c6d7e8f90',
    commits: 1,
    size: (files: 1, added: 12, removed: 3),
    pull: const ReviewPull(
      state: PullState.open,
      checks: PullChecks(
        checks: 48,
        failedChecks: 3,
        failingCheck: 'build (safari)',
      ),
      move: 'Changes requested',
      yourMove: true,
    ),
    group: ReviewGroup.waitingOnYou,
    waits: WorkWaits.answer,
    at: DateTime(2026, 11, 19, 9, 12),
  );

  /// A draft nobody was asked to review, 31 of its 48 checks done; to review.
  static final draft = SaidPull(
    number: 481,
    title: 'feat: A week of tides with no network',
    head: 'c09be71f5e4d3c2b1a09f8e7d6c5b4a392817065',
    commits: 2,
    size: (files: 14, added: 530, removed: 71),
    pull: const ReviewPull(
      state: PullState.draft,
      checks: PullChecks(checks: 48, runningChecks: 17),
      move: 'No reviewer',
    ),
    group: ReviewGroup.toReview,
    at: DateTime(2026, 11, 19, 13, 30),
  );

  static final all = [merged, approved, yours, draft];
}

/// Design pages' review of harbor's branch `depths`, which has no PR: five
/// commits, up to a41c9e2, to review; opened yesterday.
abstract final class BranchReview {
  static const page = PageId(478);
  static const _head = 'a41c9e2b1a09f8e7d6c5b4a39281706555443322';

  static const _card = ChatReview(
    source: ReviewSource.branch,
    branch: 'depths',
    baseBranch: 'main',
    head: _head,
    fileCount: 9,
    commitCount: 5,
    size: (files: 9, added: 412, removed: 96),
    group: ReviewGroup.toReview,
  );

  /// The server with it alone, its page and its card in the chat.
  static FakeBackend backend() =>
      CodeWork.backend(
          work: const [],
          pages: [
            TwinReviews.rowOf(
              page,
              topic: 'branch-harbor-depths',
              repository: 'harbor',
              pull: null,
              title: 'depths',
            ),
          ],
          threads: {
            CodeWork.designPages.id: [
              PageCard(
                id: 'page:${page.value}',
                at: DateTime(2026, 11, 18, 16, 40),
                page: page,
              ),
            ],
          },
        )
        ..tellReview(
          TwinReviews.reviewOf(page, head: _head, url: null, title: null),
        )
        ..tellReviewCard(page, _card);
}
