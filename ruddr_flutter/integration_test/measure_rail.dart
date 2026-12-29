// A181's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A131's and A133's are.
//
// Thirty chats on the fake backend in six projects, in the shape of the
// owner's list on 2026-11-29: its counts alone, every name and word made
// up. One project holds 22 of them, two teams of seven and five members
// among them; six agents work, three more wait on a command they left
// running, one asks for an Allow?, 365 decisions were opened, eight of them
// waiting, and 81 pages. The open chat is the build team's coordinator, in a
// long turn of 300 calls. With `light` among its arguments, the open chat
// holds 30 turns alone and no command is left running. A working member's
// line changes every 600 ms, as the list hears from the agents at work. The
// window is a desktop's, maximized, with the rail and the side panel as
// wide as the owner's.
//
// The app is driven from inside, through its own state, never through the
// system's input, and nothing in it takes the focus ([ExcludeFocus]). With
// a chat open, the rail goes between Chats and Projects, both ways, eleven
// times, the first left out of the count; then twelve times more with a
// decision in the side panel; then, for A283, thirteen with the chat's page
// in it, the fixture's, forty notes' cards in its margin, the first left
// out, and thirteen with its margin closed. The page's views draw its still
// ([FakePageWeb]): what WebView2 does on the owner's Windows stays out of
// it. Each switch waits in real time, as the window's own frames come. It
// reports, for each way, the frames that began in the half second after
// the switch: how many, how many went over the frame's budget in build or
// raster, and the 50th, 90th and slowest build and raster; and, back in
// Chats, each switch's first four frames' build and raster, and how many
// page panes and cards the window holds.
//
// Build it in release or profile mode with
// `-t integration_test/measure_rail.dart`. With
// `--dart-define=MEASURE_OUT=<file>` it writes its report there, else it
// prints it, in lines that start `A181-MEASURE`. Then it exits.
//
// On the owner's Windows, its runner shows without activating, off screen,
// and a check stops it as soon as the foreground window becomes its own
// (AGENTS.md, *Processes and ports*).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitType, FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, PagePane;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;

import '../test/support/page_fixtures.dart' show PagesPage;
import '../test/support/pages.dart' show FakePageWeb;

/// Where the report goes, when the build names a file.
const _out = String.fromEnvironment('MEASURE_OUT');

/// The frame's budget at the owner's display's 59 Hz, in ms.
const _budget = 1000 / 59;

/// When the chats' threads end: now, as the app starts.
final _now = DateTime.now();

/// Made-up words of about [length] characters, numbered by [seed].
String _words(String seed, int length) {
  const filler =
      'the rail and the list move together while each row keeps its '
      'avatar and its line ';
  final text = StringBuffer('$seed: ');
  while (text.length < length) {
    text.write(filler);
  }
  return text.toString().substring(0, length).trim();
}

/// The six projects, by id, and their names: made up but this repository.
const _projects = {
  1: 'ruddr',
  2: 'atlas',
  3: 'harbor',
  4: 'meadow',
  5: 'orbit',
  6: 'quarry',
};

/// A chat of the list, [id], named [name], in project [project], its latest
/// [ago] ago.
Chat _chat(
  int id,
  String name,
  int project,
  Duration ago, {
  bool working = false,
  bool background = false,
  int? coordinator,
  List<Member> members = const [],
  List<Approval> approvals = const [],
}) => Chat(
  id: ChatId(id),
  name: name,
  project: _projects[project]!,
  projectId: ProjectId(project),
  state: working ? AgentState.working : AgentState.idle,
  machineAtWork: working,
  running: background,
  command: background ? 'dart test --reporter compact' : null,
  commandSince: background ? _now.subtract(const Duration(minutes: 3)) : null,
  word: background ? 'done' : null,
  latest: _words('Latest of $name', 70),
  latestAt: _now.subtract(ago),
  turnEndedAt: working ? null : _now.subtract(ago),
  seed: 'seed$id',
  coordinator: coordinator == null ? null : ChatId(coordinator),
  memberName: coordinator == null ? null : name,
  members: members,
  approvals: approvals,
);

