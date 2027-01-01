import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat, ChatId;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPageView;
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/github_row.dart' show GitHubRowTitle;
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import 'app.dart' show mouseIn;
import 'fixtures.dart';
import 'motion.dart';
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart';
import 'review_fixtures.dart' show ReviewPage;

// A project's Issues view (A400; github.md, *Issues*, *The list*; design page
// 106): harbor's open issues in the shapes page 106 draws its list's, in
// made-up titles and logins (AGENTS.md, *The open paths name neither*),
// and what the tests read of the view. You are harbor-owner, as on the PRs.

/// harbor's open issues as design page 106 draws its list, at [drawnAt],
/// your last look at each tab a day before it.
abstract final class HarborIssues {
  /// When the page drew them.
  static final drawnAt = HarborPulls.drawnAt;

  /// [span] before [drawnAt].
  static DateTime ago(Duration span) => drawnAt.subtract(span);

  /// Your last look at each tab: a day before [drawnAt].
  static final looked = ago(const Duration(days: 1));
  static final looks = IssueLooks(
    yours: looked,
    collaborators: looked,
    community: looked,
  );

  /// Community's, new since you looked: coppercleric answered 13 h ago,
  /// and PR #5602 closes it.
  static final poolTimeout = ProjectIssue(
    number: 5983,
    title: "Make the berth pool's `wait` timeout configurable",
    author: 'tkettle',
    group: PullRequestLane.community,
    labels: const ['enhancement'],
    openedAt: ago(const Duration(days: 40)),
    lastWord: IssueWord(
      login: 'coppercleric',
      at: ago(const Duration(hours: 13)),
    ),
    othersAt: ago(const Duration(hours: 13)),
    pulls: [HarborAsk.pull.number],
  );

  /// Community's, new since you looked: opened 5 h ago, no reply yet.
  static final grpc = ProjectIssue(
    number: 6158,
    title: 'Adding gRPC for harbor-to-harbor calls',
    author: 'mbaker',
    group: PullRequestLane.community,
    openedAt: ago(const Duration(hours: 5)),
    othersAt: ago(const Duration(hours: 5)),
  );

  /// Community's, from before you looked: opened 4 days ago, no reply yet.
  static final localDatabase = ProjectIssue(
    number: 6150,
    title: 'harbor could not create the local berth database',
    author: 'rhenley',
    group: PullRequestLane.community,
    labels: const ['bug'],
    openedAt: ago(const Duration(days: 4)),
    othersAt: ago(const Duration(days: 4)),
  );

  /// Community's, from before you looked: nielsen answered 3 days ago.
  static final tideSchema = ProjectIssue(
    number: 6115,
    title: 'Tide tables in a schema of their own',
    author: 'nielsen',
    group: PullRequestLane.community,
    openedAt: ago(const Duration(days: 9)),
    lastWord: IssueWord(login: 'mbaker', at: ago(const Duration(days: 3))),
    othersAt: ago(const Duration(days: 3)),
  );

  /// Collaborators', yours as you opened it: quayside answered 2 days ago.
  static final cliFlag = ProjectIssue(
    number: 6021,
    title: 'The CLI forgets `--berth` on restart',
    author: 'harbor-owner',
    byYou: true,
    yours: true,
    group: PullRequestLane.collaborators,
    openedAt: ago(const Duration(days: 20)),
    lastWord: IssueWord(login: 'quayside', at: ago(const Duration(days: 2))),
    othersAt: ago(const Duration(days: 2)),
  );

  /// Collaborators', yours as you're assigned to it, your own reply its
  /// last word.
  static final tideDrift = ProjectIssue(
    number: 5940,
    title: 'Tide tables drift after a migration',
    author: 'quayside',
    yours: true,
    group: PullRequestLane.collaborators,
    openedAt: ago(const Duration(days: 30)),
    lastWord: IssueWord(
      login: 'harbor-owner',
      byYou: true,
      at: ago(const Duration(hours: 2)),
    ),
    othersAt: ago(const Duration(days: 30)),
  );

  /// Collaborators', one you only answered: not yours.
  static final limitsPage = ProjectIssue(
    number: 5877,
    title: 'Docs: the berth limits page is out of date',
    author: 'pierhand',
    group: PullRequestLane.collaborators,
    openedAt: ago(const Duration(days: 50)),
    lastWord: IssueWord(
      login: 'harbor-owner',
      byYou: true,
      at: ago(const Duration(days: 6)),
    ),
    othersAt: ago(const Duration(days: 50)),
  );

