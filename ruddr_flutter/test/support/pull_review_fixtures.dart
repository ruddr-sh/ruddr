import 'package:ruddr_client/review_notes.dart' show reviewSummaryPath;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import 'review_fixtures.dart';

/// A PR's review of the picker (S258; A190), every word of it made up: PR
/// #212 of acme/rocket-sled, fxschwartz's, which tvaldez reviewed. Its
/// Conversation as GitHub keeps it, a thread of tvaldez's on the picker's
/// lines 42 to 43, your drafts for GitHub, and Post's sheet as the server
/// reads it.
abstract final class PullReview {
  static const url = 'https://github.com/acme/rocket-sled/pull/212';
  static const title = 'Pick a model from the list';

  /// The PR's author's face on GitHub, which never loads in a test.
  static const authorFace = 'https://avatars.example/fxschwartz.png';

  /// tvaldez's thread on the picker's lines 42 to 43 at the head.
  static final thread = ReviewGitHubThread(
    id: 501,
    path: ReviewPage.picker,
    line: 43,
    startLine: 42,
    side: CodeSide.head,
    commit: ReviewPage.second,
    comments: [
      ReviewGitHubComment(
        id: 501,
        who: 'tvaldez',
        at: DateTime.utc(2026, 11, 22, 16),
        body: 'Why return when the model is picked already?',
        url: '$url#discussion_r501',
      ),
    ],
  );

  // Its Conversation, oldest first.
  static final description = ReviewTalk(
    kind: ReviewTalkKind.description,
    who: 'fxschwartz',
    avatarUrl: authorFace,
    at: DateTime.utc(2026, 11, 22, 14),
    body: 'The picker keeps the model you pick until you pick another.',
  );
  static final push = ReviewTalk(
    kind: ReviewTalkKind.push,
    who: 'F. Schwartz',
    at: DateTime.utc(2026, 11, 22, 14, 5),
    commits: const [ReviewPage.first],
  );
  static final review = ReviewTalk(
    kind: ReviewTalkKind.review,
    who: 'tvaldez',
    at: DateTime.utc(2026, 11, 22, 16),
    body: 'Reads well. One question on the pick.',
    state: ReviewTalkState.commented,
    threads: const [501],
  );
  static final comment = ReviewTalk(
    kind: ReviewTalkKind.comment,
    who: 'fxschwartz',
    at: DateTime.utc(2026, 11, 23, 9),
    body: 'Answered on the lines, and pushed the fix.',
  );
  static final forcePush = ReviewTalk(
    kind: ReviewTalkKind.forcePush,
    who: 'fxschwartz',
    at: DateTime.utc(2026, 11, 23, 10),
    commits: const [ReviewPage.second],
  );

  /// Its own parts as gh read them, with [pending], your review begun on
  /// GitHub, when given, and its [threads] on GitHub, tvaldez's alone
  /// unless given.
  static ReviewGitHub githubOf({
    ReviewPending? pending,
    List<ReviewGitHubThread>? threads,
    String? login,
  }) => ReviewGitHub(
    login: login,
    talk: [description, push, review, comment, forcePush],
    threads: threads ?? [thread],
    pending: pending,
  );

  /// The PR's review, its own parts as [github] gives them, the newest of
  /// GitHub's comments you've seen come at [gitHubSeenAt] (A763).
  static Review reviewOf({ReviewGitHub? github, DateTime? gitHubSeenAt}) =>
      ReviewPage.reviewOf(
        source: ReviewSource.pr,
        url: url,
        title: title,
        github: github ?? githubOf(),
        state: ReviewPage.stateOf(gitHubSeenAt: gitHubSeenAt),
      );

  /// The PR's review once it closed (S291; review/p7 A: "A closed review
  /// keeps its threads, not its code"), as the server reads a closed one:
  /// no file, no commit and none of GitHub's own parts, your note on the
  /// picker's lines 42 to 43 ([ReviewPage.note]) outdated, its lines as it
  /// keeps them.
  static Review closedReview() => Review(
    page: ReviewPage.id,
    source: ReviewSource.pr,
    url: url,
    title: title,
    branch: 'picker',
    baseBranch: 'main',
    base: ReviewPage.base,
    head: ReviewPage.second,
    state: ReviewState(
      head: ReviewPage.second,
      places: {ReviewPage.note.id!: (path: null, side: CodeSide.head)},
    ),
  );

