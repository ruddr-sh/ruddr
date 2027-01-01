import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/collaborators_list.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueView;
import 'package:ruddr_flutter/src/shell/github_row.dart' show commentWho;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show GroupRow;
import 'package:ruddr_flutter/src/shell/project_prs.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectPageView;
import 'package:ruddr_flutter/src/shell/pull_actions.dart' show PullStateMark;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart'
    show Button, IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/github_face.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show PixelLine;

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'motion.dart';
import 'phone.dart' show phoneDrawing, setWindowSize;
import 'project_terminals.dart' show waitOutMotion;
import 'wait_faces.dart' show ruddrFaceIn;

// A project's PRs view (A381; github.md, *PR lanes and a project's PRs*;
// design page 98): harbor's open pull requests in the shapes page 98 draws
// a lane's, in made-up titles and logins (AGENTS.md, *The open paths name
// neither*), and what the tests read of the view.

/// harbor's open pull requests as design page 98 draws its lanes, at
/// [drawnAt]: Collaborators' 14 rows, its 2 upgrades by dependabot, both
/// failing CI, and its 11 drafts, 27 in all, and Community's 48, 4 of them
/// drafts.
abstract final class HarborPulls {
  /// When the page drew them.
  static final drawnAt = DateTime(2026, 12, 20, 22);

  /// [days] days and a few hours before [drawnAt], as a pull request
  /// opened then is [days] days old.
  static DateTime daysAgo(int days) =>
      drawnAt.subtract(Duration(days: days, hours: 3));

  /// The issues its pull requests close, by number, as their badges'
  /// cards show them.
  static final issues = {
    4007: PullRequestIssue(
      number: 4007,
      title: 'Tide tables read differently in the CLI and the server',
      comments: 1,
      labels: const [],
      openedAt: daysAgo(140),
    ),
    3410: PullRequestIssue(
      number: 3410,
      title: 'Configure a database schema for each harbor',
      comments: 3,
      labels: const ['enhancement', 'area: models', 'area: database'],
      openedAt: daysAgo(400),
    ),
    4862: PullRequestIssue(
      number: 4862,
      title: 'Relations on berth ids lose their parsed types',
      comments: 2,
      labels: const ['bug'],
      openedAt: daysAgo(290),
    ),
    4516: PullRequestIssue(
      number: 4516,
      title: 'Schedules that react to database events',
      comments: 5,
      labels: const ['enhancement'],
      openedAt: daysAgo(330),
    ),
    5805: PullRequestIssue(
      number: 5805,
      title: "The upgrade can't replace a running CLI on Windows",
      comments: 1,
      labels: const ['bug', 'platform: windows'],
      openedAt: daysAgo(40),
    ),
    6130: PullRequestIssue(
      number: 6130,
      title: "Tokens that aren't JWTs fill the log",
      comments: 0,
      labels: const ['bug'],
      openedAt: daysAgo(9),
    ),
    2949: PullRequestIssue(
      number: 2949,
      title: 'An --org flag for harbor create',
      comments: 4,
      labels: const ['enhancement'],
      openedAt: daysAgo(520),
    ),
    2100: PullRequestIssue(
      number: 2100,
      title: 'Sign in without a password',
      comments: 12,
      labels: const ['enhancement', 'area: auth'],
      openedAt: daysAgo(700),
    ),
  };

  /// The issues its pull requests close as their glances read them, by
  /// number (github-prs/p4 A): #3410's opening post, with a heading, words
  /// in code and a block of it, and its three comments; #4007's post and
  /// its one. Your login on GitHub is harbor-owner.
  static final glances = {
    3410: IssueGlance(
      number: 3410,
      title: 'Configure a database schema for each harbor',
      labels: const ['enhancement', 'area: models', 'area: database'],
      url: 'https://github.com/harbor-dev/harbor/issues/3410',
      post: IssueComment(
        id: 3410,
        login: 'quayside',
        association: 'MEMBER',
        at: daysAgo(400),
        body: issuePost,
      ),
      comments: [
        IssueComment(
          id: 77001,
          login: 'ferrylane',
          at: daysAgo(80),
          body: 'any progress on this?',
        ),
        IssueComment(
          id: 77002,
          login: 'quayside',
          association: 'MEMBER',
          at: daysAgo(77),
          body: 'Hey @ferrylane, no progress to report on this yet.',
        ),
        IssueComment(
          id: 77003,
          login: 'driftnet',
          association: 'CONTRIBUTOR',
          at: daysAgo(20),
          body: "Postgres's `search_path` solves this, for now.",
        ),
      ],
      login: 'harbor-owner',
    ),
    4007: IssueGlance(
      number: 4007,
      title: 'Tide tables read differently in the CLI and the server',
      url: 'https://github.com/harbor-dev/harbor/issues/4007',
      post: IssueComment(
        id: 4007,
        login: 'pierhand',
        at: daysAgo(140),
        body: 'The CLI rounds a tide to the minute; the server keeps seconds.',
      ),
      comments: [
        IssueComment(
          id: 77101,
          login: 'tolsen',
          association: 'COLLABORATOR',
          at: daysAgo(139),
          body: 'Confirmed on 2.4.',
        ),
      ],
      login: 'harbor-owner',
    ),
  };