  /// Collaborators', started in Docs pass.
  static final testBerths = ProjectIssue(
    number: 5921,
    title: 'Embedded test berths',
    author: 'driftnet',
    group: PullRequestLane.collaborators,
    openedAt: ago(const Duration(days: 12)),
    lastWord: IssueWord(login: 'driftnet', at: ago(const Duration(days: 8))),
    othersAt: ago(const Duration(days: 8)),
    chat: MadeUp.docsPass.id,
  );

  static final all = [
    poolTimeout,
    grpc,
    localDatabase,
    tideSchema,
    cliFlag,
    tideDrift,
    limitsPage,
    testBerths,
  ];

  /// Issue [number], [title], as you open it on GitHub at [at], which
  /// nobody answered yet.
  static ProjectIssue opened(
    int number,
    String title, {
    required DateTime at,
  }) => ProjectIssue(
    number: number,
    title: title,
    author: 'harbor-owner',
    byYou: true,
    yours: true,
    group: PullRequestLane.collaborators,
    openedAt: at,
  );

  /// [count] of Community's issues, as many as a big repository holds
  /// open, each answered an hour after the one before it, none new.
  static List<ProjectIssue> many(int count) => [
    for (var at = 0; at < count; at++)
      ProjectIssue(
        number: 7000 + at,
        title: 'Berth $at drifts after a tide',
        author: 'tkettle',
        group: PullRequestLane.community,
        openedAt: ago(Duration(days: 60, hours: at)),
        lastWord: IssueWord(
          login: 'mbaker',
          at: ago(Duration(days: 2, hours: at)),
        ),
        othersAt: ago(Duration(days: 2, hours: at)),
      ),
  ];

  /// [row] opened, its post its author's as it opened, with no comment.
  static IssueGlance glanceOf(ProjectIssue row) => IssueGlance(
    number: row.number,
    title: row.title,
    url: 'https://github.com/harbor-dev/harbor/issues/${row.number}',
    post: IssueComment(
      id: row.number,
      login: row.author,
      at: row.openedAt,
      body: 'It drifts a little more each tide.',
    ),
    comments: const [],
    login: 'harbor-owner',
  );

  /// #6150's text and a comment, which Find reads.
  static final localDatabaseGlance = IssueGlance(
    number: localDatabase.number,
    title: localDatabase.title,
    url: 'https://github.com/harbor-dev/harbor/issues/6150',
    post: IssueComment(
      id: 6150,
      login: 'rhenley',
      at: localDatabase.openedAt,
      body: 'Starting a berth fails before the first migration.',
    ),
    comments: [
      IssueComment(
        id: 61501,
        login: 'quayside',
        at: ago(const Duration(days: 3)),
        body: 'The socket path is too long on Windows.',
      ),
    ],
    login: 'harbor-owner',
  );

  /// harbor's open PRs, #5602 closing [issue] besides #4007, as the server
  /// has the issue's row name it ([ProjectIssue.pulls]).
  static List<PullRequest> pullsClosing(ProjectIssue issue) => [
    for (final pull in HarborPulls.all)
      if (pull.number == HarborPulls.tideTables.number)
        PullRequest(
          number: pull.number,
          title: pull.title,
          author: pull.author,
          closes: [
            ...pull.closes,
            PullRequestIssue(
              number: issue.number,
              title: issue.title,
              openedAt: issue.openedAt,
            ),
          ],
          lane: pull.lane,
          move: pull.move,
          onYou: pull.onYou,
          lines: pull.lines,
          files: pull.files,
          checks: pull.checks,
          openedAt: pull.openedAt,
        )
      else
        pull,
  ];

