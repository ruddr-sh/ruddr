import 'dart:convert';
import 'dart:typed_data';

import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/review.dart';
import '../model/shortcuts.dart';
import '../model/state.dart';
import '../model/thread.dart';

/// The world a demo opens on (phone.md, *A demo*; design page 100, *The
/// demo*): three made-up projects, atlas, harbor and tide, and six chats on
/// them, one asking Allow?, one at work, one with a decision waiting on
/// you and one with a page, each with a few turns; the page, Onboarding's,
/// with its HTML and a note's thread; Onboarding's team, an implementer and
/// a reviewer at work on its units, with its state; Search's review, its
/// change in three files with a note of yours and its agent's answer; and
/// two decisions, Release notes' waiting, a capture of each option's layout
/// on its pages, and Search's settled (L499). Every time in it is made
/// from [now], the clock as the demo opens. It names no address outside
/// the phone: no link, no live page and no remote image, and its page's
/// resources are its own. Claude's chats and Codex's write their threads
/// as each agent's transcript gives them (SPEC §9.7): Claude's thinking in
/// words and its calls by what they do, Codex's progress notes between its
/// commands, its thinking kept to itself.
final class DemoWorld {
  DemoWorld.at(this.now);

  /// The clock as the demo opened.
  final DateTime now;

  /// [minutes] before [now].
  DateTime _ago(int minutes) => now.subtract(Duration(minutes: minutes));

  /// [minutes] before this time of day, the day before [now]'s.
  DateTime _yesterday(int minutes) => DateTime(
    now.year,
    now.month,
    now.day - 1,
    now.hour,
    now.minute,
  ).subtract(Duration(minutes: minutes));

  // The projects, made up for the open paths (AGENTS.md, *Sensitive
  // content*), in page 100's colours.

  static const atlas = Project(
    id: ProjectId(11),
    name: 'atlas',
    folder: '/work/atlas',
    palette: ProjectPalette.purple,
  );

  static const harbor = Project(
    id: ProjectId(12),
    name: 'harbor',
    folder: '/work/harbor',
    palette: ProjectPalette.blue,
  );

  static const tide = Project(
    id: ProjectId(13),
    name: 'tide',
    folder: '/work/tide',
    palette: ProjectPalette.green,
  );

  /// Every project, as the Projects view lists them.
  static const projects = [atlas, harbor, tide];

  // The chats, by their ids.

  static const mapTilesId = ChatId(1);
  static const docsPassId = ChatId(2);
  static const releaseNotesId = ChatId(3);
  static const onboardingId = ChatId(4);
  static const searchId = ChatId(5);
  static const pricingTableId = ChatId(6);
  static const implementerId = ChatId(7);
  static const reviewerId = ChatId(8);
  static const currencySignsId = ChatId(9);

  /// atlas's Map tiles, Claude's, its agent asking you now to allow the
  /// tile tests.
  late final mapTiles = Chat(
    id: mapTilesId,
    name: 'Map tiles',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    approvals: [
      Approval(
        id: 'tile-tests',
        summary: 'npm test -- tiles',
        requestedAt: now,
        tool: 'Bash',
      ),
    ],
    latest: _mapTilesFound,
    latestAt: now,
    seed: 'd1m4',
    createdAt: _ago(48),
  );

  static const _mapTilesFound =
      'Found it: the cache key rounds the zoom before it adds it, so 14 and '
      '14.5 share one key. The rounding is fixed; the tile tests will tell.';

  /// harbor's Docs pass, Codex's, at work on the setup guide.
  late final docsPass = Chat(
    id: docsPassId,
    name: 'Docs pass',
    project: harbor.name,
    projectId: harbor.id,
    palette: harbor.palette,
    folder: harbor.folder,
    kind: AgentKind.codex,
    state: AgentState.working,
    running: true,
    turnSince: _ago(4),
    latest: 'Reading docs/setup.md',
    latestAt: _ago(2),
    seed: 'd2d7',
    createdAt: _ago(31),
    seenAt: _ago(3),
  );

  /// tide's Release notes, Claude's, its decision waiting on you, seen
  /// since it came.
  late final releaseNotes = Chat(
    id: releaseNotesId,
    name: 'Release notes',
    project: tide.name,
    projectId: tide.id,
    palette: tide.palette,
    folder: tide.folder,
    latest: 'Waiting for your answer.',
    latestAt: _ago(10),
    turnOverAt: _ago(10),
    seed: 'd3r2',
    createdAt: _ago(44),
    seenAt: _ago(9),
  );

  /// atlas's Onboarding, Claude's, its welcome page ready, coordinating
  /// its team: an implementer and a reviewer, the shipped roles.
  late final onboarding = Chat(
    id: onboardingId,
    name: 'Onboarding',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    latest: 'The welcome page is ready for you to look at.',
    latestAt: _ago(25),
    turnOverAt: _ago(25),
    seed: 'd4o9',
    createdAt: _ago(150),
    seenAt: _ago(24),
    role: 'coordinator',
    members: const [
      Member(chat: implementerId, name: 'implementer'),
      Member(chat: reviewerId, name: 'reviewer'),
    ],
  );