/// A team's members: [names], from id [first] on, the first [working] of
/// them at work, under [coordinator].
List<Chat> _members(
  int coordinator,
  int first,
  List<String> names, {
  required int working,
  int background = 0,
}) => [
  for (var i = 0; i < names.length; i++)
    _chat(
      first + i,
      names[i],
      1,
      Duration(minutes: 2 + i * 3),
      working: i < working,
      background: i >= working && i < working + background,
      coordinator: coordinator,
    ),
];

/// Whether the run measures the light setup: no long turn and no command
/// left running, as `light` among its arguments asks.
var _light = false;

/// The build team: three of its members at work, and three more waiting on
/// a command they left running, but in the light setup.
final _buildTeam = _members(
  5,
  100,
  [
    'implementer',
    'reviewer',
    'app-implementer',
    'app-reviewer',
    'server-implementer',
    'server-reviewer',
    'light-implementer',
  ],
  working: 3,
  background: _light ? 0 : 3,
);

final _reviewTeam = _members(40, 120, [
  'navigator',
  'prober',
  'drafter',
  'checker',
  'scribe',
], working: 1);

/// The thirty chats.
final _chats = [
  _chat(
    5,
    'Build team',
    1,
    const Duration(minutes: 1),
    working: true,
    members: [
      for (final member in _buildTeam)
        Member(chat: member.id, name: member.memberName!),
    ],
  ),
  _chat(
    40,
    'Review team',
    1,
    const Duration(minutes: 3),
    members: [
      for (final member in _reviewTeam)
        Member(chat: member.id, name: member.memberName!),
    ],
  ),
  ..._buildTeam,
  ..._reviewTeam,
  _chat(
    6,
    'Landing copy',
    1,
    const Duration(minutes: 5),
    approvals: [
      Approval(
        id: 'a1',
        summary: 'Run the page shot',
        requestedAt: _now.subtract(const Duration(minutes: 5)),
      ),
    ],
  ),
  _chat(7, 'Cloud deploy', 1, const Duration(minutes: 9), working: true),
  _chat(8, 'Release notes', 1, const Duration(minutes: 14)),
  _chat(9, 'Client package', 1, const Duration(minutes: 22)),
  _chat(10, 'Phone install', 1, const Duration(minutes: 31)),
  _chat(11, 'Savings', 1, const Duration(minutes: 47)),
  _chat(12, 'Trademark', 1, const Duration(hours: 2)),
  _chat(13, 'Disk audit', 1, const Duration(hours: 5)),
  _chat(20, 'Search index', 2, const Duration(minutes: 12)),
  _chat(21, 'Import', 2, const Duration(minutes: 40)),
  _chat(22, 'Budgets', 2, const Duration(hours: 3)),
  _chat(23, 'Tiles', 2, const Duration(hours: 7)),
  _chat(30, 'Docks', 3, const Duration(hours: 1)),
  _chat(31, 'Seeds', 4, const Duration(hours: 4)),
  _chat(32, 'Paths', 5, const Duration(hours: 6)),
  _chat(33, 'Stones', 6, const Duration(hours: 9)),
];

/// [count] turns of [name]: your question and its agent's reply, each a
/// minute apart, ending five minutes ago.
List<ThreadItem> _turns(String name, int count) {
  final from = _now.subtract(Duration(minutes: 5 + count));
  return [
    for (var n = 1; n <= count; n++) ...[
      YourMessage(
        id: '$name-q-$n',
        at: from.add(Duration(minutes: n)),
        text: _words('Question $n of $name', 80),
      ),
      AgentMessage(
        id: '$name-r-$n',
        at: from.add(Duration(minutes: n, seconds: 30)),
        text: _words('Reply $n of $name', 420),
      ),
    ],
  ];
}

