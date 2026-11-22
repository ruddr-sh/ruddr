// A131's measure: a tool run when asked, never part of the app's suite or a
// land's check (the coordinator, 2026-11-21).
//
// Ten chats on the fake backend, Marketing among them in chat 29's shape:
// its counts and sizes only, every word made up. The app is driven from
// inside, through the framework, never through the system's input, and it
// reports:
// - each chat's first frame against its frame a second later, as each of
//   the ten opens once, and over ten switches;
// - the frames of the switches and of a glide over the chats' rows, by how
//   long each built and rastered;
// - the process's memory with the list in, and after.
//
// Build it in profile mode with `-t integration_test/measure.dart`. With
// `--dart-define=MEASURE_OUT=<file>` it writes its report there, else it
// prints it, in lines that start `A131-MEASURE`. Then it exits.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitType;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

/// Where the report goes, when the build names a file.
const _out = String.fromEnvironment('MEASURE_OUT');

/// How many items a page of the fake holds: as chat 29's newest did.
const _pageSize = 127;

/// When the chats' threads end: now, as the app starts.
final _now = DateTime.now();

/// Made-up words of about [length] characters, numbered by [seed].
String _words(String seed, int length) {
  const filler =
      'the rail and the review move together while the list keeps its '
      'order and each row its avatar ';
  final text = StringBuffer('$seed: ');
  while (text.length < length) {
    text.write(filler);
  }
  return text.toString().substring(0, length).trim();
}

/// [count] turns of [name]: your question and its agent's reply, of
/// [replyLength] characters, each a minute apart, ending [endsAgo] ago.
List<ThreadItem> _turns(
  String name,
  int count, {
  int replyLength = 160,
  Duration endsAgo = const Duration(minutes: 5),
}) {
  final from = _now.subtract(endsAgo).subtract(Duration(minutes: count));
  return [
    for (var n = 1; n <= count; n++) ...[
      YourMessage(
        id: '$name-q-$n',
        at: from.add(Duration(minutes: n)),
        text: _words('Question $n of $name', 60),
      ),
      AgentMessage(
        id: '$name-r-$n',
        at: from.add(Duration(minutes: n, seconds: 30)),
        text: _words('Reply $n of $name', replyLength),
      ),
    ],
  ];
}

/// Marketing in chat 29's shape: six turns, then your message, 300 calls
/// and thinkings, the agent's reply, your next message and 60 calls and
/// thinkings on it, the last call running. Its newest page holds the last
/// 65 of the 300, the reply, your message and what came after it; its
/// turn's start lies two pages and a half back.
List<ThreadItem> _chat29() {
  final at = _now.subtract(const Duration(minutes: 30));
  var n = 0;
  ThreadItem step(int i, {bool running = false}) {
    final when = at.add(Duration(seconds: ++n));
    return i % 3 == 0
        ? Thinking(id: 'mk-thinking-$n', at: when, text: _words('t$n', 240))
        : ToolCall(
            id: 'mk-call-$n',
            at: when,
            name: 'Bash',
            summary: _words('python3 tools/shots.py --frame $n', 48),
            running: running,
          );
  }

  return [
    ..._turns('Marketing', 6, endsAgo: const Duration(minutes: 31)),
    YourMessage(id: 'mk-start', at: at, text: _words('Draw the post', 44)),
    for (var i = 0; i < 300; i++) step(i),
    AgentMessage(
      id: 'mk-drawn',
      at: at.add(Duration(seconds: ++n)),
      text: _words('The post is drawn', 46),
    ),
    YourMessage(
      id: 'mk-clip',
      at: at.add(Duration(seconds: ++n)),
      text: _words('Now the clip', 22),
    ),
    for (var i = 1; i < 60; i++) step(i),
    step(1, running: true),
  ];
}

