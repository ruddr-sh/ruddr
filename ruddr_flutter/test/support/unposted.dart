import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/unposted.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/project_issues.dart'
    show IssueTabSwitch;
import 'package:ruddr_flutter/src/shell/project_prs.dart'
    show PullRequestLaneSwitch;
import 'package:ruddr_flutter/src/shell/project_unposted.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart' show mouseIn;
import 'fixtures.dart';
import 'issues.dart';
import 'motion.dart';
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart';
import 'review_fixtures.dart' show ReviewPage;

// What you haven't posted on GitHub, as a project's PRs and Issues list it
// (A398; github.md, *Drafts has a list*; design page 122): harbor's in the
// shapes the page draws them, in made-up titles, words and logins
// (AGENTS.md, *The open paths name neither*), and what the tests read of
// the view. You are harbor-owner, as on its PRs.

/// What waits for Post in harbor, as page 122 draws its rows, at
/// [HarborPulls.drawnAt].
abstract final class HarborUnposted {
  static const repository = 'harbor-dev/harbor';

  static DateTime _ago({int days = 0, int hours = 3}) =>
      HarborPulls.drawnAt.subtract(Duration(days: days, hours: hours));

  /// Your review of #5007, kept here today: comments, replies and a
  /// summary.
  static final review = Unposted(
    key: 'review/2/5007',
    kind: UnpostedKind.review,
    repository: repository,
    number: 5007,
    title: 'test: Berths no longer open as their tests are declared',
    author: 'nielsen',
    page: const PageId(507),
    comments: 6,
    replies: 2,
    summary: true,
    words:
        'The declare phase still opens the pool, so a file that holds none '
        'of these pays for it too.\n\nMoving it to `setUpAll` keeps it out.',
    writtenAt: _ago(),
  );

  /// Your review of #5690, begun on GitHub alone.
  static const begun = Unposted(
    key: 'review/2/5690',
    kind: UnpostedKind.review,
    repository: repository,
    number: 5690,
    title: 'feat: Tide tables and their references name their schema',
    author: 'fxharbor',
    begun: true,
  );

  /// Your review of #5603, which merged before you posted its two comments,
  /// 12 days ago.
  static final merged = Unposted(
    key: 'review/2/5603',
    kind: UnpostedKind.review,
    repository: repository,
    number: 5603,
    title: 'refactor(cli): Remove the hardcoded berth in relations',
    author: 'isakdock',
    state: UnpostedState.merged,
    posts: false,
    page: const PageId(563),
    comments: 2,
    words: 'This one is read twice.',
    writtenAt: _ago(days: 12),
  );

  static final reviews = [review, begun, merged];

  /// Two reviews you kept here after those, the newest first.
  static final newer = [
    Unposted(
      key: 'review/2/6201',
      kind: UnpostedKind.review,
      repository: repository,
      number: 6201,
      title: 'feat: A berth says who holds it',
      author: 'nielsen',
      page: const PageId(621),
      comments: 1,
      words: 'One name is enough here.',
      writtenAt: _ago(hours: 1),
    ),
    Unposted(
      key: 'review/2/6188',
      kind: UnpostedKind.review,
      repository: repository,
      number: 6188,
      title: 'fix: The tide of a harbor with no gauge is read once',
      author: 'isakdock',
      page: const PageId(618),
      comments: 1,
      words: 'The second read is the one to keep.',
      writtenAt: _ago(hours: 2),
    ),
  ];

  /// Your reply to #6153, drafted by Docs pass today.
  static final drafted = Unposted(
    key: 'reply/2/6153',
    kind: UnpostedKind.reply,
    repository: repository,
    number: 6153,
    title:
        'Harbor Studio 0.5.1 crashes on Windows (Arc, igd10.dll, '
        '0xc0000005) while a harbor is starting',
    author: 'jamelmoor',
    words:
        'Thank you for the dump. The driver is the one in the log, so a '
        'newer one should do.',
    writtenAt: _ago(),
    byChat: MadeUp.docsPass.id,
  );

  /// Your reply to #5921, an issue of yours, written two days ago.
  static final yours = Unposted(
    key: 'reply/2/5921',
    kind: UnpostedKind.reply,
    repository: repository,
    number: 5921,
    title:
        'Embedded test berths keep running after `dart test` exits and '
        'hold port 9090',
    author: 'harbor-owner',
    byYou: true,
    words: "It also happens with the analyzer's own runs, once in ten.",
    writtenAt: _ago(days: 2),
  );

  static final replies = [drafted, yours];

  /// Your reply [words], kept on its issue's card by the page's evening.
  static IssueReply replyOf(String words) =>
      IssueReply(words: words, at: _ago());

  /// #5921 as its glance reads it, your [reply] waiting on it, none unless
  /// given, [open] on GitHub.
  static IssueGlance issue({IssueReply? reply, bool open = true}) =>
      IssueGlance(
        number: yours.number,
        title: yours.title,
        url: 'https://github.com/$repository/issues/5921',
        open: open,
        post: IssueComment(
          id: 5921,
          login: 'harbor-owner',
          at: _ago(days: 12),
          body: 'The berths stay up once the tests are done.',
        ),
        comments: const [],
        reply: reply,
        login: 'harbor-owner',
      );