  /// #3410's opening post, Markdown with a heading, words in code and a
  /// block of it.
  static const issuePost =
      '### Problem to solve\n'
      '\n'
      "harbor puts every table in the database's default schema, which "
      'keeps a large harbor from grouping its tables.\n'
      '\n'
      '### Proposal\n'
      '\n'
      'Name a default schema in `generator.yaml`, under `database`:\n'
      '\n'
      '```yaml\n'
      'database:\n'
      '  default_schema: berths\n'
      '```';

  /// Pinned, and Review requested again of you.
  static final berthFixtures = PullRequest(
    number: 5007,
    title: 'test: Avoid building berth fixtures at declare time',
    author: 'tolsen',
    avatarUrl: 'https://avatars.example/u/tolsen',
    lane: PullRequestLane.collaborators,
    move: 'Review requested again',
    onYou: true,
    requestedAgain: true,
    lines: 10096,
    files: 593,
    checks: 500,
    failedChecks: 3,
    failingCheck: 'Berth E2E tests',
    openedAt: daysAgo(237),
    pin: 0,
  );

  static final tideTables = PullRequest(
    number: 5602,
    title: 'fix: Parse tide tables the same way in every reader',
    author: 'mira-k',
    closes: [issues[4007]!],
    lane: PullRequestLane.collaborators,
    move: 'Review requested',
    onYou: true,
    lines: 1515,
    files: 74,
    checks: 480,
    openedAt: daysAgo(127),
  );

  static final dockId = PullRequest(
    number: 5603,
    title: 'refactor(cli): Drop the hardcoded dock id from relations',
    author: 'mira-k',
    lane: PullRequestLane.collaborators,
    move: 'Review requested',
    onYou: true,
    lines: 329,
    files: 7,
    generatedLines: 38,
    checks: 481,
    openedAt: daysAgo(126),
  );

  /// Requested of your team, with your review of it pending.
  static final qualifiedTables = PullRequest(
    number: 5690,
    title: 'feat: Generate schema-qualified tables and migrations',
    author: 'jbollard',
    closes: [issues[3410]!],
    lane: PullRequestLane.collaborators,
    move: 'Review requested · @core',
    onYou: true,
    lines: 3002,
    files: 32,
    generatedLines: 492,
    checks: 481,
    failedChecks: 1,
    failingCheck: 'Integration tests (server)',
    openedAt: daysAgo(103),
    reviewPending: true,
  );

  static final bugReports = PullRequest(
    number: 5902,
    title: "feat: Add a bug report tool for agents' reports",
    author: 'mira-k',
    lane: PullRequestLane.collaborators,
    move: 'Review requested',
    onYou: true,
    lines: 1174,
    files: 6,
    checks: 481,
    openedAt: daysAgo(59),
  );

  /// No check ran on it.
  static final parsedRelations = PullRequest(
    number: 4863,
    title: 'fix: Add parsed relations to berth id fields',
    author: 'renata-v',
    closes: [issues[4862]!],
    lane: PullRequestLane.collaborators,
    move: 'Waiting on renata-v',
    lines: 137,
    files: 6,
    generatedLines: 25000,
    openedAt: daysAgo(277),
  );

  /// Past GitHub's diff limit, some of its lines uncounted.
  static final reactiveSchedules = PullRequest(
    number: 4882,
    title: 'feat: Add reactive schedules for event-driven berths',
    author: 'jbollard',
    closes: [issues[4516]!],
    lane: PullRequestLane.collaborators,
    move: 'No reviewer',
    lines: 1800,
    files: 26,
    generatedLines: 85000,
    uncounted: true,
    checks: 88,
    openedAt: daysAgo(272),
  );

  /// Yours.
  static final webDesign = PullRequest(
    number: 5812,
    title: 'docs: Design the web integration with harbor',
    author: 'harbor-owner',
    byYou: true,
    lane: PullRequestLane.collaborators,
    move: 'No reviewer',
    lines: 621,
    files: 3,
    checks: 3,
    openedAt: daysAgo(81),
  );

  static final flushFiles = PullRequest(
    number: 6085,
    title: 'fix(harbor_postgres): Flush files before renaming them',
    author: 'tolsen',
    lane: PullRequestLane.collaborators,
    move: 'Waiting on tolsen',
    lines: 247,
    files: 12,
    checks: 499,
    failedChecks: 1,
    failingCheck: 'Berth E2E tests',
    openedAt: daysAgo(18),
  );

