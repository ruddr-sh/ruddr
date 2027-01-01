import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Scrollable, ScrollableState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart' show PullStanding;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueTalk;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BarBadges, MoreBadges, PageBar;
import 'package:ruddr_flutter/src/shell/project_prs.dart' show IssueBadge;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;

import 'app.dart' show turnWheel;
import 'fixtures.dart' show MadeUp;
import 'motion.dart' show settle;
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart';
import 'pull_review_fixtures.dart' show PullReview;

// harbor's PR #5602's review, which says which issues it closes in its bar (A770).

/// harbor's PRs, PR #5602's review closing [closes], as its server tells them, its
/// description saying [says], and #5603's; #5602 standing on GitHub as [standing] says,
/// which its server doesn't tell unless given; harbor's issues #4007 and #3410, #4007's
/// post saying [posted] when given. tide, on GitHub too ([tideOnGitHub]), has an issue #7 and
/// a pull request of its own numbered #5602 ([tideRow]).
FakeBackend closingBackend({
  required List<PullRequestIssue>? closes,
  String says = 'Fixes #4007.',
  String? posted,
  PullStanding? standing,
}) {
  return FakeBackend(
    chats: [...MadeUp.chats, HarborAsk.releaseNotes],
    projects: [MadeUp.atlas, MadeUp.harborOnGitHub, tideOnGitHub],
    pullRequests: {
      MadeUp.harbor.id: HarborPulls.all,
      tideOnGitHub.id: [HarborPulls.tideTables],
    },
    pullOpens: {
      (MadeUp.harbor.id, 5602): HarborAsk.row,
      (MadeUp.harbor.id, 5603): dockRow,
      (tideOnGitHub.id, 5602): tideRow,
    },
    reviews: {
      HarborAsk.page: closingReview(
        closes: closes,
        says: says,
      ).withPullStanding(standing),
      dockRow.id: HarborAsk.reviewWithNoThreads,
      tideRow.id: HarborAsk.reviewWithNoThreads,
    },
    pageViews: {
      for (final page in [HarborAsk.page, dockRow.id, tideRow.id])
        page: AgentPageView(page: page, version: 0, file: ''),
    },
    issues: {
      (tideOnGitHub.id, 7): tidesIssue,
      for (final glance in HarborPulls.glances.values)
        (
          MadeUp.harbor.id,
          glance.number,
        ): glance.number == 4007 && posted != null
            ? saidAgain(glance, posted)
            : glance,
    },
  );
}

/// [issue] with its post saying [words].
IssueGlance saidAgain(IssueGlance issue, String words) => IssueGlance(
  number: issue.number,
  title: issue.title,
  url: issue.url,
  post: IssueComment(
    id: issue.post.id,
    login: issue.post.login,
    at: issue.post.at,
    body: words,
  ),
  comments: issue.comments,
  login: issue.login,
);

/// PR #5602's review, closing [closes], its description saying [says].
Review closingReview({
  required List<PullRequestIssue>? closes,
  String says = 'Fixes #4007.',
}) => HarborAsk.review
    .withGitHub(
      ReviewGitHub(
        talk: [
          ReviewTalk(
            kind: ReviewTalkKind.description,
            who: 'mira-k',
            at: HarborPulls.daysAgo(127),
            body: says,
          ),
          PullReview.push,
        ],
      ),
    )
    .withCloses(closes);

/// PR #5603's review's row, as the server opens it from the PR's.
final dockRow = AgentPage(
  id: const PageId(9603),
  project: MadeUp.harbor.id,
  topic: 'pr-harbor-dev-harbor-5603',
  chat: null,
  file: '',
  latestVersion: 0,
  kind: PageKind.review,
  openedAt: HarborPulls.drawnAt,
  notes: PageNotes.together,
  title: HarborPulls.dockId.title,
);

/// tide, on GitHub at tide-dev/tide.
final tideOnGitHub = Project(
  id: MadeUp.tide.id,
  name: MadeUp.tide.name,
  folder: MadeUp.tide.folder,
  palette: MadeUp.tide.palette,
  gitHub: 'tide-dev/tide',
);

/// tide's PR #5602's review's row, as the server opens it from the PR's.
final tideRow = AgentPage(
  id: const PageId(9702),
  project: tideOnGitHub.id,
  topic: 'pr-tide-dev-tide-5602',
  chat: null,
  file: '',
  latestVersion: 0,
  kind: PageKind.review,
  openedAt: HarborPulls.drawnAt,
  notes: PageNotes.together,
  title: HarborPulls.tideTables.title,
);

/// tide's issue #7.
final tidesIssue = IssueGlance(
  number: 7,
  title: 'The moon is a day late in March',
  url: 'https://github.com/tide-dev/tide/issues/7',
  post: IssueComment(
    id: 7,
    login: 'pierhand',
    at: HarborPulls.daysAgo(40),
    body: 'Every March, by a day.',
  ),
  login: 'pierhand',
);

/// The issues the review's bar names after its title, in order, by their badges.
String badgesInBar(WidgetTester tester) => [
  for (final badge in tester.widgetList<IssueBadge>(
    find.descendant(
      of: find.descendant(
        of: find.byType(PageBar),
        matching: find.byType(BarBadges),
      ),
      matching: find.byType(IssueBadge),
    ),
  ))
    '#${badge.issue.number}${badge.issue.open ? '' : ' closed'}',
].join(' ');

/// Five issues of harbor's, more than a phone's head has room to badge.
final fiveIssues = [
  for (final number in [4007, 3410, 4516, 5805, 4862])
    HarborPulls.issues[number]!,
];

/// The phone's review's head's count of the issues it has no room to badge.
Finder get moreIssues => find.byType(MoreBadges);

/// Taps that count, and waits out the sheet that lists them.
Future<void> tapMoreIssues(WidgetTester tester) async {
  await tester.tap(moreIssues);
  await settle(tester);
}

/// Issue [number]'s badge in the review's bar, not its row's in the lane.
Finder badgeInBar(int number) =>
    find.descendant(of: find.byType(BarBadges), matching: issueBadge(number));

/// Clicks issue [number]'s badge in the review's bar, with Shift held when [glance].
Future<void> clickBarBadge(
  WidgetTester tester,
  int number, {
  bool glance = false,
}) async {
  if (glance) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(badgeInBar(number));
  if (glance) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await settle(tester);
}

/// Clicks [words] in what was written on GitHub, of what shows, not in a row or a badge
/// beside it nor in what stands under it, and
/// lets what they open rest.
Future<void> clickNumber(WidgetTester tester, String words) async {
  await tester.tapOnText(
    find.textRange.ofSubstring(
      words,
      descendentOf: find.byType(TalkCard).hitTestable(),
    ),
  );
  await settle(tester);
}

/// A post of 40 lines apart, the 20th naming [number]: far more than a view shows.
String longPost(String number) => [
  for (var line = 1; line <= 40; line++)
    line == 20 ? 'As in $number.' : 'Line $line of the tide.',
].join('\n\n');

/// How far down the talk of the issue that shows stands.
double talkStands(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(IssueTalk).hitTestable(),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .pixels;

/// Reads down the issue that shows, [by] a mouse's wheel, and lets it rest.
Future<void> readDown(WidgetTester tester, double by) async {
  await turnWheel(
    tester,
    tester.getCenter(find.byType(IssueTalk).hitTestable()),
    by,
  );
  await settle(tester);
}