  /// Onboarding's implementer, Claude's, at work on the sign-up hint.
  late final implementer = Chat(
    id: implementerId,
    name: 'implementer',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    state: AgentState.working,
    running: true,
    turnSince: _ago(38),
    latest: "Running the sign-up hint's tests",
    latestAt: _ago(1),
    seed: 'd7i4',
    createdAt: _ago(145),
    seenAt: _ago(1),
    coordinator: onboardingId,
    memberName: 'implementer',
    role: 'implementer',
  );

  /// Onboarding's reviewer, Codex's, reviewing the sample layers.
  late final reviewer = Chat(
    id: reviewerId,
    name: 'reviewer',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    kind: AgentKind.codex,
    state: AgentState.working,
    running: true,
    turnSince: _ago(40),
    latest: "Reading the sample layers' loader",
    latestAt: _ago(2),
    seed: 'd8r6',
    createdAt: _ago(145),
    seenAt: _ago(2),
    coordinator: onboardingId,
    memberName: 'reviewer',
    role: 'reviewer',
  );

  /// harbor's Search, Codex's, its change in once its decision settled.
  late final search = Chat(
    id: searchId,
    name: 'Search',
    project: harbor.name,
    projectId: harbor.id,
    palette: harbor.palette,
    folder: harbor.folder,
    kind: AgentKind.codex,
    latest: 'Its change is in.',
    latestAt: _ago(38),
    turnOverAt: _ago(38),
    // Its agent's answer to your note on its review, news to you.
    newsAt: _ago(32),
    seed: 'd5s3',
    createdAt: _ago(96),
    seenAt: _ago(37),
  );

  /// tide's Pricing table, Codex's, its two layouts ready since yesterday.
  late final pricingTable = Chat(
    id: pricingTableId,
    name: 'Pricing table',
    project: tide.name,
    projectId: tide.id,
    palette: tide.palette,
    folder: tide.folder,
    kind: AgentKind.codex,
    latest: 'Two layouts are ready, in light and dark.',
    latestAt: _yesterday(0),
    turnOverAt: _yesterday(0),
    seed: 'd6p8',
    createdAt: _yesterday(55),
    seenAt: _yesterday(-5),
  );

  /// tide's Currency signs, Claude's, archived since yesterday: tide's
  /// Archived holds it, so that its Reopen and its Delete are there to try.
  late final currencySigns = Chat(
    id: currencySignsId,
    name: 'Currency signs',
    project: tide.name,
    projectId: tide.id,
    palette: tide.palette,
    folder: tide.folder,
    latest: _currencySignsDone,
    latestAt: _yesterday(118),
    turnOverAt: _yesterday(118),
    seed: 'd9c2',
    createdAt: _yesterday(140),
    seenAt: _yesterday(110),
    pausedAt: _yesterday(110),
    archivedAt: _yesterday(110),
  );

  static const _currencySignsDone =
      'Each price has its own sign now, before the number or after it as the '
      'currency writes it.';

  /// Every chat, as page 100's Home lists them, then the archived one.
  late final chats = [
    mapTiles,
    docsPass,
    releaseNotes,
    onboarding,
    search,
    pricingTable,
    implementer,
    reviewer,
    currencySigns,
  ];

  // Their threads.