  static final upgradeOnWindows = PullRequest(
    number: 6087,
    title: 'fix: Let the upgrade replace the running CLI on Windows',
    author: 'tolsen',
    closes: [issues[5805]!],
    lane: PullRequestLane.collaborators,
    move: 'Waiting on tolsen',
    lines: 474,
    files: 11,
    checks: 501,
    failedChecks: 3,
    failingCheck: 'Concurrent integration tests',
    openedAt: daysAgo(17),
  );

  static final bumpRouter = PullRequest(
    number: 6112,
    title: 'chore: Bump the router to 2.1.1',
    author: 'tolsen',
    lane: PullRequestLane.collaborators,
    move: 'Approved',
    lines: 16,
    files: 6,
    checks: 499,
    failedChecks: 1,
    failingCheck: 'CLI e2e tests',
    openedAt: daysAgo(12),
  );

  /// One file.
  static final scaleToZero = PullRequest(
    number: 6128,
    title: 'docs: Schedules that scale to zero, a design doc',
    author: 'renata-v',
    lane: PullRequestLane.collaborators,
    move: 'Waiting on mira-k',
    lines: 225,
    files: 1,
    checks: 2,
    openedAt: daysAgo(7),
  );

  static final skipTokens = PullRequest(
    number: 6131,
    title: "fix: Skip tokens that aren't JWTs without a log entry",
    author: 'pallas-o',
    closes: [issues[6130]!],
    lane: PullRequestLane.collaborators,
    move: 'No reviewer',
    lines: 64,
    files: 3,
    checks: 480,
    openedAt: daysAgo(7),
  );

  /// Yours, waiting on your team.
  static final sqliteSettings = PullRequest(
    number: 6152,
    title: 'fix: Read the SQLite settings from environment variables',
    author: 'harbor-owner',
    byYou: true,
    lane: PullRequestLane.collaborators,
    move: 'Waiting on @core',
    lines: 167,
    files: 4,
    checks: 499,
    failedChecks: 3,
    failingCheck: 'Berth E2E tests',
    openedAt: daysAgo(2),
  );

  /// Collaborators' rows, in the page's order.
  static final collaborators = [
    berthFixtures,
    tideTables,
    dockId,
    qualifiedTables,
    bugReports,
    parsedRelations,
    reactiveSchedules,
    webDesign,
    flushFiles,
    upgradeOnWindows,
    bumpRouter,
    scaleToZero,
    skipTokens,
    sqliteSettings,
  ];

  /// dependabot's two upgrades, both failing CI.
  static final upgrades = [
    PullRequest(
      number: 6140,
      title: 'chore(deps): Bump the yaml parser from 3.1.2 to 3.1.3',
      author: 'dependabot',
      lane: PullRequestLane.collaborators,
      dependabot: true,
      move: 'No reviewer',
      lines: 2,
      files: 1,
      checks: 481,
      failedChecks: 2,
      failingCheck: 'Concurrent integration tests',
      openedAt: daysAgo(9),
    ),
    PullRequest(
      number: 6141,
      title: 'chore(deps): Bump the http client from 1.4.0 to 1.5.0',
      author: 'dependabot',
      lane: PullRequestLane.collaborators,
      dependabot: true,
      move: 'No reviewer',
      lines: 4,
      files: 1,
      checks: 485,
      failedChecks: 1,
      failingCheck: 'CLI e2e tests',
      openedAt: daysAgo(9),
    ),
  ];

  /// Collaborators' 11 drafts.
  static final drafts = [
    for (final (number, title, author, days) in const [
      (5120, 'feat: Share berths between harbors', 'tolsen', 180),
      (5333, 'wip: A second scheduler', 'jbollard', 150),
      (5470, 'feat: Permissions for each dock', 'mira-k', 120),
      (5555, 'refactor: Split the tide reader', 'renata-v', 101),
      (5701, 'feat: Manifests that work offline', 'pallas-o', 90),
      (5788, 'perf: Batch berth updates', 'tolsen', 70),
      (5840, 'feat: Crane telemetry', 'jbollard', 55),
      (5911, "docs: The scheduler's design", 'harbor-owner', 40),
      (5990, 'feat: Hand pilots over between shifts', 'mira-k', 30),
      (6050, 'chore: Try the new lint set', 'renata-v', 20),
      (6101, 'feat: Customs forms', 'pallas-o', 13),
    ])
      PullRequest(
        number: number,
        title: title,
        author: author,
        byYou: author == 'harbor-owner',
        lane: PullRequestLane.collaborators,
        draft: true,
        move: 'No reviewer',
        lines: 120,
        files: 4,
        checks: 12,
        openedAt: daysAgo(days),
      ),
  ];

