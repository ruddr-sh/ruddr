import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart' show DecisionText;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueTalk;
import 'package:ruddr_flutter/src/shell/message_fold.dart';
import 'package:ruddr_flutter/src/widgets/key_cap.dart';

import 'fixtures.dart';
import 'issues.dart';
import 'marks.dart' show drawnMarks;
import 'motion.dart';
import 'pull_review_fixtures.dart';

// The tags people write in their words on GitHub (L772; github.md, *GitHub's
// words*; design page 162): harbor's #6150 as that page draws it, or its post
// saying what a test gives it, and its folds.

/// #6150's post as design page 162 draws it: where it was first said, on a line
/// of its own, a key, a picture, and what its log says, folded.
const tideChartPost =
    '**Discussed in https://github.com/harbor-dev/harbor/discussions/6102**\n'
    '\n'
    '<div type="discussions-op-text">\n'
    '\n'
    '<sup>Originally posted by **mira-k** December 14</sup>\n'
    'The chart stays blank after the first sync. Press <kbd>R</kbd> to read it '
    'again, and it comes.\n'
    '\n'
    '<img width="1440" height="560" alt="The chart with no depths" '
    'src="https://github.com/user-attachments/assets/chart" />\n'
    '\n'
    '<details><summary>What the log says</summary>\n'
    '\n'
    '```\n'
    'sync   214 stations in 1.8 s\n'
    'chart  no depths for Harbor Point, waits for the next sync\n'
    '```\n'
    '\n'
    '</details>\n'
    '</div>';

/// quayside's comment on it there.
const tideChartComment =
    'Same here, on the phone too:\n'
    '\n'
    '<img width="412" alt="The phone, with the same chart" '
    'src="https://github.com/user-attachments/assets/phone">\n'
    '\n'
    'It comes after the second sync.';

/// #6150, its post by rhenley saying [post], and quayside's comments after it
/// each of [comments].
IssueGlance issueOf(String post, {List<String> comments = const []}) {
  final issue = HarborIssues.localDatabaseGlance;
  return IssueGlance(
    number: issue.number,
    title: 'The tide chart is blank after the first sync',
    url: issue.url,
    post: IssueComment(
      id: issue.post.id,
      login: issue.post.login,
      at: issue.post.at,
      body: post,
    ),
    comments: [
      for (final (at, body) in comments.indexed)
        IssueComment(
          id: 61501 + at,
          login: 'quayside',
          at: HarborIssues.ago(Duration(days: 3) - Duration(minutes: at)),
          body: body,
        ),
    ],
    login: issue.login,
  );
}

/// #6158, mbaker's, as it opens from a link.
final grpcGlance = IssueGlance(
  number: HarborIssues.grpc.number,
  title: HarborIssues.grpc.title,
  url: 'https://github.com/harbor-dev/harbor/issues/6158',
  post: IssueComment(
    id: 6158,
    login: HarborIssues.grpc.author,
    at: HarborIssues.grpc.openedAt,
    body: 'Two harbors could call each other.',
  ),
  comments: const [],
  login: 'harbor-owner',
);

/// harbor's issues, #6150 saying [post], then each of [comments].
FakeBackend backendOfIssue(String post, {List<String> comments = const []}) =>
    HarborIssues.backend()
      ..tellIssue(MadeUp.harbor.id, issueOf(post, comments: comments));

/// #6150 says [post] from then on, then each of [comments].
Future<void> saysNow(
  WidgetTester tester,
  FakeBackend backend,
  String post, {
  List<String> comments = const [],
}) async {
  backend.tellIssue(MadeUp.harbor.id, issueOf(post, comments: comments));
  await settle(tester);
}

/// PR #212's review, tvaldez's thread on the picker's lines saying [comments],
/// theirs, and its Conversation opening with [description], then, given one, with
/// their [review], which that thread is in; each at its place of [page], the pull
/// request's on GitHub, given it.
FakeBackend backendOfPull({
  required String description,
  required List<String> comments,
  String? review,
  String? page,
}) => PullReview.backend(
  github: ReviewGitHub(
    talk: [
      ReviewTalk(
        kind: ReviewTalkKind.description,
        who: PullReview.description.who,
        at: PullReview.description.at,
        body: description,
        url: page,
      ),
      if (review != null)
        ReviewTalk(
          kind: ReviewTalkKind.review,
          who: PullReview.review.who,
          at: PullReview.review.at,
          body: review,
          state: PullReview.review.state,
          threads: [PullReview.thread.id],
        ),
    ],
    threads: [
      ReviewGitHubThread(
        id: PullReview.thread.id,
        path: PullReview.thread.path,
        line: PullReview.thread.line,
        startLine: PullReview.thread.startLine,
        side: PullReview.thread.side,
        commit: PullReview.thread.commit,
        comments: [
          for (final (at, body) in comments.indexed)
            ReviewGitHubComment(
              id: PullReview.thread.id + at,
              who: 'tvaldez',
              at: PullReview.thread.comments.single.at.add(
                Duration(minutes: at),
              ),
              body: body,
              url: page == null
                  ? null
                  : '$page#discussion_r${PullReview.thread.id + at}',
            ),
        ],
      ),
    ],
  ),
);

/// What the words of #6150's post draw, each paragraph with its marks
/// ([drawnMarks]).
List<String> postDrawn(WidgetTester tester) => drawnMarks(
  tester,
  find
      .descendant(
        of: find.byType(IssueTalk),
        matching: find.byType(DecisionText),
      )
      .first,
);

/// The words [within] draws, as you read them, one paragraph a line.
String readIn(WidgetTester tester, Finder within) => [
  for (final words in tester.widgetList<RichText>(
    find.descendant(of: within, matching: find.byType(RichText)),
  ))
    words.text.toPlainText(includePlaceholders: false),
].join('\n');

/// The keys drawn, by what each says.
List<String> keysDrawn(WidgetTester tester) => [
  for (final key in tester.widgetList<KeyCap>(find.byType(KeyCap))) key.name,
];

/// The words [words] drawn on their own, as a fold's name, or some raised.
Finder drawn(String words) => find.text(words, findRichText: true);

/// Presses the fold named [name], and waits out what that moves.
Future<void> pressFold(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: find.byType(MessageFold), matching: drawn(name)),
  );
  await settle(tester);
}