  /// Each chat's thread, by its chat.
  late final threads = <ChatId, List<ThreadItem>>{
    mapTilesId: [
      YourMessage(
        id: 'tiles-0a',
        at: _ago(48),
        text: 'Where does the map keep the tiles it has already drawn?',
      ),
      claudeCall('tiles-0b', _ago(47), 'Grep', ToolKind.search, 'tileCache'),
      AgentMessage(
        id: 'tiles-0c',
        at: _ago(46),
        text:
            'In src/tiles/cache.ts: a store keyed by zoom, row and column, '
            'kept for a day.',
      ),
      YourMessage(
        id: 'tiles-1',
        at: _ago(9),
        text:
            'Tiles at zoom 14 miss the cache every time. Can you find out '
            'why and fix it?',
      ),
      Thinking(
        id: 'tiles-2',
        at: _ago(8),
        text:
            'A miss on every load means the key differs between the write '
            'and the read. The zoom is the likeliest part of it.',
      ),
      claudeCall(
        'tiles-3',
        _ago(8),
        'Read',
        ToolKind.read,
        '/work/atlas/src/tiles/cache.ts',
        file: true,
      ),
      claudeCall('tiles-4', _ago(7), 'Grep', ToolKind.search, 'cacheKey'),
      claudeCall(
        'tiles-5',
        _ago(5),
        'Edit',
        ToolKind.edit,
        '/work/atlas/src/tiles/cache.ts',
        file: true,
      ),
      AgentMessage(id: 'tiles-6', at: now, text: _mapTilesFound),
    ],
    docsPassId: [
      YourMessage(
        id: 'docs-0a',
        at: _ago(31),
        text: 'Which docs do we ship with the release?',
      ),
      Thinking(id: 'docs-0b', at: _ago(30)),
      codexCommand('docs-0c', _ago(30), 'ls docs'),
      AgentMessage(
        id: 'docs-0d',
        at: _ago(29),
        text:
            'Four: setup.md, usage.md, faq.md and changes.md. Setup is the '
            'oldest of them.',
      ),
      YourMessage(
        id: 'docs-1',
        at: _ago(5),
        text:
            'Read through the docs and fix whatever no longer matches the '
            'code, before the release.',
      ),
      Thinking(id: 'docs-2', at: _ago(4)),
      AgentMessage(
        id: 'docs-3',
        at: _ago(4),
        progress: true,
        text:
            "I'll list the docs first, then check each page against the "
            'code it describes, the setup guide first.',
      ),
      codexCommand('docs-4', _ago(3), 'ls docs'),
      AgentMessage(
        id: 'docs-5',
        at: _ago(2),
        progress: true,
        text: 'Reading docs/setup.md',
      ),
      codexCommand(
        'docs-6',
        _ago(2),
        "sed -n '1,160p' docs/setup.md",
        running: true,
      ),
    ],
    releaseNotesId: [
      YourMessage(id: 'notes-0a', at: _ago(44), text: 'Is 2.4 ready to tag?'),
      claudeCall(
        'notes-0b',
        _ago(43),
        'Bash',
        ToolKind.run,
        'Run the tests before the tag',
      ),
      AgentMessage(
        id: 'notes-0c',
        at: _ago(40),
        text: 'Its tests pass. It only waits for its notes.',
      ),
      YourMessage(
        id: 'notes-1',
        at: _ago(16),
        text: 'Draft the release notes for 2.4.',
      ),
      Thinking(
        id: 'notes-2',
        at: _ago(15),
        text:
            'Twelve changes since 2.3, most of them small. How they read '
            'depends on how they are grouped.',
      ),
      claudeCall(
        'notes-3',
        _ago(14),
        'Bash',
        ToolKind.run,
        'List the changes since 2.3',
      ),
      AgentMessage(
        id: 'notes-4',
        at: _ago(11),
        text:
            'Two ways to lay them out: one list, newest first, or grouped '
            "by area. I've opened a decision for you to pick.",
      ),
      DecisionCard(
        id: 'decision:${releaseNotesLayoutId.value}',
        at: _ago(10),
        decision: releaseNotesLayoutId,
      ),
      AgentMessage(
        id: 'notes-5',
        at: _ago(10),
        text: 'Waiting for your answer.',
      ),
    ],
    onboardingId: [
      YourMessage(
        id: 'welcome-0a',
        at: _ago(150),
        text: 'What does someone new to atlas see first?',
      ),
      claudeCall(
        'welcome-0b',
        _ago(149),
        'Read',
        ToolKind.read,
        '/work/atlas/src/app/start.tsx',
        file: true,
      ),
      TeamCall(
        id: 'welcome-0c',
        at: _ago(146),
        kind: TeamCallKind.started,
        text: _implementerTask,
        toName: 'implementer',
        toChat: implementerId,
      ),
      TeamCall(
        id: 'welcome-0d',
        at: _ago(146),
        kind: TeamCallKind.started,
        text: _reviewerTask,
        toName: 'reviewer',
        toChat: reviewerId,
      ),
      AgentMessage(
        id: 'welcome-0e',
        at: _ago(145),
        text:
            'An empty map with a search field: nothing says what to do '
            'next. The team is on its first three units, starting with a '
            'hint on the empty map.',
      ),
      FromAgent(
        id: 'welcome-0f',
        at: _ago(130),
        text:
            'Empty map hint passed: its tests pass, and it reads well on a '
            'narrow window.',
        terminal: 't8',
        name: 'reviewer',
        chat: reviewerId,
      ),
      YourMessage(
        id: 'welcome-1',
        at: _ago(34),
        text:
            'Draft a welcome page for people new to atlas, with their '
            'first three steps.',
      ),
      Thinking(
        id: 'welcome-2',
        at: _ago(33),
        text:
            'Three steps: make a map, bring in a layer, share it. Each '
            'needs a line on what it gives them.',
      ),
      claudeCall(
        'welcome-3',
        _ago(31),
        'Write',
        ToolKind.edit,
        '/work/atlas/$onboardingPageFile',
        file: true,
      ),
      claudeCall(
        'welcome-4',
        _ago(26),
        'Bash',
        ToolKind.run,
        'Open the welcome page for review',
      ),
      PageCard(
        id: 'page-card:${welcomePageId.value}',
        at: _ago(25),
        page: welcomePageId,
      ),
      AgentMessage(
        id: 'welcome-5',
        at: _ago(25),
        text: 'The welcome page is ready for you to look at.',
      ),
    ],
    searchId: [
      YourMessage(
        id: 'search-0a',
        at: _ago(96),
        text: 'How long does a search take on the full harbor index?',
      ),
      Thinking(id: 'search-0b', at: _ago(95)),
      codexCommand('search-0c', _ago(95), 'npm run bench -- search'),
      AgentMessage(
        id: 'search-0d',
        at: _ago(93),
        text: 'About 40 ms for three words, most of it in the matcher.',
      ),
      YourMessage(
        id: 'search-1',
        at: _ago(70),
        text: 'Search finds nothing unless the words come in order.',
      ),
      Thinking(id: 'search-2', at: _ago(69)),
      AgentMessage(
        id: 'search-3',
        at: _ago(68),
        progress: true,
        text:
            'The matcher compares the whole phrase. Matching each word '
            'apart is a choice of behaviour, so I opened a decision.',
      ),
      DecisionCard(
        id: 'decision:${searchMatchId.value}',
        at: _ago(66),
        decision: searchMatchId,
      ),
      AgentMessage(
        id: 'search-4',
        at: _ago(50),
        progress: true,
        text: 'Settled on every word, in any order. Changing the matcher.',
      ),
      codexEdit('search-5', _ago(46), '/work/harbor/src/search/match.ts'),
      codexCommand('search-6', _ago(42), 'npm test -- search'),
      AgentMessage(
        id: 'search-7',
        at: _ago(39),
        text:
            'Search now matches every word you type, in any order, and its '
            'tests pass.',
      ),
      PageCard(
        id: 'page-card:${searchReviewId.value}',
        at: _ago(38),
        page: searchReviewId,
      ),
      AgentMessage(id: 'search-8', at: _ago(38), text: 'Its change is in.'),
    ],
    implementerId: [
      FromAgent(
        id: 'impl-0',
        at: _ago(146),
        text: _implementerTask,
        terminal: 't4',
        name: 'coordinator',
        chat: onboardingId,
      ),
      claudeCall(
        'impl-1',
        _ago(143),
        'Edit',
        ToolKind.edit,
        '/work/atlas/src/app/empty-map-hint.tsx',
        file: true,
      ),
      AgentMessage(
        id: 'impl-2',
        at: _ago(136),
        text:
            'The empty map hint is done: it shows once, and goes as the '
            'first layer comes in.',
      ),
      claudeCall(
        'impl-3',
        _ago(133),
        'Write',
        ToolKind.edit,
        '/work/atlas/src/layers/samples.ts',
        file: true,
      ),
      AgentMessage(
        id: 'impl-4',
        at: _ago(40),
        text:
            'Sample layers is done: three small layers, offered on the '
            'empty map.',
      ),
      claudeCall(
        'impl-5',
        _ago(30),
        'Edit',
        ToolKind.edit,
        '/work/atlas/src/app/sign-up-hint.tsx',
        file: true,
      ),
      claudeCall(
        'impl-6',
        _ago(1),
        'Bash',
        ToolKind.run,
        "Run the sign-up hint's tests",
        running: true,
      ),
    ],
    reviewerId: [
      FromAgent(
        id: 'rev-0',
        at: _ago(146),
        text: _reviewerTask,
        terminal: 't4',
        name: 'coordinator',
        chat: onboardingId,
      ),
      Thinking(id: 'rev-1', at: _ago(134)),
      codexCommand('rev-2', _ago(133), 'npm test -- empty-map'),
      AgentMessage(
        id: 'rev-3',
        at: _ago(130),
        text:
            'Empty map hint passes: its tests pass, and it reads well on '
            'a narrow window.',
      ),
      Thinking(id: 'rev-4', at: _ago(39)),
      AgentMessage(
        id: 'rev-5',
        at: _ago(38),
        progress: true,
        text: 'Reviewing sample layers: the loader first, then its tests.',
      ),
      codexCommand('rev-6', _ago(12), 'git diff main -- src/layers'),
      AgentMessage(
        id: 'rev-7',
        at: _ago(2),
        progress: true,
        text: "Reading the sample layers' loader",
      ),
      codexCommand(
        'rev-8',
        _ago(2),
        "sed -n '1,120p' src/layers/samples.ts",
        running: true,
      ),
    ],
    pricingTableId: [
      YourMessage(
        id: 'pricing-0a',
        at: _yesterday(55),
        text: 'How many plans does the pricing table show today?',
      ),
      Thinking(id: 'pricing-0b', at: _yesterday(54)),
      codexCommand(
        'pricing-0c',
        _yesterday(54),
        'grep -c "plan:" src/pricing/plans.ts',
      ),
      AgentMessage(
        id: 'pricing-0d',
        at: _yesterday(53),
        text: 'Three: Free, Team and Studio.',
      ),
      YourMessage(
        id: 'pricing-1',
        at: _yesterday(26),
        text:
            'The pricing table needs a layout that reads on a phone. Try '
            'two.',
      ),
      Thinking(id: 'pricing-2', at: _yesterday(25)),
      AgentMessage(
        id: 'pricing-3',
        at: _yesterday(24),
        progress: true,
        text:
            'One layout as cards stacked by plan, one as a table that '
            'scrolls sideways. Capturing both themes.',
      ),
      codexEdit(
        'pricing-4',
        _yesterday(18),
        '/work/tide/src/pricing/cards.tsx',
      ),
      codexEdit(
        'pricing-5',
        _yesterday(12),
        '/work/tide/src/pricing/table.tsx',
      ),
      codexCommand('pricing-6', _yesterday(6), 'npm run captures -- pricing'),
      AgentMessage(
        id: 'pricing-7',
        at: _yesterday(0),
        text: 'Two layouts are ready, in light and dark.',
      ),
    ],
    currencySignsId: [
      YourMessage(
        id: 'signs-0a',
        at: _yesterday(140),
        text: 'Which currencies do we show prices in?',
      ),
      claudeCall(
        'signs-0b',
        _yesterday(139),
        'Grep',
        ToolKind.search,
        'currency',
      ),
      AgentMessage(
        id: 'signs-0c',
        at: _yesterday(138),
        text: 'Three: dollars, euros and reais, all with a dollar sign.',
      ),
      YourMessage(
        id: 'signs-1',
        at: _yesterday(131),
        text: 'Show each price with the sign of its own currency.',
      ),
      claudeCall(
        'signs-2',
        _yesterday(128),
        'Grep',
        ToolKind.search,
        'formatPrice',
      ),
      claudeCall(
        'signs-3',
        _yesterday(123),
        'Bash',
        ToolKind.run,
        'Run the pricing tests',
      ),
      AgentMessage(
        id: 'signs-4',
        at: _yesterday(118),
        text: _currencySignsDone,
      ),
    ],
  };