  /// Community's 48: 44 rows, a few of them your move, and 4 drafts.
  static final community = [
    PullRequest(
      number: 5330,
      title: 'feat: Add an --org flag to harbor create',
      author: 'quillon',
      closes: [issues[2949]!],
      lane: PullRequestLane.community,
      move: 'Review requested again',
      onYou: true,
      requestedAgain: true,
      lines: 96,
      files: 6,
      generatedLines: 1,
      checks: 481,
      failedChecks: 21,
      failingCheck: 'Concurrent integration tests',
      openedAt: daysAgo(147),
    ),
    PullRequest(
      number: 4699,
      title: 'feat(auth): Add a passwordless sign-in',
      author: 'vesna-d',
      closes: [issues[2100]!],
      lane: PullRequestLane.community,
      move: 'Updated since your review',
      onYou: true,
      lines: 3644,
      files: 30,
      generatedLines: 13000,
      checks: 81,
      failedChecks: 1,
      failingCheck: 'harbor generate',
      openedAt: daysAgo(274),
    ),
    for (var i = 0; i < 42; i++)
      PullRequest(
        number: 4800 + i * 31,
        title: 'fix: Tidy the berth module, part ${i + 1}',
        author: 'contrib-${i % 7 + 1}',
        lane: PullRequestLane.community,
        move: 'No reviewer',
        lines: 40 + i * 13,
        files: 1 + i % 9,
        checks: 480,
        openedAt: daysAgo(300 - i * 7),
      ),
    for (var i = 0; i < 4; i++)
      PullRequest(
        number: 6200 + i,
        title: 'wip: An idea for the scheduler, ${i + 1}',
        author: 'contrib-${i + 1}',
        lane: PullRequestLane.community,
        draft: true,
        move: 'No reviewer',
        lines: 30,
        files: 2,
        openedAt: daysAgo(20 - i),
      ),
  ];

  /// Every one of harbor's open pull requests.
  static final all = [...collaborators, ...upgrades, ...drafts, ...community];

  /// harbor's Collaborators list as page 98's sheet draws it (A385), in
  /// made-up logins and in no order, as the server tells it: the authors
  /// of [collaborators] from GitHub, harbor-owner yours, and dependabot,
  /// which starts under Added by you.
  static const listed = [
    Collaborator(login: 'pallas-o', place: CollaboratorPlace.fromGitHub),
    Collaborator(
      login: 'harbor-owner',
      you: true,
      place: CollaboratorPlace.fromGitHub,
    ),
    Collaborator(
      login: 'tolsen',
      avatarUrl: 'https://avatars.example/u/tolsen',
      place: CollaboratorPlace.fromGitHub,
    ),
    Collaborator(login: 'renata-v', place: CollaboratorPlace.fromGitHub),
    Collaborator(login: 'mira-k', place: CollaboratorPlace.fromGitHub),
    Collaborator(login: 'jbollard', place: CollaboratorPlace.fromGitHub),
    Collaborator(login: 'dependabot', place: CollaboratorPlace.added),
  ];

  /// The made-up projects' chats at rest, harbor on GitHub, its open pull
  /// requests [rows], and its Collaborators list [collaborators].
  static FakeBackend backend(
    List<PullRequest> rows, {
    List<Collaborator> collaborators = const [],
    List<IssueGlance> issues = const [],
  }) => FakeBackend(
    chats: MadeUp.chats,
    projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
    pullRequests: {MadeUp.harbor.id: rows},
    collaborators: {MadeUp.harbor.id: collaborators},
    issues: {
      for (final issue in issues) (MadeUp.harbor.id, issue.number): issue,
    },
  );
}

/// A pull request in [lane] opened [days] days before page 98's evening,
/// numbered [number], by [author], closing [closes], whose tag reads
/// [move], none of it yours unless said, pinned at [pin] or [ignored] where
/// said, its [checks] done unless [runningChecks] still run, [failedChecks] of
/// them failed, the first [failingCheck], Unit tests unless named, and
/// [cancelledChecks] cancelled.
PullRequest pr(
  int number, {
  required int days,
  String author = 'tolsen',
  List<PullRequestIssue> closes = const [],
  PullRequestLane lane = PullRequestLane.collaborators,
  String move = 'No reviewer',
  bool onYou = false,
  bool requestedAgain = false,
  int? pin,
  bool? ignored,
  bool dependabot = false,
  bool draft = false,
  int checks = 20,
  int runningChecks = 0,
  int failedChecks = 0,
  int cancelledChecks = 0,
  String? failingCheck,
}) => PullRequest(
  number: number,
  title: 'Pull request $number',
  author: author,
  closes: closes,
  lane: lane,
  move: move,
  onYou: onYou,
  requestedAgain: requestedAgain,
  pin: pin,
  ignored: ignored,
  dependabot: dependabot,
  draft: draft,
  lines: 10,
  files: 1,
  checks: checks,
  runningChecks: runningChecks,
  failedChecks: failedChecks,
  cancelledChecks: cancelledChecks,
  failingCheck: failingCheck ?? (failedChecks > 0 ? 'Unit tests' : null),
  openedAt: HarborPulls.daysAgo(days),
);