/// The Build team's thread: ten turns, then your message and its run of
/// 300 calls and thinkings, the last call running, as a coordinator's
/// long turn reads.
List<ThreadItem> _buildThread() {
  final at = _now.subtract(const Duration(minutes: 30));
  var n = 0;
  return [
    ..._turns('Build team', 10),
    YourMessage(id: 'bt-start', at: at, text: _words('Land the units', 44)),
    for (var i = 0; i < 300; i++)
      if (i % 3 == 0)
        Thinking(
          id: 'bt-thinking-$i',
          at: at.add(Duration(seconds: ++n)),
          text: _words('t$i', 240),
        )
      else
        ToolCall(
          id: 'bt-call-$i',
          at: at.add(Duration(seconds: ++n)),
          name: 'Bash',
          summary: _words('ruddr unit land A$i', 48),
          running: i == 299,
        ),
  ];
}

/// A decision of [chat], [id], with code [code], waiting.
Decision _decision(int id, ChatId chat, String code) => Decision(
  id: DecisionId(id),
  project: const ProjectId(1),
  topic: 'shell',
  code: code,
  chat: chat,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: _now.subtract(const Duration(minutes: 20)),
);

/// Its view: its question, its context and two options.
DecisionView _view(String code) => DecisionView(
  version: 1,
  blocks: [
    DecisionBlock(id: 'q', text: _words('Where does $code go', 40)),
    DecisionBlock(id: 'ctx', text: _words('Context of $code', 220)),
    DecisionBlock(
      id: 'A',
      title: 'Docked, with Expand',
      text: _words('Option A of $code', 120),
      recommended: true,
    ),
    DecisionBlock(
      id: 'B',
      title: 'Always its own window',
      text: _words('Option B of $code', 120),
    ),
  ],
  captures: const [],
);

final _first = _decision(101, const ChatId(5), 'p101');
final _second = _decision(102, const ChatId(6), 'p102');

/// The chats in ruddr that opened decisions and pages.
const _openers = [5, 40, 6, 7, 8, 9, 10, 11, 12, 13, 100, 101, 120];

/// The decisions: [_first] and [_second], six more waiting, and the rest
/// settled, 365 in all.
final _decisions = [
  _first,
  _second,
  for (var n = 0; n < 363; n++)
    Decision(
      id: DecisionId(200 + n),
      project: ProjectId(n % 6 == 5 ? 2 : 1),
      topic: 'topic${n % 40}',
      code: 'p${n + 3}',
      chat: ChatId(n % 6 == 5 ? 20 : _openers[n % _openers.length]),
      state: n < 6 ? DecisionState.waiting : DecisionState.settled,
      kind: DecisionKind.one,
      latestVersion: 1 + n % 3,
      openedAt: _now.subtract(Duration(hours: 1 + n)),
      chosen: n < 6 ? null : const [TitledOption('A', 'The first way')],
      settledAt: n < 6 ? null : _now.subtract(Duration(minutes: 30 + n * 50)),
    ),
];

/// The 81 pages, each of a chat in ruddr.
final _pages = [
  for (var n = 0; n < 81; n++)
    AgentPage(
      id: PageId(500 + n),
      project: const ProjectId(1),
      topic: 'page-topic-$n',
      chat: ChatId(_openers[n % _openers.length]),
      file: 'design/topic-$n/index.html',
      latestVersion: 1 + n % 5,
      seenVersion: 1 + n % 5,
      openedAt: _now.subtract(Duration(hours: 2 + n * 3)),
      title: 'Page $n',
    ),
];

/// The open chat's page in its panel (A283): the fixture's page, its forty
/// notes in the margin, each where the page tells it is, a card each.
final _page = AgentPage(
  id: PagesPage.id,
  project: const ProjectId(1),
  topic: 'decisions-page',
  chat: const ChatId(5),
  file: PagesPage.file,
  latestVersion: 1,
  seenVersion: 1,
  openedAt: _now.subtract(const Duration(hours: 1)),
  title: 'Decisions page',
);