  /// The task Onboarding started its implementer with.
  static const _implementerTask =
      'Build the welcome flow, one unit at a time: the empty map hint, the '
      'sample layers, then the sign-up hint.';

  /// The task Onboarding started its reviewer with.
  static const _reviewerTask =
      "Review each of the welcome flow's units as its implementer hands it "
      'in.';

  // Onboarding's team's state (state.md, *A chat with a team*): its
  // headline, the welcome flow in Today with its three units, one landed,
  // one in review and one under way, and Invites as Next.

  /// A step of a unit of Onboarding's team, [minutes] before [now].
  UnitStep _step(UnitStepKind kind, int minutes, String by) =>
      UnitStep(at: _ago(minutes), kind: kind, by: by);

  /// A unit of Onboarding's team, built by its implementer and reviewed by
  /// its reviewer.
  StateUnit _unit(
    String name,
    String title, {
    required UnitStatus status,
    required int place,
    required String item,
    required List<UnitStep> steps,
  }) => StateUnit(
    name: name,
    title: title,
    kind: StateKind.feature,
    member: 'implementer',
    reviewer: 'reviewer',
    status: status,
    place: place,
    item: item,
    steps: steps,
  );

  /// Onboarding's state, as its team stands.
  late final onboardingState = StateView(
    blocks: [
      StateBlock(
        id: StateBlock.now,
        lines: [
          StateLine(
            version: 3,
            text: 'Sample layers is in review',
            at: _ago(38),
          ),
        ],
        changedAt: _ago(38),
        version: 3,
      ),
      StateBlock(
        id: 'welcome',
        title: 'Welcome flow',
        kind: StateKind.feature,
        members: const [
          Member(chat: implementerId, name: 'implementer'),
          Member(chat: reviewerId, name: 'reviewer'),
        ],
        lines: [
          StateLine(
            version: 3,
            text: 'Sample layers is in review',
            at: _ago(40),
            unit: 'A2',
          ),
          StateLine(
            version: 2,
            text: 'Empty map hint has landed',
            at: _ago(128),
            unit: 'A1',
          ),
          StateLine(
            version: 1,
            text:
                'Three units: the empty map hint, sample layers and a '
                'sign-up hint',
            at: _ago(146),
          ),
        ],
        changedAt: _ago(40),
        version: 3,
      ),
      StateBlock(
        id: 'invites',
        title: 'Invites',
        kind: StateKind.feature,
        upNext: true,
        lines: [
          StateLine(
            version: 1,
            text: 'Next: invite someone to a map by a link',
            at: _ago(146),
          ),
        ],
        changedAt: _ago(146),
        version: 1,
      ),
    ],
    units: [
      _unit(
        'A1',
        'Empty map hint',
        status: UnitStatus.landed,
        place: 1,
        item: 'welcome',
        steps: [
          _step(UnitStepKind.added, 146, 'coordinator'),
          _step(UnitStepKind.started, 143, 'implementer'),
          _step(UnitStepKind.done, 136, 'implementer'),
          _step(UnitStepKind.passed, 130, 'reviewer'),
          _step(UnitStepKind.landed, 128, 'coordinator'),
        ],
      ),
      _unit(
        'A2',
        'Sample layers',
        status: UnitStatus.review,
        place: 2,
        item: 'welcome',
        steps: [
          _step(UnitStepKind.added, 146, 'coordinator'),
          _step(UnitStepKind.started, 135, 'implementer'),
          _step(UnitStepKind.done, 40, 'implementer'),
        ],
      ),
      _unit(
        'A3',
        'Sign-up hint',
        status: UnitStatus.working,
        place: 3,
        item: 'welcome',
        steps: [
          _step(UnitStepKind.added, 146, 'coordinator'),
          _step(UnitStepKind.started, 38, 'implementer'),
        ],
      ),
      _unit(
        'A4',
        'Invites',
        status: UnitStatus.queued,
        place: 4,
        item: 'invites',
        steps: [_step(UnitStepKind.added, 146, 'coordinator')],
      ),
    ],
    seenAt: _ago(24),
  );