/// PRs whose checks were cancelled (S897): #1's alone, #2's beside three that
/// failed, and #3's passed.
final cancelledPulls = [
  pr(1, days: 2, cancelledChecks: 2, failingCheck: 'Nightly'),
  pr(2, days: 3, failedChecks: 3, cancelledChecks: 2),
  pr(3, days: 4),
];

/// Your reply to #3410 as it waits for Post, by page 98's evening.
final yourReply = IssueReply(
  words: 'A first cut is in #5690: `default_schema` under `database`.',
  at: HarborPulls.daysAgo(1),
);

/// Docs pass's draft of your reply to #3410, as it waits for Post.
final docsPassDraft = IssueReply(
  words: 'Thanks for the push: the schema lands with #5690.',
  at: HarborPulls.daysAgo(1),
  byChat: MadeUp.docsPass.id,
);

/// harbor's Collaborators on the fake, #5690 closing #3410, with [issues]
/// as the server reads them.
FakeBackend backendWith(List<IssueGlance> issues) =>
    HarborPulls.backend(HarborPulls.collaborators, issues: issues);

/// A window as wide as page 98's, tall enough for #3410's glance to hold
/// its head, its post, its comments and your reply whole.
const tallWindow = Size(1280, 1600);

/// Starts the app on [backend] at the desktop drawing's size, or
/// [window] when given, and [HarborPulls.drawnAt], or [at] when given, in
/// Projects on harbor, showing its [page], with [overrides] over the
/// app's, its window [frame] when given.
Future<void> startOnHarbor(
  WidgetTester tester,
  FakeBackend backend, {
  ProjectPage page = ProjectPage.pullRequests,
  List<Override> overrides = const [],
  DateTime? at,
  Size? window,
  FakeFrame? frame,
}) async {
  switch (window) {
    case final window?:
      setWindowSize(tester, window);
    case null:
      setDesktopDrawingSize(tester);
  }
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    clock: drawingClock(at ?? HarborPulls.drawnAt),
    overrides: overrides,
  );
  await showProject(tester, MadeUp.harbor.id, page: page);
  await waitOutMotion(tester);
}

/// Starts the app on [backend] on the phone, its screen [size], at
/// [HarborPulls.drawnAt], in Projects on harbor, its [page]'s screen over
/// Home, none for null, with what [overrides] give, as links' stand-in; or,
/// with [onPhone] false, in a desktop's window of that size.
Future<void> startOnHarborPhone(
  WidgetTester tester,
  FakeBackend backend, {
  ProjectPage? page = ProjectPage.pullRequests,
  Size size = phoneDrawing,
  bool onPhone = true,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: onPhone,
    clock: drawingClock(HarborPulls.drawnAt),
    overrides: overrides,
  );
  await showProject(tester, MadeUp.harbor.id, page: page);
  await waitOutMotion(tester);
}

/// Presses PR [number]'s row on the phone until its menu's sheet stands.
Future<void> pressRowLong(WidgetTester tester, int number) async {
  await tester.longPress(prRow(number));
  await waitOutMotion(tester);
}

/// The row's menu in its sheet on the phone.
Finder get rowMenu => find.byType(MenuPanel);

/// Taps [words] in the row's menu, and lets it go and the sheet it opens,
/// as Ask an agent's, come in its place.
Future<void> tapInRowMenu(WidgetTester tester, String words) async {
  await tester.tap(find.descendant(of: rowMenu, matching: find.text(words)));
  await waitOutMotion(tester);
  await waitOutMotion(tester);
}

/// The PRs view's lane on show.
Finder get prsLane => find.byType(ProjectPullRequests);

/// The hairline under the lane's pinned rows (page 98's n11), as it's laid
/// out, its room above and below it and at its sides with it.
Finder get pinnedLine =>
    find.descendant(of: prsLane, matching: find.byType(PixelLine));

/// The line itself that [pinnedLine] draws, without its room.
Finder get pinnedLineDrawn => find
    .descendant(
      of: pinnedLine,
      matching: find.byWidgetPredicate(
        (widget) => widget is DecoratedBox || widget is ColoredBox,
      ),
    )
    .first;

/// The row of pull request [number].
Finder prRow(int number) => find.byWidgetPredicate(
  (widget) => widget is PullRequestTile && widget.row.number == number,
);

/// The first face [row] draws, its author's.
Finder faceIn(Finder row) =>
    find.descendant(of: row, matching: find.byType(GitHubFace)).first;

/// The lane's fold whose name reads [label], as "2 upgrades".
Finder prFold(String label) => find.byWidgetPredicate(
  (widget) => widget is GroupRow && widget.label == label,
);

/// What the lane says where it holds no pull request (A470).
Finder get noPrs =>
    find.descendant(of: prsLane, matching: find.text('No open PRs'));

/// Ruddr's face in the lane, while it waits, couldn't read or holds none.
Finder get prsFace => ruddrFaceIn(prsLane);