  /// harbor on GitHub, or [harbor] when given, with its open PRs, its open
  /// issues, #5921 among them, PR #5602's review, which no chat holds, its
  /// thread [thread], and what waits for Post: [waits].
  static FakeBackend backend({
    List<Unposted> waits = const [],
    List<PageEntry> thread = const [],
    List<IssueGlance>? issues,
    Project? harbor,
  }) => FakeBackend(
    chats: [...MadeUp.chats, HarborAsk.releaseNotes],
    projects: [MadeUp.atlas, harbor ?? MadeUp.harborOnGitHub, MadeUp.tide],
    pages: [HarborAsk.row],
    pullRequests: {MadeUp.harbor.id: HarborPulls.all},
    pullOpens: {(MadeUp.harbor.id, HarborAsk.pull.number): HarborAsk.row},
    reviews: {HarborAsk.page: HarborAsk.review},
    pageViews: {
      HarborAsk.page: AgentPageView(
        page: HarborAsk.page,
        version: 0,
        file: '',
        thread: thread,
      ),
    },
    reviewFiles: {
      (HarborAsk.page, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerAtHead,
    },
    projectIssues: {MadeUp.harbor.id: HarborIssues.all},
    issueLooks: {MadeUp.harbor.id: HarborIssues.looks},
    issues: {
      for (final issue in issues ?? [issue()])
        (MadeUp.harbor.id, issue.number): issue,
    },
    unposted: {MadeUp.harbor.id: waits},
  );
}

/// The list of what you haven't posted, on show.
Finder get unpostedList => find.byType(UnpostedList);

/// The row of what waits on pull request, or issue, [number].
Finder unpostedRow(int number) => find.byWidgetPredicate(
  (widget) => widget is UnpostedTile && widget.row.number == number,
);

/// [finder] within [number]'s row.
Finder inUnpostedRow(int number, Finder finder) =>
    find.descendant(of: unpostedRow(number), matching: finder);

/// The rows of what you haven't posted, top to bottom, by their numbers.
List<int> unpostedListed(WidgetTester tester) {
  final rows = [
    for (final row in tester.widgetList<UnpostedTile>(
      find.byType(UnpostedTile),
    ))
      (tester.getTopLeft(find.byWidget(row)).dy, row.row.number),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, number) in rows) number];
}

/// The words [number]'s row says, in reading order, its faces' initials
/// left out.
List<String> unpostedRead(WidgetTester tester, int number) => [
  for (final text in tester.widgetList<Text>(
    inUnpostedRow(number, find.byType(Text)),
  ))
    if ((text.textSpan?.toPlainText() ?? text.data ?? '') case final words
        when words.length > 2)
      words,
];

/// How many agents' faces [number]'s row draws.
int facesIn(int number) =>
    inUnpostedRow(number, find.byType(ChatAvatar)).evaluate().length;

/// The tabs of the view on show, as they read, "Unposted 3" last while
/// something waits, each once.
List<String> viewTabsRead(WidgetTester tester) {
  final read = <String>[];
  for (final text in tester.widgetList<Text>(
    find.descendant(of: viewTabs, matching: find.byType(Text)),
  )) {
    final words = text.textSpan?.toPlainText() ?? text.data ?? '';
    if (read.isEmpty || read.last != words) read.add(words);
  }
  return read;
}

/// The PRs' or the Issues' tabs, whichever view is on show.
Finder get viewTabs => find.byWidgetPredicate(
  (widget) => widget is PullRequestLaneSwitch || widget is IssueTabSwitch,
);

/// The tab whose words start with [label].
Finder viewTab(String label) =>
    find.descendant(of: viewTabs, matching: find.textContaining(label)).first;

/// Chooses the tab whose words start with [label], and lets its list come.
Future<void> chooseTab(WidgetTester tester, String label) async {
  await tester.tap(viewTab(label));
  await settle(tester);
}

/// Rests a mouse on [number]'s row, which shows its hover, and leaves it
/// there; the mouse.
Future<TestGesture> restOnUnposted(WidgetTester tester, int number) async {
  final mouse = await mouseIn(tester);
  final row = tester.getRect(unpostedRow(number));
  await mouse.moveTo(row.center);
  await mouse.moveTo(row.center + const Offset(1, 0));
  await settle(tester);
  return mouse;
}

/// The button of a row's hover that says [label], Post's by its words and
/// Delete's by its tip.
Finder unpostedAct(String label) => find.byWidgetPredicate(
  (widget) => switch (widget) {
    Button(label: final words) => words == label,
    IconButtonGhost(label: final words) => words == label,
    _ => false,
  },
);

/// What [number]'s row's hover holds, by their labels, while it shows.
List<String> unpostedHoverRead(WidgetTester tester, int number) => [
  for (final label in const ['Post review…', 'Post reply…', 'Delete'])
    if (inUnpostedRow(number, unpostedAct(label)).evaluate().isNotEmpty) label,
];

/// Clicks [label] in [number]'s row's hover, and takes the mouse away.
Future<void> clickInHover(WidgetTester tester, int number, String label) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(unpostedRow(number)));
  await settle(tester);
  await tester.tap(inUnpostedRow(number, unpostedAct(label)));
  await mouse.removePointer();
  await settle(tester);
}

/// Docs pass's chat, which drafts for you.
ChatId get docsPass => MadeUp.docsPass.id;