  /// Each chat's state, by its chat: Onboarding's, its team's.
  late final states = <ChatId, StateView>{onboardingId: onboardingState};

  // Onboarding's page.

  static const welcomePageId = PageId(1);

  /// Where Onboarding's page is in atlas.
  static const onboardingPageFile = 'docs/welcome.html';

  /// The welcome page, as its agent opened it.
  late final welcomePage = AgentPage(
    id: welcomePageId,
    project: atlas.id,
    topic: 'welcome',
    chat: onboardingId,
    file: onboardingPageFile,
    latestVersion: 1,
    title: 'Welcome to atlas',
    openedAt: _ago(25),
    sentUpTo: 1,
  );

  /// The step your note is on, and where it stands on the page.
  static const _noteOnText = 'Bring in a layer from a file you have.';
  static const _noteOnPath = '#steps > li:nth-child(2)';

  /// The page at its one version, with your note on its second step and
  /// its agent's reply.
  late final welcomeView = AgentPageView(
    page: welcomePageId,
    version: 1,
    file: onboardingPageFile,
    thread: [
      PageEntry(
        kind: PageEntryKind.note,
        at: _ago(23),
        id: 'n1',
        note: 'n1',
        words: 'Should this step say which files it takes?',
        version: 1,
        path: _noteOnPath,
        text: _noteOnText,
      ),
      PageEntry(
        kind: PageEntryKind.reply,
        at: _ago(22),
        id: 'n2',
        note: 'n1',
        words:
            'Yes: GeoJSON and CSV with a latitude and a longitude. I will '
            'name both in the next version.',
      ),
    ],
  );