/// A chat of the list, [id], named [name], its latest [ago] ago.
Chat _chat(int id, String name, Duration ago, {bool working = false}) => Chat(
  id: ChatId(id),
  name: name,
  project: 'ruddr',
  state: working ? AgentState.working : AgentState.idle,
  latestAt: _now.subtract(ago),
  turnEndedAt: _now.subtract(ago),
);

/// The ten chats, Marketing, chat 29, first.
final _chats = [
  _chat(29, 'Marketing', const Duration(minutes: 1), working: true),
  _chat(26, 'Payments', const Duration(minutes: 4)),
  _chat(2, 'Search', const Duration(minutes: 6)),
  _chat(5, 'Design pages', const Duration(minutes: 8)),
  _chat(7, 'Brief', const Duration(minutes: 11)),
  _chat(1, 'Retry fix', const Duration(minutes: 15)),
  _chat(9, 'Release', const Duration(minutes: 22)),
  _chat(11, 'Notes', const Duration(minutes: 35)),
  _chat(13, 'Probe', const Duration(minutes: 50)),
  _chat(15, 'Budgets', const Duration(minutes: 70)),
];

/// A decision of [chat], [id], with code [code], waiting or settled on A.
Decision _decision(int id, ChatId chat, String code, {bool settled = false}) =>
    Decision(
      id: DecisionId(id),
      project: const ProjectId(1),
      topic: 'shell',
      code: code,
      chat: chat,
      state: settled ? DecisionState.settled : DecisionState.waiting,
      kind: DecisionKind.one,
      latestVersion: 1,
      openedAt: _now.subtract(const Duration(minutes: 20)),
      chosen: settled ? const [TitledOption('A', 'Docked, with Expand')] : null,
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

final _waiting = _decision(101, const ChatId(5), 'p101');
final _settled = _decision(102, const ChatId(7), 'p102', settled: true);

/// Each chat's thread.
Map<ChatId, List<ThreadItem>> _threads() {
  final cardAt = _now.subtract(const Duration(minutes: 9));
  return {
    const ChatId(29): _chat29(),
    const ChatId(26): _turns('Payments', 30),
    const ChatId(2): _turns('Search', 8, replyLength: 400),
    const ChatId(5): [
      ..._turns('Design pages', 10, endsAgo: const Duration(minutes: 10)),
      DecisionCard(id: 'decision:101', at: cardAt, decision: _waiting.id),
    ],
    const ChatId(7): [
      ..._turns('Brief', 12, endsAgo: const Duration(minutes: 14)),
      DecisionCard(
        id: 'decision:102',
        at: cardAt.subtract(const Duration(minutes: 3)),
        decision: _settled.id,
      ),
      DecisionLine(
        id: 'decision:102:n1',
        at: cardAt.subtract(const Duration(minutes: 2)),
        decision: _settled.id,
        entry: DecisionEntry(
          id: 'n1',
          kind: DecisionEntryKind.answer,
          at: cardAt.subtract(const Duration(minutes: 2)),
          version: 1,
          options: const ['A'],
        ),
      ),
      AgentMessage(
        id: 'brief-settled',
        at: cardAt,
        text: _words('Settled p102 on A', 90),
      ),
    ],
    const ChatId(1): _turns('Retry fix', 50, replyLength: 600),
    const ChatId(9): [
      for (final item in _turns('Release', 20))
        ...switch (item) {
          AgentMessage(:final id, :final at) => [
            ToolCall(
              id: '$id-call',
              at: at.subtract(const Duration(seconds: 10)),
              name: 'Bash',
              summary: _words('dart test $id', 40),
            ),
            item,
          ],
          _ => [item],
        },
    ],
    const ChatId(11): _turns('Notes', 12, replyLength: 300),
    const ChatId(13): _turns('Probe', 1),
    const ChatId(15): _turns('Budgets', 3),
  };
}

/// What [chat]'s thread draws now: each run of its text, with where it
/// stands in the thread's view and how tall it is, from the view's top.
List<String> _drawn(ChatId chat) {
  final drawn = <String>[];
  void visit(Element element, RenderBox? view) {
    final widget = element.widget;
    if (view == null && widget is ThreadView && widget.chat.id == chat) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.hasSize) view = box;
    }
    if (view != null && widget is RichText) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) {
        final at = box.localToGlobal(Offset.zero, ancestor: view);
        drawn.add(
          '${at.dy.round()} ${box.size.height.round()} '
          '${widget.text.toPlainText()}',
        );
      }
    }
    element.visitChildren((child) => visit(child, view));
  }

  WidgetsBinding.instance.rootElement?.visitChildren((e) => visit(e, null));
  return drawn;
}