  /// The made-up projects' chats, Release notes among harbor's and [chats]
  /// besides, harbor's open PRs, #5602 closing [poolTimeout], its review no chat
  /// holds, and its open [issues], every one unless given, their [glances],
  /// #6150's unless given, and your [looks] at its tabs, a day ago unless given;
  /// [harbor] on GitHub alone unless given, as with your fork beside its source,
  /// whose own issues are [others], by repository (S673); the chats' [threads]
  /// empty unless given.
  static FakeBackend backend({
    List<ProjectIssue>? issues,
    IssueLooks? looks,
    Project? harbor,
    Map<String, List<ProjectIssue>> others = const {},
    List<Chat> chats = const [],
    List<IssueGlance>? glances,
    Map<ChatId, List<ThreadItem>> threads = const {},
    Map<ChatId, List<ChatThread>> chatThreads = const {},
    Map<ChatThreadId, List<ThreadItem>> threadItems = const {},
  }) => FakeBackend(
    chats: [...MadeUp.chats, HarborAsk.releaseNotes, ...chats],
    threads: threads,
    chatThreads: chatThreads,
    threadItems: threadItems,
    projects: [MadeUp.atlas, harbor ?? MadeUp.harborOnGitHub, MadeUp.tide],
    pullRequests: {MadeUp.harbor.id: pullsClosing(poolTimeout)},
    repositoryIssues: others,
    pullOpens: {(MadeUp.harbor.id, HarborAsk.pull.number): HarborAsk.row},
    reviews: {HarborAsk.page: HarborAsk.review},
    pageViews: {
      HarborAsk.page: const AgentPageView(
        page: HarborAsk.page,
        version: 0,
        file: '',
      ),
    },
    reviewFiles: {
      (HarborAsk.page, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerAtHead,
    },
    projectIssues: {MadeUp.harbor.id: issues ?? all},
    issueLooks: {MadeUp.harbor.id: looks ?? HarborIssues.looks},
    issues: {
      for (final glance in glances ?? [localDatabaseGlance])
        (MadeUp.harbor.id, glance.number): glance,
    },
  );
}

/// The open issues of harbor-owner/harbor, your fork of harbor-dev/harbor,
/// as its own, at [HarborIssues.drawnAt] (S673).
abstract final class HarborForkIssues {
  /// Collaborators', by the number of [HarborIssues.testBerths], which was
  /// started in no chat.
  static final deck = ProjectIssue(
    number: 5921,
    title: 'Sand the deck of berth 4',
    author: 'quayside',
    group: PullRequestLane.collaborators,
    openedAt: HarborIssues.ago(const Duration(days: 3)),
    othersAt: HarborIssues.ago(const Duration(days: 3)),
  );

  /// Collaborators', yours as you opened it.
  static final buoys = ProjectIssue(
    number: 12,
    title: 'Paint the channel buoys',
    author: 'harbor-owner',
    byYou: true,
    yours: true,
    group: PullRequestLane.collaborators,
    openedAt: HarborIssues.ago(const Duration(days: 5)),
  );

  static final all = [deck, buoys];
}

/// Starts the app on [backend] in Projects on harbor, showing its Issues,
/// with [overrides], in a [window] so big, else the page's.
Future<void> startOnIssues(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
  Size? window,
}) => startOnHarbor(
  tester,
  backend,
  page: ProjectPage.issues,
  overrides: overrides,
  window: window,
);

/// The Issues view's list.
Finder get issuesList => find.byType(ProjectIssuesList);

/// Issue [number]'s row.
Finder issueRow(int number) => find.byWidgetPredicate(
  (widget) => widget is IssueTile && widget.row.number == number,
);

/// Issue [number]'s title in its row, where a click opens the issue: the row's
/// middle can be its pull request's badge, which opens that one's review.
Finder issueRowTitle(int number) =>
    inIssueRow(number, find.byType(GitHubRowTitle));

/// Clicks issue [number]'s row by its title.
Future<void> clickIssueRow(WidgetTester tester, int number) =>
    tester.tap(issueRowTitle(number));

/// Clicks issue [number]'s row with Shift held, as a glance opens it.
Future<void> shiftClickIssueRow(WidgetTester tester, int number) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await clickIssueRow(tester, number);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

/// The numbers of the rows the list draws, top to bottom.
List<int> listedIssues(WidgetTester tester) {
  final rows = tester.widgetList<IssueTile>(find.byType(IssueTile)).toList()
    ..sort(
      (a, b) => tester
          .getTopLeft(find.byWidget(a))
          .dy
          .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
    );
  return [for (final row in rows) row.row.number];
}

