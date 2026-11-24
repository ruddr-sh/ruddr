// A133's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A131's was.
//
// The review of the test fixtures' picker, on the fake backend, with two
// files made up for it: one whose 21 changes have 20 folds between them, and
// a long added one of 3000 lines. Every word is made up. The app is driven
// from inside, through the framework's own bindings, never through the
// system's input, and its window is never shown. It reports, for 20 folds
// opening, a definition opening and closing 10 times, and a long file's
// scroll, the frames each drew, by how long each built and rastered.
//
// Build it in profile mode with `-t integration_test/measure_code.dart`.
// With `--dart-define=MEASURE_OUT=<file>` it writes its report there, else
// it prints it, in lines that start `A133-MEASURE`. Then it exits. With
// `--dart-define=TRACE_LAYOUTS=true` it also traces its sixteenth fold.
//
// On the owner's Windows, run it only at a time the owner names, as
// AGENTS.md's *Processes and ports* says: its runner shows without
// activating, off screen, and a check stops it as soon as the foreground
// window becomes one of its own. Its run of 2026-11-23 took the foreground
// 20 s in, likely through a tap that focused a widget, which asks the
// engine to focus its view; so nothing in it takes focus now
// ([ExcludeFocus]).
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' show AppExitType, FramePhase;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;

import '../test/support/decision_fixtures.dart' show DecisionsPage;
import '../test/support/fixtures.dart' show Projects;
import '../test/support/review_fixtures.dart';

/// Where the report goes, when the build names a file.
const _out = String.fromEnvironment('MEASURE_OUT');

/// Whether the folds are also traced, each render object's layout on the
/// VM's timeline, read back from the process's own VM service: slower, so
/// its frame times aren't the measure's.
const _traceLayouts = bool.fromEnvironment('TRACE_LAYOUTS');

const _folds = 'ruddr_flutter/lib/src/shell/folds_view.dart';
const _long = 'ruddr_flutter/lib/src/shell/long_view.dart';

/// Line [n] of a made-up file, and its tokens.
String _line(int n) => '  final value$n = compute$n(input, $n); // step $n';
List<CodeToken> _tokensOf(int n) {
  final text = _line(n);
  final value = text.indexOf('value');
  final compute = text.indexOf('compute');
  final input = text.indexOf('input');
  final comment = text.indexOf('//');
  return [
    CodeToken(2, 5, CodeKind.keyword),
    CodeToken(value, 'value$n'.length, CodeKind.variable),
    CodeToken(compute, 'compute$n'.length, CodeKind.method),
    CodeToken(input, 5, CodeKind.parameter),
    CodeToken(comment, text.length - comment, CodeKind.comment),
  ];
}

/// The folds' file at its head: 21 added lines, each after 30 that were
/// there, so that 20 folds stand between its changes.
const _foldGap = 30;
const _foldChanges = 21;
final _foldsHead = [
  for (var n = 1; n <= _foldChanges * (_foldGap + 1); n++) _line(n),
];
final _foldsBase = [
  for (var n = 1; n <= _foldChanges * (_foldGap + 1); n++)
    if (n % (_foldGap + 1) != 0) _line(n),
];
final _foldsFile = ReviewFile(
  path: _folds,
  changes: [
    for (var c = 1; c <= _foldChanges; c++)
      ReviewChange(
        id: 'f$c',
        oldStart: c * _foldGap,
        oldCount: 0,
        newStart: c * (_foldGap + 1),
        newCount: 1,
        commits: const [ReviewPage.second],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: c * (_foldGap + 1),
            text: _line(c * (_foldGap + 1)),
            commit: ReviewPage.second,
          ),
        ],
      ),
  ],
);

/// The long file, added whole.
const _longLines = 3000;
final _longFile = ReviewFile(
  path: _long,
  status: ReviewFileStatus.added,
  changes: [
    ReviewChange(
      id: 'long',
      newStart: 1,
      newCount: _longLines,
      commits: const [ReviewPage.second],
      lines: [
        for (var n = 1; n <= _longLines; n++)
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: n,
            text: _line(n),
            commit: ReviewPage.second,
          ),
      ],
    ),
  ],
);