/// The lane's rows and folds, in their order: a row as its number, as
/// "#5007", a fold as its words, as "2 upgrades, by dependabot · both fail
/// CI".
List<String> laneRead(WidgetTester tester) => [
  for (final widget in tester.widgetList(
    find.descendant(
      of: prsLane,
      matching: find.byWidgetPredicate(
        (widget) => widget is PullRequestTile || widget is GroupRow,
      ),
    ),
  ))
    switch (widget) {
      PullRequestTile(:final row) => '#${row.number}',
      GroupRow(:final label, :final info) => '$label$info',
      _ => '',
    },
];

/// The words of pull request [number]'s row, each run of them, in reading
/// order: its title, its second line, its tag, its load's two lines, its
/// CI's two and its age, or, on the phone, its title, its second line, its
/// age, its checks, its tag, its load and your review, pending; its face's
/// initials left out, and a draft's mark after its title (pull-actions/p1 A).
/// In its second line, a badge reads as what names its issue in brackets, as
/// "[#3410]" or "[tide#7]", and a pinned row's pin as " [pin]".
List<String> rowRead(WidgetTester tester, int number) {
  final byline = find.descendant(
    of: prRow(number),
    matching: find.byType(PullRequestByline),
  );
  // The byline is read whole, its badges and pin among its words, a face draws
  // no words, and a draft's mark is read by itself.
  final apart = tester
      .widgetList<Text>(
        find.descendant(
          of: find.descendant(
            of: prRow(number),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is PullRequestByline ||
                  widget is GitHubFace ||
                  widget is PullStateMark,
            ),
          ),
          matching: find.byType(Text),
        ),
      )
      .toSet();
  final words = [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: prRow(number), matching: find.byType(Text)),
    ))
      if (!apart.contains(text)) _wordsOf(text),
  ];
  return [
    ...words.take(1),
    _bylineRead(byline.evaluate().single),
    ...words.skip(1),
  ];
}

/// What the byline [line] reads, in order: its words, a badge as what names its
/// issue in brackets, as "[#3410]" or "[tide#7]", and a pin as " [pin]".
String _bylineRead(Element line) {
  final words = StringBuffer();
  void read(Element element) {
    switch (element.widget) {
      case IssueBadge(:final issue):
        words.write('[${issue.named}]');
      case PinnedMark():
        words.write(' [pin]');
      case final Text text:
        words.write(_wordsOf(text));
      default:
        element.visitChildren(read);
    }
  }

  line.visitChildren(read);
  return words.toString();
}

/// [text]'s words, a mark among them, as a glyph, read as nothing.
String _wordsOf(Text text) {
  if (text.data case final data?) return data;
  final words = StringBuffer();
  text.textSpan!.visitChildren((each) {
    if (each is TextSpan) words.write(each.text ?? '');
    return true;
  });
  return words.toString();
}

/// The face that opens pull request [number]'s row: whose login it's
/// for, the address of the avatar it draws, none for none, and whether it
/// stands left of the row's title.
({String login, String? avatar, bool first}) faceRead(
  WidgetTester tester,
  int number,
) {
  final face = find.descendant(
    of: prRow(number),
    matching: find.byType(GitHubFace),
  );
  final avatar = tester
      .widgetList<Image>(
        find.descendant(of: face, matching: find.byType(Image)),
      )
      .map((image) => image.image)
      .whereType<NetworkImage>()
      .singleOrNull;
  final title = find.descendant(
    of: prRow(number),
    matching: find.text(
      tester.widget<PullRequestTile>(prRow(number)).row.title,
    ),
  );
  return (
    login: tester.widget<GitHubFace>(face).login,
    avatar: avatar?.url,
    first: tester.getRect(face).right < tester.getRect(title).left,
  );
}

/// What the lane reads outside its rows and folds, and outside the switch
/// over it on the phone: the names of its columns over them, in their
/// order, as "Pull request", or what its face says while it has none.
List<String> columnsRead(WidgetTester tester) {
  final notColumns = tester
      .widgetList<Text>(
        find.descendant(
          of: find.descendant(
            of: prsLane,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is PullRequestTile ||
                  widget is GroupRow ||
                  widget is PullRequestLaneSwitch,
            ),
          ),
          matching: find.byType(Text),
        ),
      )
      .toSet();
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: prsLane, matching: find.byType(Text)),
    ))
      if (!notColumns.contains(text)) text.data ?? '',
  ];
}

/// Whether the words [words] end in … short of their room.
bool cutShort(WidgetTester tester, String words) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: find.text(words), matching: find.byType(RichText)),
    )
    .didExceedMaxLines;

/// Issue [number]'s badge, in its pull request's row.
Finder issueBadge(int number) => find.byWidgetPredicate(
  (widget) => widget is IssueBadge && widget.issue.number == number,
);

/// Rests a mouse on issue [number]'s badge until its card shows, whole.
Future<void> restOnBadge(WidgetTester tester, int number) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(issueBadge(number)));
  await tester.pump(Motion.hoverDelay);
  await tester.pump(motionLimit);
}