  /// Its review's close in its thread at 12:00 on 2026-11-23, as gh's read
  /// found the PR [how], merged or closed (S291).
  static PageEntry closeAs(ReviewClose how) => PageEntry(
    kind: PageEntryKind.close,
    at: DateTime(2026, 11, 23, 12),
    words: how.name,
    url: url,
  );

  /// The PR's review read before gh reads its own parts, as a server just
  /// started sends it first.
  static Review beforeGitHub() =>
      ReviewPage.reviewOf(source: ReviewSource.pr, url: url, title: title);

  /// The PR's review once an agent pushed a third commit to its branch,
  /// its own parts as [github] gives them, the newest of GitHub's comments
  /// you've seen come at [gitHubSeenAt] (A763).
  static Review atThird({ReviewGitHub? github, DateTime? gitHubSeenAt}) =>
      ReviewPage.atThird(
        source: ReviewSource.pr,
        url: url,
        title: title,
        github: github ?? githubOf(),
        gitHubSeenAt: gitHubSeenAt,
      );

  /// Your review's summary's thread, begun with Draft comment, and the
  /// summary its agent drafted there.
  static final summaryAsked = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: 'n8',
    note: 'n8',
    words: '',
    path: reviewSummaryPath,
    asksDraft: true,
  );
  static final summaryDrafted = PageEntry(
    kind: PageEntryKind.draft,
    at: DateTime(2026, 11, 23, 11, 2),
    id: 'n9',
    note: 'n8',
    words: 'The pick reads well; one early return explained on its lines.',
  );

  /// The comment its agent drafted on your note's lines, 42 to 43
  /// ([ReviewPage.note]).
  static final lineDrafted = PageEntry(
    kind: PageEntryKind.draft,
    at: DateTime(2026, 11, 23, 11, 4),
    id: 'n10',
    note: ReviewPage.note.id,
    words: 'Return before keeping it, so a second pick keeps nothing.',
  );

  /// The comments Post sends on lines, and the reply on tvaldez's thread,
  /// as its sheet lists them.
  static const firstComment = ReviewPostComment(
    note: 'n1',
    path: ReviewPage.picker,
    line: 13,
    startLine: 12,
    side: CodeSide.head,
    body: 'Watch the pick here, not in the list.',
  );
  static const secondComment = ReviewPostComment(
    note: 'n3',
    path: ReviewPage.picker,
    line: 43,
    startLine: 42,
    side: CodeSide.head,
    body: 'Return before keeping it, so a second pick keeps nothing.',
    touched: true,
  );
  static const reply = ReviewPostReply(
    note: 'n11',
    to: 501,
    path: ReviewPage.picker,
    line: 43,
    body: 'It returns so that a second pick of the same model keeps nothing.',
  );

  /// Post's sheet as the server reads it, sent as you-there, with
  /// [comments] on lines, [replies] after them and [summary], landing on
  /// the head, or [past] commits behind it; with [pendingId], your review
  /// begun on GitHub, and [waiting] drafts here behind it; read at
  /// [stamp].
  static ReviewPostSheet sheetOf({
    List<ReviewPostComment> comments = const [firstComment, secondComment],
    List<ReviewPostReply> replies = const [reply],
    String? summary = 'The pick reads well.',
    int past = 0,
    int? pendingId,
    int waiting = 0,
    String login = 'you-there',
    String stamp = 'stamp-212',
  }) => ReviewPostSheet(
    login: login,
    repository: 'acme/rocket-sled',
    number: 212,
    notifies: const ['fxschwartz', 'tvaldez'],
    review: ReviewPostReview(
      pendingId: pendingId,
      commit: ReviewPage.second,
      past: past,
      summary: summary,
      comments: comments,
    ),
    replies: replies,
    waiting: waiting,
    stamp: stamp,
  );

  /// A backend with the PR's review on Design pages' chat, [thread] as its
  /// page's thread, its own parts as [github] gives them, and its Post
  /// sheet as [sheet] reads, when given.
  static FakeBackend backend({
    List<PageEntry> thread = const [],
    ReviewGitHub? github,
    ReviewPostSheet? sheet,
  }) {
    final backend = ReviewPage.backend(
      view: ReviewPage.viewOf(thread),
      review: reviewOf(github: github),
    );
    if (sheet != null) backend.reviewPostSheets[ReviewPage.id] = sheet;
    return backend;
  }
}