/// What the list reads, top to bottom: its heads and lines by their words,
/// the line of what came in since it opened, of a Find or a filter with none, and
/// of how many more there are, there or in another tab, among them, each row by its
/// number, as `#5983`.
List<String> issuesListed(WidgetTester tester) {
  bool listed(String words) =>
      words == 'NEW SINCE YOU LAST LOOKED' ||
      words == ProjectIssuesList.agentsLabel.toUpperCase() ||
      words == 'EARLIER' ||
      words.endsWith(' new since you opened it') ||
      RegExp(r'^\d+ more').hasMatch(words) ||
      words == ProjectIssuesList.noneWithPullLabel ||
      words == ProjectIssuesList.nothingFoundLabel;
  final heads = [
    for (final element
        in find
            .descendant(of: issuesList, matching: find.byType(Text))
            .evaluate())
      if (element.widget case final Text text)
        if (text.data ?? text.textSpan?.toPlainText() case final words?
            when listed(words))
          (tester.getTopLeft(find.byWidget(text)).dy, words),
  ];
  final rows = [
    for (final row in tester.widgetList<IssueTile>(find.byType(IssueTile)))
      (tester.getTopLeft(find.byWidget(row)).dy, '#${row.row.number}'),
  ];
  final all = [...heads, ...rows]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, words) in all) words];
}

/// What the list says in its rows' place, as the wait of a reading, why it
/// failed, or that there are none; none while it lists rows.
List<String> issuesWaitRead(WidgetTester tester) =>
    issuesListed(tester).isNotEmpty
    ? const []
    : [
        for (final text in tester.widgetList<Text>(
          find.descendant(of: issuesList, matching: find.byType(Text)),
        ))
          ?text.data,
      ];

/// What the Issues' tabs say, each with how many it holds, in one line:
/// `Yours 2 / Collaborators 4 / Community 4`.
String issueTabsRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(IssueTabSwitch),
      matching: find.byType(Text),
    ),
  ))
    ?(text.data ?? text.textSpan?.toPlainText()),
].join(' / ');

/// The number of the topmost row the list shows whole.
int firstIssueInView(WidgetTester tester) {
  final top = tester.getTopLeft(issuesList).dy;
  final rows = [
    for (final row in tester.widgetList<IssueTile>(find.byType(IssueTile)))
      (tester.getTopLeft(find.byWidget(row)).dy, row.row.number),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return rows.firstWhere((row) => row.$1 >= top).$2;
}

/// The number of the lowest row the list shows whole.
int lastIssueInView(WidgetTester tester) {
  final foot = tester.getRect(issuesList).bottom;
  final rows = [
    for (final row in tester.widgetList<IssueTile>(find.byType(IssueTile)))
      (tester.getRect(find.byWidget(row)).bottom, row.row.number),
  ]..sort((a, b) => b.$1.compareTo(a.$1));
  return rows.firstWhere((row) => row.$1 <= foot).$2;
}

/// Shows [tab] of the Issues view, by its tab in the head.
Future<void> showIssueTab(WidgetTester tester, IssueTab tab) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(IssueTabSwitch),
          matching: find.textContaining(tab.label),
        )
        .first,
  );
  await settle(tester);
}

/// Rests a mouse on issue [number]'s row, which shows its hover, and
/// leaves it there; the mouse.
Future<TestGesture> restOnIssue(WidgetTester tester, int number) async {
  final mouse = await mouseIn(tester);
  final row = tester.getRect(issueRow(number));
  await mouse.moveTo(row.center);
  await mouse.moveTo(row.center + const Offset(1, 0));
  await settle(tester);
  return mouse;
}

/// [finder] within issue [number]'s row.
Finder inIssueRow(int number, Finder finder) =>
    find.descendant(of: issueRow(number), matching: finder);

/// Start's sheet, while it's open.
Finder get startSheet => find.byType(StartIssueSheet);

/// [finder] within Start's sheet.
Finder inStartSheet(Finder finder) =>
    find.descendant(of: startSheet, matching: finder);

/// Rests a mouse on issue [number]'s row and clicks its Start, which opens
/// its sheet, and leaves the mouse there; the mouse.
Future<TestGesture> openStart(WidgetTester tester, int number) async {
  final mouse = await restOnIssue(tester, number);
  await tester.tap(inIssueRow(number, find.text(StartIssueSheet.head)));
  await settle(tester);
  return mouse;
}

/// Clicks [words] in Start's sheet.
Future<void> clickInStart(WidgetTester tester, String words) async {
  await tester.tap(inStartSheet(find.text(words)));
  await settle(tester);
}