/// The issue's card that resting on its badge shows.
Finder get issueCard => find.byType(IssueCard);

/// Clicks issue [number]'s badge, and lets its glance grow in whole.
Future<void> clickBadge(WidgetTester tester, int number) async {
  await tester.tap(issueBadge(number));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Scrolls the issue's glance to the foot of its thread, where your reply
/// waits.
Future<void> scrollGlanceToFoot(WidgetTester tester) async {
  final thread = tester
      .state<ScrollableState>(inGlance(find.byType(Scrollable)).first)
      .position;
  thread.jumpTo(thread.maxScrollExtent);
  await waitOutMotion(tester);
}

/// The issue's glance over the lane, its box and its side, while it shows.
Finder get issueGlance => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics && widget.properties.label == IssueGlanceOver.label,
);

/// What [finder] finds in the issue's glance.
Finder inGlance(Finder finder) =>
    find.descendant(of: issueGlance, matching: finder);

/// What [within] reads of an issue's Conversation, in order: each card of
/// its post and its comments, who wrote it, and the tag after them, their
/// standing in the repository, none for none; then your reply waiting for
/// Post, as its card's title, and Draft.
List<(String?, String?)> talkRead(WidgetTester tester, Finder within) => [
  for (final card in tester.widgetList(
    find.descendant(
      of: within,
      matching: find.byWidgetPredicate(
        (widget) => widget is TalkCard || widget is IssueReplyCard,
      ),
    ),
  ))
    switch (card) {
      TalkCard(:final who, :final yours, :final tag) => (
        commentWho(who, yours: yours),
        tag,
      ),
      _ => (IssueReplyCard.title, 'Draft'),
    },
];

/// What the glance reads of the issue's Conversation ([talkRead]).
List<(String?, String?)> glanceThreadRead(WidgetTester tester) =>
    talkRead(tester, issueGlance);

/// The issue opened in the PRs' place, while it shows.
Finder get issueView => find.byType(IssueView);

/// What [finder] finds in the issue opened.
Finder inIssue(Finder finder) =>
    find.descendant(of: issueView, matching: finder);

/// The button in [within] that says [label].
Finder buttonIn(Finder within, String label) => find.descendant(
  of: within,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// Clicks ⤢ on the glance, and waits out what it moves.
Future<void> clickInPlace(WidgetTester tester) async {
  await tester.tap(buttonIn(issueGlance, IssueGlanceOver.placeLabel));
  await waitOutMotion(tester);
}

/// What the issue's card reads, each run of its words in reading order.
List<String> issueCardRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: issueCard, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Whether pull request [number]'s tag is drawn amber, as your move: on
/// the theme's soft accent, its dot in the accent.
bool tagIsAmber(WidgetTester tester, int number) {
  final tag = find.descendant(
    of: prRow(number),
    matching: find.byType(MoveTag),
  );
  final palette = Palette.of(tester.element(tag));
  final grounds = [
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(of: tag, matching: find.byType(DecoratedBox)),
    ))
      if (box.decoration case BoxDecoration(:final color?)) color,
  ];
  return grounds.contains(palette.accentSoft) &&
      grounds.contains(palette.accent);
}

/// The lanes' tabs in the PRs view's head, or [within] what's given, as over
/// the phone's lane, as they read: "Collaborators 27". Each tab holds its
/// words in both its inks, read once.
List<String> lanesRead(WidgetTester tester, {Finder? within}) {
  final read = <String>[];
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(
        of: within ?? find.byType(ProjectPageView),
        matching: find.byType(PullRequestLaneSwitch),
      ),
      matching: find.byType(Text),
    ),
  )) {
    final words = text.textSpan?.toPlainText() ?? text.data ?? '';
    if (read.isEmpty || read.last != words) read.add(words);
  }
  return read;
}

/// Clicks the lane [lane]'s tab.
Future<void> showLane(WidgetTester tester, PullRequestLane lane) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(PullRequestLaneSwitch),
          matching: find.textContaining(lane.label),
        )
        .first,
  );
}

/// The action [label] in pull request [number]'s row's hover, as Pin.
Finder prAct(int number, String label) => find.descendant(
  of: prRow(number),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// The Pin, or Unpin, in pull request [number]'s row's hover.
Finder pinOf(int number) => find.descendant(
  of: prRow(number),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost &&
        (widget.label == 'Pin' || widget.label == 'Unpin'),
  ),
);

/// What pull request [number]'s row's hover holds, by their names, in their
/// order, Ask an agent by its words or its icon; none while it's hidden.
List<String> prActsRead(WidgetTester tester, int number) => [
  for (final widget in tester.widgetList(
    find.descendant(
      of: prRow(number),
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost || widget is Button,
      ),
    ),
  ))
    switch (widget) {
      IconButtonGhost(:final label) || Button(:final label) => label,
      _ => '',
    },
];