  /// The welcome page's file, its own styles inline: it loads nothing
  /// else.
  static const welcomeHtml = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Welcome to atlas</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
body { margin: 0; font: 15px/1.5 system-ui, sans-serif; background: #fff; color: #1c1d21; }
main { max-width: 560px; margin: 0 auto; padding: 24px 20px; }
h1 { margin: 0 0 6px; font-size: 24px; }
.lede { margin: 0 0 22px; color: #5b5e69; }
ol { margin: 0; padding: 0; list-style: none; counter-reset: step; }
li { position: relative; margin: 0 0 14px; padding: 12px 14px 12px 48px; border-radius: 10px; background: #f2f2f5; counter-increment: step; }
li::before { content: counter(step); position: absolute; left: 14px; top: 12px; width: 22px; height: 22px; border-radius: 50%; background: #6b4bc4; color: #fff; font-size: 13px; line-height: 22px; text-align: center; }
li b { display: block; }
@media (prefers-color-scheme: dark) {
  body { background: #0c0d0f; color: #ececef; }
  .lede { color: #9a9ca6; }
  li { background: #18191d; }
}
</style></head>
<body><main>
<h1>Welcome to atlas</h1>
<p class="lede">Three steps from an empty account to a map you can share.</p>
<ol id="steps">
<li><b>Make a map.</b> Pick a place and a zoom to start from.</li>
<li><b>Bring in a layer.</b> Bring in a layer from a file you have.</li>
<li><b>Share it.</b> Anyone you invite sees it as you left it.</li>
</ol>
</main></body></html>
''';

  /// The page's files, by the page, its version and the file's path.
  late final pageFiles = <(PageId, int, String), Uint8List>{
    (welcomePageId, 1, onboardingPageFile): Uint8List.fromList(
      utf8.encode(welcomeHtml),
    ),
  };

  // Search's review (review.md): its branch's one commit, which makes a
  // search match every word you type, in any order, over three files, with
  // your note on the line that matches them and its agent's answer.

  static const searchReviewId = PageId(2);

  static const matchFile = 'src/search/match.ts';
  static const wordsFile = 'src/search/words.ts';
  static const matchTestFile = 'test/search/match.test.ts';

  /// The branch it reads, which harbor's folder is on.
  static const searchBranch = 'search-every-word';

  static const _reviewBase = '5b1e0c7a2d9f4e6b8a3c1d0e9f7a6b5c4d3e2f10';
  static const _reviewHead = 'e7c41a9b3f2d8e5c6a0b9d1f4e3c2a7b8d6f5e01';

  /// The review's row, its notes each reaching its agent as you write it.
  late final searchReviewRow = AgentPage(
    id: searchReviewId,
    project: harbor.id,
    topic: 'review-search',
    chat: searchId,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: _ago(38),
  );

  /// The line your note is on: the one that matches every word.
  static const _everyLine =
      '  return words.every((word) => haystack.includes(word));';

  /// The review's thread: your note on the line that matches every word,
  /// and its agent's answer, which you haven't read yet.
  late final searchReviewView = AgentPageView(
    page: searchReviewId,
    version: 0,
    file: '',
    unread: const {'n1'},
    thread: [
      PageEntry(
        kind: PageEntryKind.note,
        at: _ago(33),
        id: 'n1',
        note: 'n1',
        words: 'Does an empty search still match everything?',
        path: '$matchFile:7',
        text: _everyLine,
        address: _reviewHead,
      ),
      PageEntry(
        kind: PageEntryKind.reply,
        at: _ago(32),
        id: 'n2',
        note: 'n1',
        words:
            'Yes: with no words, every() is true, as the phrase was before. '
            'A test says so in the next commit.',
      ),
    ],
  );

  /// The matcher's change: the phrase gone, every word in its place.
  static const _matchChange = ReviewChange(
    id: 'c1',
    oldStart: 1,
    oldCount: 6,
    newStart: 1,
    newCount: 8,
    commits: [_reviewHead],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 1,
        newLine: 1,
        text: "import { normalize } from './normalize';",
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 2,
        text: "import { wordsOf } from './words';",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 2,
        newLine: 3,
        text: '',
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 3,
        newLine: 4,
        text: 'export function matches(query: string, text: string) {',
      ),
      ReviewLine(
        kind: ReviewLineKind.removed,
        oldLine: 4,
        text: '  const phrase = normalize(query);',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.removed,
        oldLine: 5,
        text: '  return normalize(text).includes(phrase);',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 5,
        text: '  const words = wordsOf(query);',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 6,
        text: '  const haystack = normalize(text);',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 7,
        text: _everyLine,
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 6,
        newLine: 8,
        text: '}',
      ),
    ],
  );

  /// The new file that splits a search into its words.
  static const _wordsChange = ReviewChange(
    id: 'c2',
    newStart: 1,
    newCount: 7,
    commits: [_reviewHead],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 1,
        text: "import { normalize } from './normalize';",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 2,
        text: '',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 3,
        text: '/** The words of a search, each once, as typed. */',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 4,
        text: 'export function wordsOf(query: string): string[] {',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 5,
        text: r"  const words = normalize(query).split(/\s+/).filter(Boolean);",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 6,
        text: '  return [...new Set(words)];',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 7,
        text: '}',
        commit: _reviewHead,
      ),
    ],
  );

  /// The matcher's tests: two more, any order and every word.
  static const _matchTestChange = ReviewChange(
    id: 'c3',
    oldStart: 5,
    oldCount: 1,
    newStart: 5,
    newCount: 9,
    commits: [_reviewHead],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 5,
        newLine: 5,
        text: '});',
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 6,
        text: '',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 7,
        text: "test('finds the words in any order', () => {",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 8,
        text: "  expect(matches('map harbor', 'The harbor map')).toBe(true);",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 9,
        text: '});',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 10,
        text: '',
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 11,
        text: "test('needs every word', () => {",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 12,
        text: "  expect(matches('harbor tide', 'The harbor map')).toBe(false);",
        commit: _reviewHead,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 13,
        text: '});',
        commit: _reviewHead,
      ),
    ],
  );

  /// The review as the server reads it: its three files to review, the
  /// matcher waiting on you, its agent having answered your note on it.
  late final searchReview = Review(
    page: searchReviewId,
    branch: searchBranch,
    baseBranch: 'main',
    base: _reviewBase,
    head: _reviewHead,
    files: const [
      ReviewFile(path: matchFile, changes: [_matchChange]),
      ReviewFile(
        path: wordsFile,
        status: ReviewFileStatus.added,
        changes: [_wordsChange],
      ),
      ReviewFile(path: matchTestFile, changes: [_matchTestChange]),
    ],
    commits: [
      ReviewCommit(
        sha: _reviewHead,
        subject: 'feat: Search matches every word, in any order',
        author: 'Search',
        at: _ago(44),
        files: const [matchFile, wordsFile, matchTestFile],
        changes: const ['c1', 'c2', 'c3'],
        parents: const [_reviewBase],
      ),
    ],
    state: ReviewState(
      head: _reviewHead,
      files: [
        ReviewRow(key: matchFile, group: ReviewGroup.waitingOnYou, changes: 1),
        ReviewRow(key: wordsFile, group: ReviewGroup.toReview, changes: 1),
        ReviewRow(key: matchTestFile, group: ReviewGroup.toReview, changes: 1),
      ],
      commits: [
        ReviewRow(key: _reviewHead, group: ReviewGroup.toReview, changes: 3),
      ],
    ),
  );

  /// Each of the review's files at its head, by the review, its path and
  /// its side, as the code shows them whole.
  static final reviewFiles = <(PageId, String, CodeSide), List<String>>{
    (searchReviewId, matchFile, CodeSide.head): [
      "import { normalize } from './normalize';",
      "import { wordsOf } from './words';",
      '',
      'export function matches(query: string, text: string) {',
      '  const words = wordsOf(query);',
      '  const haystack = normalize(text);',
      _everyLine,
      '}',
    ],
    (searchReviewId, wordsFile, CodeSide.head): [
      for (final line in _wordsChange.lines) line.text,
    ],
    (searchReviewId, matchTestFile, CodeSide.head): [
      "import { matches } from '../../src/search/match';",
      '',
      "test('finds a phrase', () => {",
      "  expect(matches('harbor map', 'The harbor map')).toBe(true);",
      for (final line in _matchTestChange.lines) line.text,
    ],
  };

  /// What a box lists for [kind]'s agent in the demo (shortcuts.md): two
  /// skills made up for its projects, which `$` opens, and those Claude takes
  /// as commands, `/`.
  static ChatShortcuts shortcutsOf(AgentKind kind) => ChatShortcuts(
    agent: kind,
    skills: _skills,
    commands: kind == AgentKind.claude ? _skills : const [],
  );

  static const _skills = [
    Shortcut(
      name: 'release-notes',
      description: 'Drafts the notes of a release from its changes',
      source: ShortcutSource.project,
    ),
    Shortcut(
      name: 'check-docs',
      description: 'Checks each page of the docs against the code',
      source: ShortcutSource.project,
    ),
  ];

  // The decisions.

  static const releaseNotesLayoutId = DecisionId(1);
  static const searchMatchId = DecisionId(2);

  static const _layoutQuestion = 'How should the 2.4 notes be laid out?';

  /// Release notes' P1, waiting on you since it opened.
  late final releaseNotesLayout = Decision(
    id: releaseNotesLayoutId,
    project: tide.id,
    topic: 'release-notes',
    code: 'p1',
    chat: releaseNotesId,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    question: _layoutQuestion,
    recommended: const [TitledOption('A', 'One list, newest first')],
    openedAt: _ago(10),
    waitsSince: _ago(10),
  );

  late final releaseNotesLayoutView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: _layoutQuestion),
      DecisionBlock(
        id: 'ctx',
        text:
            'Twelve changes since 2.3: three you would notice, nine small '
            'fixes.',
      ),
      DecisionBlock(
        id: 'A',
        title: 'One list, newest first',
        text: 'Every change on one line, the three that matter on top.',
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'Grouped by area',
        text: 'Maps, sharing and accounts, each with its own short list.',
      ),
    ],
    captures: const [oneListCapture, byAreaCapture],
  );

  /// Option A's capture: the notes as one list, on the phone, light.
  static const oneListCapture = 'a.notes.412.light.png';

  /// Option B's capture: the notes grouped by area, on the phone, light.
  static const byAreaCapture = 'b.notes.412.light.png';

  static const _matchQuestion = 'How should search match the words you type?';

  /// Search's P1, settled on A.
  late final searchMatch = Decision(
    id: searchMatchId,
    project: harbor.id,
    topic: 'search',
    code: 'p1',
    chat: searchId,
    state: DecisionState.settled,
    kind: DecisionKind.one,
    latestVersion: 1,
    question: _matchQuestion,
    chosen: const [TitledOption('A', 'Every word, in any order')],
    openedAt: _ago(66),
    settledAt: _ago(51),
  );

  late final searchMatchView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: _matchQuestion),
      DecisionBlock(
        id: 'A',
        title: 'Every word, in any order',
        text: 'Each word you type must appear, wherever it stands.',
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'The words as typed',
        text: 'The whole phrase, in the order you typed it.',
      ),
    ],
    thread: [
      DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.answer,
        at: _ago(53),
        version: 1,
        options: const ['A'],
        text: 'Any order.',
      ),
      DecisionEntry(
        id: 'n2',
        kind: DecisionEntryKind.reply,
        at: _ago(51),
        text: 'Settled on A: every word, in any order. Changing the matcher.',
      ),
      DecisionEntry(
        kind: DecisionEntryKind.settle,
        at: _ago(51),
        options: const ['A'],
      ),
    ],
  );

  /// Every decision.
  late final decisions = [releaseNotesLayout, searchMatch];

  /// Each decision's view, by its decision.
  late final decisionViews = <DecisionId, DecisionView>{
    releaseNotesLayoutId: releaseNotesLayoutView,
    searchMatchId: searchMatchView,
  };

  /// Each decision's captures, by the decision and the capture's name: the
  /// app's assets they are read from, the 2.4 notes as each option lays
  /// them out, on the phone, light.
  static const captures = <(DecisionId, String), String>{
    (releaseNotesLayoutId, oneListCapture): 'assets/demo/$oneListCapture',
    (releaseNotesLayoutId, byAreaCapture): 'assets/demo/$byAreaCapture',
  };
}

// The demo's calls, as its world's threads hold them and its agents'
// turns write them (demo_script.dart).

/// Claude's call of [tool] on [summary], at [at], by its id [id]: a
/// file's read or edit naming it, a command by its description.
ToolCall claudeCall(
  String id,
  DateTime at,
  String tool,
  ToolKind kind,
  String summary, {
  bool file = false,
  bool running = false,
}) => ToolCall(
  id: id,
  at: at,
  name: tool,
  kind: kind,
  asCalled: tool,
  summary: summary,
  summaryCode: file ? null : false,
  files: file ? [summary] : null,
  callId: 'toolu-$id',
  running: running,
);

/// Codex's command [command], at [at], by its id [id].
ToolCall codexCommand(
  String id,
  DateTime at,
  String command, {
  bool running = false,
}) => ToolCall(
  id: id,
  at: at,
  name: 'command',
  kind: ToolKind.run,
  asCalled: 'CommandExecution',
  summary: command,
  summaryCode: true,
  callId: 'call-$id',
  running: running,
);

/// Codex's patch of [path], at [at], by its id [id].
ToolCall codexEdit(String id, DateTime at, String path) => ToolCall(
  id: id,
  at: at,
  name: 'Edit',
  kind: ToolKind.edit,
  asCalled: 'FileChange',
  summary: path,
  files: [path],
  callId: 'call-$id',
);