FakeBackend _backend() {
  final old = ReviewPage.reviewOf();
  ReviewRow row(String key, int changes) => ReviewRow(
    key: key,
    group: ReviewGroup.toReview,
    changes: changes,
    marked: 0,
  );
  final review =
      Review(
            page: ReviewPage.id,
            branch: old.branch,
            baseBranch: old.baseBranch,
            base: old.base,
            head: old.head,
            files: [...old.files, _foldsFile, _longFile],
            commits: old.commits,
            state: ReviewState(
              head: old.state.head,
              seenHead: old.state.seenHead,
              files: [
                ...old.state.files,
                row(_folds, _foldChanges),
                row(_long, 1),
              ],
              commits: old.state.commits,
            ),
          )
          .withCode(ReviewPage.picker, ReviewPage.pickerCode)
          .withCode(
            _folds,
            ReviewFileCode(
              head: {
                for (var n = 1; n <= _foldsHead.length; n++) n: _tokensOf(n),
              },
            ),
          )
          .withCode(
            _long,
            ReviewFileCode(
              head: {for (var n = 1; n <= _longLines; n++) n: _tokensOf(n)},
            ),
          );
  return FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      ReviewPage.chat.id: [ReviewPage.card],
    },
    decisions: DecisionsPage.decisions,
    decisionViews: DecisionsPage.views,
    pages: [ReviewPage.row],
    pageViews: {ReviewPage.id: ReviewPage.viewOf()},
    reviews: {ReviewPage.id: review},
    reviewOpens: {ReviewPage.chat.id: ReviewPage.row},
    reviewFiles: {
      (ReviewPage.id, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerAtHead,
      (ReviewPage.id, _folds, CodeSide.head): _foldsHead,
      (ReviewPage.id, _folds, CodeSide.base): _foldsBase,
      (ReviewPage.id, _long, CodeSide.head): [
        for (var n = 1; n <= _longLines; n++) _line(n),
      ],
    },
    reviewTokens: {
      (ReviewPage.id, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerTokensAtHead,
      (ReviewPage.id, _folds, CodeSide.head): {
        for (var n = 1; n <= _foldsHead.length; n++) n: _tokensOf(n),
      },
      (ReviewPage.id, _long, CodeSide.head): {
        for (var n = 1; n <= _longLines; n++) n: _tokensOf(n),
      },
    },
    reviewDefinitions: ReviewPage.definitions,
    reviewHovers: ReviewPage.hovers,
  );
}

/// The binding, timing each frame's phases on the UI thread: its
/// animations, then its build, layout, paint and compositing, by the
/// engine's time of the frame. Its drawFrame is Flutter's own, but for
/// reporting the first frame, which no part of this measure waits on.
class _TimedBinding extends WidgetsFlutterBinding {
  /// Each frame's time and phases, in µs: animations, build, layout,
  /// paint, compositing.
  final phases = <(int, int, int, int, int, int)>[];
  int _animations = 0;

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    final clock = Stopwatch()..start();
    super.handleBeginFrame(rawTimeStamp);
    _animations = clock.elapsedMicroseconds;
  }

  @override
  void drawFrame() {
    final clock = Stopwatch()..start();
    if (rootElement != null) buildOwner!.buildScope(rootElement!);
    final built = clock.elapsedMicroseconds;
    rootPipelineOwner.flushLayout();
    final laid = clock.elapsedMicroseconds;
    rootPipelineOwner.flushCompositingBits();
    rootPipelineOwner.flushPaint();
    final painted = clock.elapsedMicroseconds;
    if (sendFramesToEngine) {
      for (final view in renderViews) {
        view.compositeFrame();
      }
      rootPipelineOwner.flushSemantics();
    }
    final composited = clock.elapsedMicroseconds;
    buildOwner!.finalizeTree();
    phases.add((
      currentSystemFrameTimeStamp.inMicroseconds,
      _animations,
      built,
      laid - built,
      painted - laid,
      composited - painted,
    ));
  }
}

/// The phases of the frames within [spans] whose UI work took over 16 ms:
/// each as its frame in its span, then its animations, build, layout,
/// paint and compositing, in ms, as `3:0.2/1.0/12.4/2.1/0.3`.
List<String> _slowPhasesOf(
  List<(int, int, int, int, int, int)> phases,
  List<(int, int)> spans,
) {
  String ms(int micros) => (micros / 1000).toStringAsFixed(1);
  final slow = <String>[];
  for (final span in spans) {
    var k = 0;
    for (final (at, a, b, l, p, c) in phases) {
      if (at <= span.$1 || at > span.$2) continue;
      if (a + b + l + p + c > 16000 && slow.length < 40) {
        slow.add('$k:${ms(a)}/${ms(b)}/${ms(l)}/${ms(p)}/${ms(c)}');
      }
      k++;
    }
  }
  return slow;
}

/// The process's own VM service, over its web socket.
class _Vm {
  _Vm(this._socket) {
    _socket.listen((message) {
      final json = jsonDecode(message as String) as Map<String, Object?>;
      _waiting.remove(json['id'])?.complete(json);
    });
  }