/// Rests a mouse on pull request [number]'s row, which shows its hover's
/// Pin, and leaves it there; the mouse.
Future<TestGesture> restOnPr(WidgetTester tester, int number) async {
  final mouse = await mouseIn(tester);
  final row = tester.getRect(prRow(number));
  await mouse.moveTo(row.center);
  await mouse.moveTo(row.center + const Offset(1, 0));
  return mouse;
}

/// Rests a mouse on pull request [number]'s row, which shows its hover's
/// Pin, or Unpin, and clicks it.
Future<void> clickPin(WidgetTester tester, int number) async {
  final mouse = await restOnPr(tester, number);
  await tester.pump(motionLimit);
  final pin = tester.getCenter(pinOf(number));
  await mouse.moveTo(pin);
  await mouse.down(pin);
  await mouse.up();
}

/// Rests a mouse on pull request [number]'s row, clicks its hover's [label],
/// as Ignore or Bring back, and takes the mouse away.
Future<void> clickPrAct(WidgetTester tester, int number, String label) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(prRow(number)));
  await tester.pump();
  await tester.pump(motionLimit);
  final act = tester.getCenter(prAct(number, label));
  await mouse.moveTo(act);
  await mouse.down(act);
  await mouse.up();
  await mouse.removePointer();
}

/// The Collaborators list's sheet on show (A385).
Finder get collaboratorsSheet => find.byType(CollaboratorsSheet);

/// [login]'s row in the Collaborators list's sheet.
Finder collaboratorRow(String login) => find.byWidgetPredicate(
  (widget) => widget is CollaboratorRow && widget.login.login == login,
);

/// Clicks the PRs view's Collaborators list, or taps its glyph in the
/// phone's app bar, and lets its sheet come.
Future<void> openCollaborators(WidgetTester tester) async {
  await tester.tap(find.byType(CollaboratorsButton));
  await waitOutMotion(tester);
}

/// The ✕ of [login]'s row in the sheet, shown or not.
Finder removeOf(String login) => find.descendant(
  of: collaboratorRow(login),
  matching: find.byType(IconButtonGhost),
);

/// How far the ✕ of [login]'s row in the sheet has faded in, from 0,
/// hidden, to 1: its glyph's fades, its own as it shows and hides among
/// them.
double removeShownOf(WidgetTester tester, String login) => opacityOf(
  tester,
  find.descendant(of: removeOf(login), matching: find.byType(Glyph)).first,
);

/// Rests a mouse on [login]'s row in the sheet, which shows its ✕, and
/// leaves it there; the mouse.
Future<TestGesture> restOnCollaborator(
  WidgetTester tester,
  String login,
) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(collaboratorRow(login)));
  return mouse;
}

/// Rests a mouse on [login]'s row in the sheet until its ✕ has faded in,
/// and clicks the ✕; the mouse, which stays there.
Future<TestGesture> clickRemove(WidgetTester tester, String login) async {
  final mouse = await restOnCollaborator(tester, login);
  await tester.pump();
  await tester.pump(motionLimit);
  final remove = tester.getCenter(removeOf(login));
  await mouse.moveTo(remove);
  await mouse.down(remove);
  await mouse.up();
  return mouse;
}

/// Clicks the ✕ of [login]'s row in the sheet, which takes it off the
/// list, and lets the lanes take its pull requests to Community.
Future<void> takeOff(WidgetTester tester, String login) async {
  await clickRemove(tester, login);
  await waitOutMotion(tester);
}

/// Types [login] in the sheet's Add a login…, presses Enter, and lets the
/// lanes take it.
Future<void> addLogin(WidgetTester tester, String login) async {
  await tester.tap(
    find.descendant(of: collaboratorsSheet, matching: find.byType(TextField)),
  );
  await tester.enterText(
    find.descendant(of: collaboratorsSheet, matching: find.byType(TextField)),
    login,
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await waitOutMotion(tester);
}

/// The Collaborators list's sheet as it reads from its top: each group's
/// name, then each of its rows as its login, "you" after yours, and its
/// count, as "harbor-owner you · 3 open", its face's initials left out.
List<String> collaboratorsRead(WidgetTester tester) {
  final read = <(double, String)>[
    for (final group in ['From GitHub', 'Added by you'])
      (
        tester
            .getTopLeft(
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text(group),
              ),
            )
            .dy,
        group,
      ),
    for (final row in tester.widgetList<CollaboratorRow>(
      find.descendant(
        of: collaboratorsSheet,
        matching: find.byType(CollaboratorRow),
      ),
    ))
      (
        tester.getTopLeft(collaboratorRow(row.login.login)).dy,
        [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: collaboratorRow(row.login.login),
              matching: find.byType(Text),
            ),
          ))
            if (!find
                .ancestor(
                  of: find.byWidget(text),
                  matching: find.byType(GitHubFace),
                )
                .evaluate()
                .isNotEmpty)
              _wordsOf(text),
        ].join(' · '),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, words) in read) words];
}
