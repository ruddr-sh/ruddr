import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/thread.dart';
import 'pixels.dart';

/// The world a demo opens on (phone.md, *A demo*; design page 100, *The
/// demo*): three made-up projects, atlas, harbor and tide, and six chats on
/// them, one asking Allow?, one at work, one with a decision waiting on
/// you and one with a page, each with a few turns; the page, Onboarding's,
/// with its HTML and a note's thread; and two decisions, Release notes'
/// waiting, a capture of each option's layout on its pages, and Search's
/// settled. Every time in it is made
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
    seed: 'd3r2',
    createdAt: _ago(44),
    seenAt: _ago(9),
  );

  /// atlas's Onboarding, Claude's, its welcome page ready.
  late final onboarding = Chat(
    id: onboardingId,
    name: 'Onboarding',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    latest: 'The welcome page is ready for you to look at.',
    latestAt: _ago(25),
    seed: 'd4o9',
    createdAt: _ago(58),
    seenAt: _ago(24),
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
    seed: 'd6p8',
    createdAt: _yesterday(55),
    seenAt: _yesterday(-5),
  );

  /// Every chat, as page 100's Home lists them.
  late final chats = [
    mapTiles,
    docsPass,
    releaseNotes,
    onboarding,
    search,
    pricingTable,
  ];

  // Their threads.

  /// Claude's call of [tool] on [summary], at [at], by its id [id]: a
  /// file's read or edit naming it, a command by its description.
  ToolCall _claudeCall(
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
  ToolCall _codexCommand(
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
  ToolCall _codexEdit(String id, DateTime at, String path) => ToolCall(
    id: id,
    at: at,
    name: 'Edit',
    kind: ToolKind.edit,
    asCalled: 'FileChange',
    summary: path,
    files: [path],
    callId: 'call-$id',
  );

  /// Each chat's thread, by its chat.
  late final threads = <ChatId, List<ThreadItem>>{
    mapTilesId: [
      YourMessage(
        id: 'tiles-0a',
        at: _ago(48),
        text: 'Where does the map keep the tiles it has already drawn?',
      ),
      _claudeCall('tiles-0b', _ago(47), 'Grep', ToolKind.search, 'tileCache'),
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
      _claudeCall(
        'tiles-3',
        _ago(8),
        'Read',
        ToolKind.read,
        '/work/atlas/src/tiles/cache.ts',
        file: true,
      ),
      _claudeCall('tiles-4', _ago(7), 'Grep', ToolKind.search, 'cacheKey'),
      _claudeCall(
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
      _codexCommand('docs-0c', _ago(30), 'ls docs'),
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
      _codexCommand('docs-4', _ago(3), 'ls docs'),
      AgentMessage(
        id: 'docs-5',
        at: _ago(2),
        progress: true,
        text: 'Reading docs/setup.md',
      ),
      _codexCommand(
        'docs-6',
        _ago(2),
        "sed -n '1,160p' docs/setup.md",
        running: true,
      ),
    ],
    releaseNotesId: [
      YourMessage(id: 'notes-0a', at: _ago(44), text: 'Is 2.4 ready to tag?'),
      _claudeCall(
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
      _claudeCall(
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
        at: _ago(58),
        text: 'What does someone new to atlas see first?',
      ),
      _claudeCall(
        'welcome-0b',
        _ago(57),
        'Read',
        ToolKind.read,
        '/work/atlas/src/app/start.tsx',
        file: true,
      ),
      AgentMessage(
        id: 'welcome-0c',
        at: _ago(56),
        text:
            'An empty map with a search field. Nothing says what to do '
            'next.',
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
      _claudeCall(
        'welcome-3',
        _ago(31),
        'Write',
        ToolKind.edit,
        '/work/atlas/$onboardingPageFile',
        file: true,
      ),
      _claudeCall(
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
      _codexCommand('search-0c', _ago(95), 'npm run bench -- search'),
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
      _codexEdit('search-5', _ago(46), '/work/harbor/src/search/match.ts'),
      _codexCommand('search-6', _ago(42), 'npm test -- search'),
      AgentMessage(
        id: 'search-7',
        at: _ago(39),
        text:
            'Search now matches every word you type, in any order, and its '
            'tests pass.',
      ),
      AgentMessage(id: 'search-8', at: _ago(38), text: 'Its change is in.'),
    ],
    pricingTableId: [
      YourMessage(
        id: 'pricing-0a',
        at: _yesterday(55),
        text: 'How many plans does the pricing table show today?',
      ),
      Thinking(id: 'pricing-0b', at: _yesterday(54)),
      _codexCommand(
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
      _codexEdit(
        'pricing-4',
        _yesterday(18),
        '/work/tide/src/pricing/cards.tsx',
      ),
      _codexEdit(
        'pricing-5',
        _yesterday(12),
        '/work/tide/src/pricing/table.tsx',
      ),
      _codexCommand('pricing-6', _yesterday(6), 'npm run captures -- pricing'),
      AgentMessage(
        id: 'pricing-7',
        at: _yesterday(0),
        text: 'Two layouts are ready, in light and dark.',
      ),
    ],
  };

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

  /// Each decision's captures, by the decision and the capture's name, each
  /// painted as the demo's backend opens, into the fake's own store.
  static final captures = <(DecisionId, String), Uint8List Function()>{
    (releaseNotesLayoutId, oneListCapture): () => _notes(byArea: false),
    (releaseNotesLayoutId, byAreaCapture): () => _notes(byArea: true),
  };
}

/// The 2.4 notes on the phone, light, in shapes, half the phone's size: its
/// bar and title, then the twelve changes as one list, the three that
/// matter on top, or [byArea], under maps, sharing and accounts, each a
/// heading over its own short list.
Uint8List _notes({required bool byArea}) {
  const width = 412.0;
  const height = 915.0;
  const ground = Color(0xFFFFFFFF);
  const line = Color(0xFFE2E3E8);
  const ink = Color(0xFFC3C5CD);
  const ink2 = Color(0xFF8E909B);
  const mark = Color(0xFF2F8F5B);
  final pixels = Pixels((width / 2).round(), (height / 2).round());
  void box(
    double left,
    double top,
    double across,
    double down,
    Color color, [
    double radius = 0,
  ]) => pixels.fill(
    Rect.fromLTWH(left / 2, top / 2, across / 2, down / 2),
    color,
    radius: radius / 2,
  );
  box(0, 0, width, height, ground);
  box(18, 14, 34, 10, ink2, 4);
  box(16, 52, width * .5, 18, ink2, 8);
  box(16, 88, width - 32, 1.5, line);
  var top = 106.0;
  if (byArea) {
    for (final count in [4, 5, 3]) {
      box(16, top, width * .3, 14, mark, 6);
      top += 30;
      for (var change = 0; change < count; change++) {
        box(32, top, width * (.5 + (change % 3) * .1), 10, ink, 5);
        top += 22;
      }
      top += 18;
    }
  } else {
    for (var change = 0; change < 12; change++) {
      final matters = change < 3;
      box(16, top + 2, 8, 8, matters ? mark : ink, 4);
      box(
        34,
        top,
        width * (.55 + (change % 3) * .1),
        12,
        matters ? ink2 : ink,
        6,
      );
      top += 34;
    }
  }
  return pixels.png;
}