  static Future<_Vm?> open() async {
    var info = await developer.Service.getInfo();
    if (info.serverWebSocketUri == null) {
      info = await developer.Service.controlWebServer(enable: true);
    }
    final uri = info.serverWebSocketUri;
    return uri == null ? null : _Vm(await WebSocket.connect(uri.toString()));
  }

  final WebSocket _socket;
  final _waiting = <String, Completer<Map<String, Object?>>>{};
  var _next = 0;

  Future<Map<String, Object?>> call(
    String method, [
    Map<String, Object?> params = const {},
  ]) {
    final id = '${++_next}';
    final answer = _waiting[id] = Completer<Map<String, Object?>>();
    _socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    return answer.future;
  }

  Future<void> close() => _socket.close();
}

/// The timeline's events, by their names: how many, and how long they took
/// all together without the events inside them, in ms, the top [count].
List<String> _selfTimesOf(List<Object?> events, int count) {
  final byThread = <Object?, List<Map<String, Object?>>>{};
  for (final event in events.cast<Map<String, Object?>>()) {
    final phase = event['ph'];
    if (phase != 'B' && phase != 'E' && phase != 'X') continue;
    (byThread[event['tid']] ??= []).add(event);
  }
  final self = <String, int>{};
  final counts = <String, int>{};
  for (final thread in byThread.values) {
    thread.sort((a, b) => (a['ts']! as int).compareTo(b['ts']! as int));
    // Open events: name, start, time inside them.
    final open = <(String, int, int)>[];
    void end(int at) {
      final (name, start, inside) = open.removeLast();
      final took = at - start;
      self[name] = (self[name] ?? 0) + took - inside;
      counts[name] = (counts[name] ?? 0) + 1;
      if (open.isNotEmpty) {
        final (n, s, i) = open.removeLast();
        open.add((n, s, i + took));
      }
    }

    // X events end on their own: kept by their ends, ended as time passes.
    final ends = <int>[];
    for (final event in thread) {
      final at = event['ts']! as int;
      while (ends.isNotEmpty && ends.last <= at) {
        end(ends.removeLast());
      }
      switch (event['ph']) {
        case 'B':
          open.add((event['name']! as String, at, 0));
        case 'E':
          if (open.isNotEmpty) end(at);
        case 'X':
          open.add((event['name']! as String, at, 0));
          ends.add(at + (event['dur'] as int? ?? 0));
      }
    }
    while (ends.isNotEmpty) {
      end(ends.removeLast());
    }
  }
  final names = self.keys.toList()
    ..sort((a, b) => self[b]!.compareTo(self[a]!));
  return [
    for (final name in names.take(count))
      '$name ×${counts[name]}: ${(self[name]! / 1000).toStringAsFixed(1)}',
  ];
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

/// Every element whose widget [test] takes, laid out and on the screen.
List<Element> _all(bool Function(Widget widget) test) {
  final found = <Element>[];
  void visit(Element element) {
    if (test(element.widget)) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) found.add(element);
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

Rect _rectOf(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// The screen's size, in logical pixels.
Size get _screen {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  return view.physicalSize / view.devicePixelRatio;
}

bool _onScreen(Rect rect) =>
    rect.top >= 0 && rect.bottom <= _screen.height && rect.height > 0;

var _pointer = 40;

/// A tap at [at], a finger's, as the framework takes it.
Future<void> _tapAt(Offset at) async {
  final binding = GestureBinding.instance;
  final pointer = ++_pointer;
  binding.handlePointerEvent(PointerDownEvent(pointer: pointer, position: at));
  await _frame();
  binding.handlePointerEvent(PointerUpEvent(pointer: pointer, position: at));
}

/// Taps the text [text], within what [within] finds when given.
Future<bool> _tapText(String text, {bool Function(Widget)? within}) async {
  final found = _all(
    (widget) => widget is RichText && widget.text.toPlainText() == text,
  );
  for (final element in found) {
    if (within != null) {
      var inside = false;
      element.visitAncestorElements((ancestor) {
        inside = within(ancestor.widget);
        return !inside;
      });
      if (!inside) continue;
    }
    await _tapAt(_rectOf(element).center);
    return true;
  }
  return false;
}

const _ctrl = KeyDownEvent(
  physicalKey: PhysicalKeyboardKey.controlLeft,
  logicalKey: LogicalKeyboardKey.controlLeft,
  timeStamp: Duration.zero,
);
const _ctrlUp = KeyUpEvent(
  physicalKey: PhysicalKeyboardKey.controlLeft,
  logicalKey: LogicalKeyboardKey.controlLeft,
  timeStamp: Duration.zero,
);

/// Clicks [word] of the code's line reading [text] with Ctrl held.
Future<bool> _ctrlClick(String text, String word) async {
  final found = _all(
    (widget) => widget is RichText && widget.text.toPlainText() == text,
  );
  if (found.isEmpty) return false;
  final paragraph = found.first.findRenderObject()! as RenderParagraph;
  final at = text.indexOf(word) + word.length ~/ 2;
  final caret = paragraph.getOffsetForCaret(
    TextPosition(offset: at),
    Rect.zero,
  );
  final point = paragraph.localToGlobal(
    caret + Offset(0, paragraph.size.height / 2),
  );
  HardwareKeyboard.instance.handleKeyEvent(_ctrl);
  await _tapAt(point);
  HardwareKeyboard.instance.handleKeyEvent(_ctrlUp);
  return true;
}

/// The engine's time of the frame drawn last, as its timings tell it.
int get _now =>
    SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds;

/// What the frames that began within [spans] took: how many, the slowest
/// build and raster, in ms, the 90th build, and how many took longer than
/// 16 ms in either.
Map<String, Object> _timesOf(
  List<FrameTiming> timings,
  List<(int, int)> spans,
) {
  double ms(Duration duration) => duration.inMicroseconds / 1000;
  double round(double value) => double.parse(value.toStringAsFixed(1));
  int at(FrameTiming timing) =>
      timing.timestampInMicroseconds(FramePhase.vsyncStart);
  final ordered = [...timings]..sort((a, b) => at(a).compareTo(at(b)));
  final builds = <double>[];
  var raster = 0.0;
  var over = 0;
  // Each slow frame, as `<its frame in its span>:<build>/<raster>`.
  final slow = <String>[];
  for (final span in spans) {
    var k = 0;
    for (final timing in ordered) {
      final t = at(timing);
      if (t <= span.$1 || t > span.$2) continue;
      final b = ms(timing.buildDuration);
      final r = ms(timing.rasterDuration);
      builds.add(b);
      if (r > raster) raster = r;
      if (b > 16 || r > 16) {
        over++;
        if (slow.length < 40) slow.add('$k:${round(b)}/${round(r)}');
      }
      k++;
    }
  }
  builds.sort();
  return {
    'slow': slow,
    'frames': builds.length,
    'over16': over,
    'slowestBuildMs': builds.isEmpty ? 0 : round(builds.last),
    'p90BuildMs': builds.isEmpty
        ? 0
        : round(
            builds[(builds.length * 0.9).floor().clamp(0, builds.length - 1)],
          ),
    'slowestRasterMs': round(raster),
  };
}

/// Runs [act], and gives back the span of the frames it drew: from the
/// frame before it to the last of the [after] frames after it.
Future<(int, int)> _span(Future<void> Function() act, {int after = 40}) async {
  await _frames(2);
  final from = _now;
  await act();
  await _frames(after);
  return (from, _now);
}

/// The code's scroll, as its first line shown is in.
ScrollPosition? _codeScroll() {
  final lines = _all((widget) => widget is ReviewLineRow);
  if (lines.isEmpty) return null;
  return Scrollable.maybeOf(lines.first)?.position;
}

Future<void> main() async {
  final binding = _TimedBinding();
  final timings = <FrameTiming>[];
  binding.addTimingsCallback(timings.addAll);
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(_backend())],
  );
  runApp(
    ExcludeFocus(
      child: UncontrolledProviderScope(
        container: container,
        child: const RuddrApp(),
      ),
    ),
  );
  await _frames(120);
  container.read(openChatIdProvider.notifier).open(ReviewPage.chat.id);
  await _frames(60);
  final panel = container.read(sidePanelProvider.notifier);
  panel.openPage(ReviewPage.id);
  await _frames(60);
  panel.expand();
  await _frames(90);
  final notes = <String>[];

  // Twenty folds, each opened as it stands on the screen.
  final vm = _traceLayouts ? await _Vm.open() : null;
  if (vm != null) {
    await vm.call('setVMTimelineFlags', {
      'recordedStreams': ['Dart', 'Embedder', 'GC'],
    });
  }
  // The sixteenth fold alone is traced: the timeline keeps about two folds'
  // frames, and the later folds are the slower.
  var traced = const <Object?>[];
  final churn = <String>[];
  await _tapText('folds_view.dart');
  await _frames(90);
  final folds = <(int, int)>[];
  for (var tries = 0; folds.length < 20 && tries < 200; tries++) {
    final shown = _all(
      (widget) => widget is ReviewFoldRow,
    ).map(_rectOf).where(_onScreen).toList();
    if (shown.isEmpty) {
      final scroll = _codeScroll();
      if (scroll == null) break;
      scroll.jumpTo(
        (scroll.pixels + _screen.height / 2).clamp(0, scroll.maxScrollExtent),
      );
      await _frames(20);
      continue;
    }
    final tracing = vm != null && folds.length == 15;
    if (tracing) {
      debugProfileLayoutsEnabled = true;
      await vm.call('clearVMTimeline');
    }
    if (tracing) {
      // Each frame of it: how many of the code's line rows are new since
      // the frame before, how many went, and where the code is scrolled.
      folds.add(
        await _span(() async {
          await _tapAt(shown.first.center);
          var before = <Element>{};
          for (var frame = 0; frame < 20; frame++) {
            await _frame();
            final now = _all((widget) => widget is ReviewLineRow).toSet();
            churn.add(
              '${now.difference(before).length}+'
              '${before.difference(now).length}-'
              '@${_codeScroll()?.pixels.round()}',
            );
            before = now;
          }
        }, after: 20),
      );
    } else {
      folds.add(await _span(() => _tapAt(shown.first.center)));
    }
    if (tracing) {
      debugProfileLayoutsEnabled = false;
      final timeline = await vm.call('getVMTimeline');
      final result = timeline['result'] as Map<String, Object?>?;
      traced = result?['traceEvents'] as List<Object?>? ?? const [];
    }
  }
  notes.add('folds opened: ${folds.length}');
  var foldsTraced = <String>[];
  if (vm != null) {
    notes.add('traced events: ${traced.length}');
    foldsTraced = [
      churn.join(' '),
      ..._slowPhasesOf(binding.phases, [folds[15]]),
      ..._selfTimesOf(traced, 30),
    ];
    await vm.call('setVMTimelineFlags', {'recordedStreams': <String>[]});
    await vm.close();
  }

  // A definition opening and closing, ten times.
  await _tapText('picker.dart');
  await _frames(90);
  final opens = <(int, int)>[];
  final closes = <(int, int)>[];
  for (var n = 0; n < 10; n++) {
    var clicked = false;
    opens.add(
      await _span(() async {
        clicked = await _ctrlClick('    if (model == state) return;', 'model');
      }),
    );
    if (!clicked) {
      notes.add('line 42 not found');
      break;
    }
    var closed = false;
    closes.add(
      await _span(() async {
        closed = await _tapText('Close', within: (w) => w is ReviewPeek);
      }),
    );
    if (!closed) {
      notes.add('Close not found at ${n + 1}');
      break;
    }
  }

  // The long file's scroll: 90 notches, one each other frame.
  await _tapText('long_view.dart');
  await _frames(90);
  final code = _all((widget) => widget is ReviewLineRow);
  final scroll = <(int, int)>[];
  if (code.isEmpty) {
    notes.add('long file not shown');
  } else {
    final at = Offset(_screen.width * 0.6, _screen.height / 2);
    scroll.add(
      await _span(() async {
        for (var n = 0; n < 90; n++) {
          GestureBinding.instance.handlePointerEvent(
            PointerScrollEvent(position: at, scrollDelta: const Offset(0, 50)),
          );
          await _frames(2);
        }
      }, after: 60),
    );
    notes.add('scrolled to ${_codeScroll()?.pixels.round()}');
  }
  await _frames(30);

  final report = jsonEncode({
    'platform': Platform.operatingSystem,
    'window': [
      for (final view in binding.platformDispatcher.views)
        '${view.physicalSize.width.round()}x'
            '${view.physicalSize.height.round()}@${view.devicePixelRatio}',
    ],
    'notes': notes,
    'folds': _timesOf(timings, folds),
    'foldsPhases': _slowPhasesOf(binding.phases, folds),
    'definitionOpens': _timesOf(timings, opens),
    'definitionOpensPhases': _slowPhasesOf(binding.phases, opens),
    'definitionCloses': _timesOf(timings, closes),
    'definitionClosesPhases': _slowPhasesOf(binding.phases, closes),
    'longScroll': _timesOf(timings, scroll),
    'longScrollPhases': _slowPhasesOf(binding.phases, scroll),
    'foldsTraced': foldsTraced,
    'maxRssMb': ProcessInfo.maxRss ~/ (1 << 20),
  });
  if (_out.isNotEmpty) {
    File(_out).writeAsStringSync(report);
  } else {
    // ignore: avoid_print
    print('A133-MEASURE $report');
  }
  try {
    await ServicesBinding.instance.exitApplication(AppExitType.required);
  } on Object {
    // A platform that has no such exit goes on below.
  }
  exit(0);
}