/// The rows of the chats' list, where each stands.
List<Rect> _rows() {
  final rows = <Rect>[];
  void visit(Element element) {
    if (element.widget is ChatRow) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) {
        rows.add(box.localToGlobal(Offset.zero) & box.size);
      }
      return;
    }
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

/// [count] frames more.
Future<void> _frames(int count) async {
  for (var n = 0; n < count; n++) {
    await _frame();
  }
}

/// What the frames in [timings] took: how many, the slowest build and
/// raster, in ms, and how many took longer than 16 ms in either.
Map<String, Object> _timesOf(List<FrameTiming> timings) {
  double ms(Duration duration) => duration.inMicroseconds / 1000;
  var build = 0.0;
  var raster = 0.0;
  var over = 0;
  for (final timing in timings) {
    final b = ms(timing.buildDuration);
    final r = ms(timing.rasterDuration);
    if (b > build) build = b;
    if (r > raster) raster = r;
    if (b > 16 || r > 16) over++;
  }
  return {
    'frames': timings.length,
    'slowestBuildMs': double.parse(build.toStringAsFixed(2)),
    'slowestRasterMs': double.parse(raster.toStringAsFixed(2)),
    'over16': over,
  };
}

/// Opens [chat], and answers whether its first frame drew what it draws a
/// second later, and in how many of the frames between it drew otherwise.
Future<Map<String, Object>> _open(
  ProviderContainer container,
  ChatId chat,
  List<FrameTiming> timings,
) async {
  final from = timings.length;
  container.read(openChatIdProvider.notifier).open(chat);
  await _frame();
  final first = _drawn(chat);
  var changed = 0;
  for (var n = 0; n < 60; n++) {
    await _frame();
    if (!_same(first, _drawn(chat))) changed++;
  }
  final later = _drawn(chat);
  // The frames of this open, as the engine reported them by now.
  final frames = _timesOf(timings.sublist(from));
  String short(String line) =>
      line.length > 70 ? '${line.substring(0, 70)}…' : line;
  return {
    'chat': chat.value,
    'firstFrameDrew': first.length,
    'complete': first.isNotEmpty && _same(first, later),
    'framesChanged': changed,
    'frameTimes': frames,
    // What the first frame drew that the later doesn't, and the other way.
    'onlyFirst': [
      for (final line in first)
        if (!later.contains(line)) short(line),
    ].take(4).toList(),
    'onlyLater': [
      for (final line in later)
        if (!first.contains(line)) short(line),
    ].take(4).toList(),
  };
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Back from the chat open: to Home on the phone, a frame on the desktop.
Future<void> _back(ProviderContainer container, bool phone) async {
  if (phone) {
    await WidgetsBinding.instance.handlePopRoute();
    await _frames(40);
  }
}

/// Glides a pointer over the rows, from the first to the last and back, in
/// two seconds: a mouse's hover on the desktop, a finger's drag on the
/// phone.
Future<void> _glide(bool phone) async {
  final rows = _rows();
  if (rows.isEmpty) return;
  final top = rows.first.center;
  final bottom = rows.last.center;
  const steps = 60;
  Offset at(int n) {
    final t = n <= steps ? n / steps : (2 * steps - n) / steps;
    return Offset.lerp(top, bottom, t)!;
  }

  final binding = GestureBinding.instance;
  if (phone) {
    binding.handlePointerEvent(PointerDownEvent(pointer: 7, position: at(0)));
    for (var n = 1; n <= 2 * steps; n++) {
      binding.handlePointerEvent(
        PointerMoveEvent(pointer: 7, position: at(n), delta: at(n) - at(n - 1)),
      );
      await _frame();
    }
    binding.handlePointerEvent(
      PointerUpEvent(pointer: 7, position: at(2 * steps)),
    );
  } else {
    const mouse = PointerDeviceKind.mouse;
    binding.handlePointerEvent(
      PointerAddedEvent(kind: mouse, device: 9, position: at(0)),
    );
    for (var n = 0; n <= 2 * steps; n++) {
      binding.handlePointerEvent(
        PointerHoverEvent(
          kind: mouse,
          device: 9,
          position: at(n),
          delta: n == 0 ? Offset.zero : at(n) - at(n - 1),
        ),
      );
      await _frame();
    }
    binding.handlePointerEvent(
      PointerRemovedEvent(kind: mouse, device: 9, position: at(2 * steps)),
    );
  }
  await _frames(30);
}

/// Ten switches, Marketing every other one.
const _tenSwitches = [29, 26, 29, 2, 29, 5, 29, 7, 29, 1];

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final timings = <FrameTiming>[];
  binding.addTimingsCallback(timings.addAll);
  final backend = FakeBackend(
    chats: _chats,
    threads: _threads(),
    pageSize: _pageSize,
    decisions: [_waiting, _settled],
    decisionViews: {_waiting.id: _view('p101'), _settled.id: _view('p102')},
  );
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const RuddrApp()),
  );
  final phone = container.read(onPhoneProvider);
  // The list in, and resting.
  for (var n = 0; n < 600 && _rows().length < _chats.length; n++) {
    await _frame();
  }
  await _frames(120);
  final rssList = ProcessInfo.currentRss;

  final opens = <Map<String, Object>>[];
  for (final chat in _chats) {
    opens.add(await _open(container, chat.id, timings));
    await _back(container, phone);
  }
  final switchesFrom = timings.length;
  final switches = <Map<String, Object>>[];
  for (final chat in _tenSwitches) {
    switches.add(await _open(container, ChatId(chat), timings));
    await _back(container, phone);
  }
  final switchTimes = _timesOf(timings.sublist(switchesFrom));
  if (!phone) container.read(openChatIdProvider.notifier).close();
  await _frames(60);
  timings.clear();
  await _glide(phone);
  final glideTimes = _timesOf(timings);

  final report = jsonEncode({
    'platform': Platform.operatingSystem,
    'phone': phone,
    'window': [
      for (final view in binding.platformDispatcher.views)
        '${view.physicalSize.width.round()}x'
            '${view.physicalSize.height.round()}@${view.devicePixelRatio}',
    ],
    'opens': opens,
    'opensComplete': opens.where((o) => o['complete'] == true).length,
    'switches': switches,
    'switchesComplete': switches.where((o) => o['complete'] == true).length,
    'switchFrames': switchTimes,
    'glideFrames': glideTimes,
    'rssListMb': rssList ~/ (1 << 20),
    'rssEndMb': ProcessInfo.currentRss ~/ (1 << 20),
    'maxRssMb': ProcessInfo.maxRss ~/ (1 << 20),
  });
  if (_out.isNotEmpty) {
    File(_out).writeAsStringSync(report);
  } else {
    for (var at = 0; at < report.length; at += 700) {
      final end = at + 700 < report.length ? at + 700 : report.length;
      // ignore: avoid_print
      print('A131-MEASURE ${at ~/ 700} ${report.substring(at, end)}');
    }
    // ignore: avoid_print
    print('A131-MEASURE end');
  }
  // Closed as the app closes, so that it ends cleanly; else at once.
  try {
    await ServicesBinding.instance.exitApplication(AppExitType.required);
  } on Object {
    // A platform that has no such exit goes on below.
  }
  exit(0);
}