/// The web side, its views drawing the page's still.
final _web = FakePageWeb()
  ..notePlaces.addAll({
    for (final (index, entry) in PagesPage.v1FortyNotes.thread.indexed)
      ?entry.note: Rect.fromLTWH(40, 60 + index * 48.0, 600, 24),
  });

/// How many of [T] the window holds.
int _count<T>() {
  var count = 0;
  void visit(Element element) {
    if (element.widget is T) count++;
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return count;
}

/// What each switch's first [count] frames took to build and raster, in
/// ms, by the switch.
List<List<String>> _firstOf(
  List<FrameTiming> timings,
  List<_Span> spans, {
  int count = 4,
}) => [
  for (final span in spans)
    [
      for (final timing
          in timings
              .where((timing) {
                final t = timing.timestampInMicroseconds(FramePhase.vsyncStart);
                return t > span.$1 && t <= span.$2;
              })
              .take(count))
        '${(timing.buildDuration.inMicroseconds / 1000).toStringAsFixed(1)}/'
            '${(timing.rasterDuration.inMicroseconds / 1000).toStringAsFixed(1)}',
    ],
];

/// A maximized desktop window, focused, with the rail and the side panel as
/// wide as the owner's.
class _Frame implements WindowFrame {
  @override
  void startDragging() {}

  @override
  void minimize() {}

  @override
  Future<void> toggleMaximized() async {}

  @override
  Future<void> doubleClickHead() async {}

  @override
  ValueListenable<double>? get lights => null;

  @override
  final ValueListenable<bool> maximized = ValueNotifier(true);

  @override
  final ValueListenable<bool> focused = ValueNotifier(true);

  @override
  Future<void> bringForward() async {}

  @override
  void close() {}

  @override
  void quit() {}

  @override
  set goesOn(bool goesOn) {}

  @override
  final ValueListenable<bool> closed = ValueNotifier(false);

  @override
  Future<bool> closedNow() async => false;

  @override
  final SideWidths sideWidths = const SideWidths(
    rail: 331.1,
    panel: 1514.7,
    margin: 429.6,
  );

  @override
  void keepSideWidths(SideWidths widths) {}

  @override
  bool keeps = true;
}

/// How many of the chats' rows the rail draws.
int _rows() {
  var rows = 0;
  void visit(Element element) {
    if (element.widget is ChatRow) rows++;
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return rows;
}

/// One frame more: asked for, and waited for.
Future<void> _frame() {
  SchedulerBinding.instance.scheduleFrame();
  return SchedulerBinding.instance.endOfFrame;
}

Future<void> _frames(int count) async {
  for (var n = 0; n < count; n++) {
    await _frame();
  }
}

/// The engine's time of the frame drawn last, as its timings tell it.
int get _engineNow =>
    SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds;

/// A switch: from the engine's time of the frame before it, for [span].
typedef _Span = (int, int);

/// Switches with [act], and waits in real time for [span], then [rest],
/// the window drawing its own frames; gives back the switch's span.
Future<_Span> _switch(
  void Function() act, {
  Duration span = const Duration(milliseconds: 500),
  Duration rest = const Duration(milliseconds: 400),
}) async {
  await _frame();
  final from = _engineNow;
  act();
  await Future<void>.delayed(span);
  final to = from + span.inMicroseconds;
  await Future<void>.delayed(rest);
  return (from, to);
}

/// What the frames that began within [spans] took.
Map<String, Object> _timesOf(List<FrameTiming> timings, List<_Span> spans) {
  double ms(Duration duration) => duration.inMicroseconds / 1000;
  double round(double value) => double.parse(value.toStringAsFixed(2));
  int at(FrameTiming timing) =>
      timing.timestampInMicroseconds(FramePhase.vsyncStart);
  final builds = <double>[];
  final rasters = <double>[];
  final totals = <double>[];
  var over = 0;
  final perSpan = <int>[];
  final slow = <String>[];
  for (final span in spans) {
    var k = 0;
    for (final timing in timings) {
      final t = at(timing);
      if (t <= span.$1 || t > span.$2) continue;
      final b = ms(timing.buildDuration);
      final r = ms(timing.rasterDuration);
      builds.add(b);
      rasters.add(r);
      totals.add(ms(timing.totalSpan));
      if (b > _budget || r > _budget) {
        over++;
        if (slow.length < 40) slow.add('$k:${round(b)}/${round(r)}');
      }
      k++;
    }
    perSpan.add(k);
  }
  double pick(List<double> values, double q) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    return round(
      sorted[(sorted.length * q).floor().clamp(0, sorted.length - 1)],
    );
  }

  return {
    'switches': spans.length,
    'frames': builds.length,
    'framesPerSwitch': perSpan,
    'overBudget': over,
    'buildP50': pick(builds, .5),
    'buildP90': pick(builds, .9),
    'buildMax': pick(builds, 1),
    'rasterP50': pick(rasters, .5),
    'rasterP90': pick(rasters, .9),
    'rasterMax': pick(rasters, 1),
    'totalP90': pick(totals, .9),
    'slow': slow,
  };
}

Future<void> main(List<String> args) async {
  _light = args.contains('light');
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final timings = <FrameTiming>[];
  binding.addTimingsCallback(timings.addAll);
  final backend = FakeBackend(
    chats: _chats,
    threads: {
      const ChatId(5): _light ? _turns('Build team', 30) : _buildThread(),
      const ChatId(7): _turns('Cloud deploy', 12),
    },
    decisions: _decisions,
    decisionViews: {_first.id: _view('p101'), _second.id: _view('p102')},
    pages: [..._pages, _page],
    pageViews: {_page.id: PagesPage.v1FortyNotes},
    pageFiles: PagesPage.files,
  );
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      windowFrameProvider.overrideWithValue(_Frame()),
      pageWebProvider.overrideWithValue(_web),
    ],
  );
  runApp(
    ExcludeFocus(
      child: UncontrolledProviderScope(
        container: container,
        child: const RuddrApp(),
      ),
    ),
  );
  // The list in, and resting.
  for (var n = 0; n < 600 && _rows() < 10; n++) {
    await _frame();
  }
  await _frames(120);
  container.read(openChatIdProvider.notifier).open(const ChatId(5));
  await _frames(90);
  final rail = container.read(railProvider.notifier);
  // A working member's line changes every 600 ms, each in turn.
  var heard = 0;
  final working = [..._buildTeam.take(3), ..._reviewTeam.take(1)];
  final hearing = Timer.periodic(const Duration(milliseconds: 600), (_) {
    heard++;
    final member = working[heard % working.length];
    backend.chats = [
      for (final chat in backend.chats)
        if (chat.id == member.id)
          chat.copyWith(
            latest: _words('Line $heard of ${member.name}', 70),
            latestAt: DateTime.now(),
          )
        else
          chat,
    ];
  });

  // The first way there and back, which builds what it shows the first
  // time, apart.
  final firstToProjects = await _switch(rail.showProjects);
  final firstToChats = await _switch(rail.showChats);
  final toProjects = <_Span>[];
  final toChats = <_Span>[];
  for (var n = 0; n < 10; n++) {
    toProjects.add(await _switch(rail.showProjects));
    toChats.add(await _switch(rail.showChats));
  }
  // Resting, the agents at work moving their avatars: the frames of half a
  // second, three times, for what the list draws with nothing switching.
  final resting = <_Span>[];
  for (var n = 0; n < 3; n++) {
    resting.add(await _switch(() {}));
  }
  // With a decision in the side panel.
  container.read(sidePanelProvider.notifier).open(_first.id);
  await _frames(90);
  final panelToProjects = <_Span>[];
  final panelToChats = <_Span>[];
  for (var n = 0; n < 12; n++) {
    panelToProjects.add(await _switch(rail.showProjects));
    panelToChats.add(await _switch(rail.showChats));
  }
  // With the chat's page in the side panel, its forty cards in the margin
  // (A283).
  container.read(sidePanelProvider.notifier).openPage(_page.id);
  await _frames(120);
  container.read(sidePanelProvider.notifier).openPageThreads();
  await _frames(180);
  final shown = (panes: _count<PagePane>(), cards: _count<NoteCard>());
  final pageToProjects = <_Span>[];
  final pageToChats = <_Span>[];
  for (var n = 0; n < 13; n++) {
    pageToProjects.add(await _switch(rail.showProjects));
    pageToChats.add(await _switch(rail.showChats));
  }
  final back = (panes: _count<PagePane>(), cards: _count<NoteCard>());
  // The page alone, its margin closed.
  container.read(sidePanelProvider.notifier).closePageThreads();
  await _frames(120);
  final bare = (panes: _count<PagePane>(), cards: _count<NoteCard>());
  final bareToProjects = <_Span>[];
  final bareToChats = <_Span>[];
  for (var n = 0; n < 13; n++) {
    bareToProjects.add(await _switch(rail.showProjects));
    bareToChats.add(await _switch(rail.showChats));
  }
  hearing.cancel();
  // The timings the engine still holds.
  await Future<void>.delayed(const Duration(seconds: 2));

  final report = jsonEncode({
    'platform': Platform.operatingSystem,
    'setup': _light ? 'light' : 'owner',
    'window': [
      for (final view in binding.platformDispatcher.views)
        '${view.physicalSize.width.round()}x'
            '${view.physicalSize.height.round()}@${view.devicePixelRatio}',
    ],
    'rows': _rows(),
    'firstToProjects': _timesOf(timings, [firstToProjects]),
    'firstToChats': _timesOf(timings, [firstToChats]),
    'toProjects': _timesOf(timings, toProjects),
    'toChats': _timesOf(timings, toChats),
    'resting': _timesOf(timings, resting),
    'panelToProjects': _timesOf(timings, panelToProjects),
    'panelToChats': _timesOf(timings, panelToChats),
    'pageShown': '${shown.panes} panes, ${shown.cards} cards',
    'pageBack': '${back.panes} panes, ${back.cards} cards',
    'pageToProjects': _timesOf(timings, pageToProjects.skip(1).toList()),
    'pageToChats': _timesOf(timings, pageToChats.skip(1).toList()),
    'toChatsFirst': _firstOf(timings, toChats.skip(5).toList()),
    'panelToChatsFirst': _firstOf(timings, panelToChats),
    'bareShown': '${bare.panes} panes, ${bare.cards} cards',
    'bareToChats': _timesOf(timings, bareToChats.skip(1).toList()),
    'bareToChatsFirst': _firstOf(timings, bareToChats.skip(1).toList()),
    'pageToChatsFirst': _firstOf(timings, pageToChats.skip(1).toList()),
    'pageToProjectsFirst': _firstOf(timings, pageToProjects.skip(1).toList()),
  });
  if (_out.isNotEmpty) {
    File(_out).writeAsStringSync(report);
  } else {
    for (var at = 0; at < report.length; at += 700) {
      final end = at + 700 < report.length ? at + 700 : report.length;
      // ignore: avoid_print
      print('A181-MEASURE ${at ~/ 700} ${report.substring(at, end)}');
    }
    // ignore: avoid_print
    print('A181-MEASURE end');
  }
  try {
    await ServicesBinding.instance.exitApplication(AppExitType.required);
  } on Object {
    // A platform that has no such exit goes on below.
  }
  exit(0);
}
