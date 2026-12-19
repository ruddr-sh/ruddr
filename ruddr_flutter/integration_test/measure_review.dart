// The review measure on the owner's Windows (A297; A273's ruling 7;
// review.md, *Round 5*'s *Loading*): a tool run when asked, never part of
// the app's suite or a land's check. On the scenario of
// `review_measure.dart`, it reports the frames the scroll drew while the
// files' lines came, by how long each built and rastered.
//
// It runs in a scratch copy of ruddr_flutter and ruddr_client in the
// owner's %TEMP%, built in profile mode with
// `-t integration_test/measure_review.dart`, its runner patched to show its
// window off screen without activating it: in `flutter_window.cpp`'s
// OnCreate, the next frame's callback hides the window, then shows it at
// (-2700, 0) behind every other with `SWP_NOACTIVATE`, and `main.cpp` sizes
// it 2560 × 1040. Start it with `Start-Process -PassThru`, wait for its
// report, then stop it by its pid: a profile build's own exit, from Dart,
// ends in an access violation as the engine tears down. Before and after
// run back to back, under the same load.
//
// Nothing in it takes focus ([ExcludeFocus]), and it stops at once, saying
// so, if its own window ever becomes the foreground window, as AGENTS.md's
// *Processes and ports* asks of a probe, or if the window in front at its
// end isn't the one in front as it started. It keeps nothing of the
// owner's: no window places and no kept files (those are main.dart's), no
// notifications, and no WebView2 environment.
//
// Its arguments, as the runner passes its own: `--fixture=<a225.json>`,
// `--out=<report>`, and `--pick` to pick A225's row first; so one build
// measures the review whole and picked.
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:ffi/ffi.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show WebPageWeb, pageWebProvider;

import 'review_measure.dart';

/// Its report's file, as `--out=` names it.
var _out = '';

/// The foreground window, as Windows tells it, and whose it is.
final _user32 = DynamicLibrary.open('user32.dll');
final _foreground = _user32.lookupFunction<IntPtr Function(), int Function()>(
  'GetForegroundWindow',
);
final _threadProcess = _user32
    .lookupFunction<
      Uint32 Function(IntPtr, Pointer<Uint32>),
      int Function(int, Pointer<Uint32>)
    >('GetWindowThreadProcessId');

/// The process whose window [window] is, 0 for none.
int _ownerOf(int window) {
  if (window == 0) return 0;
  final owner = calloc<Uint32>();
  try {
    _threadProcess(window, owner);
    return owner.value;
  } finally {
    calloc.free(owner);
  }
}

/// Whether this process's window is the foreground window.
bool _oursInFront() => _ownerOf(_foreground()) == pid;

/// Stops the measure at once, saying why, as its own window took the
/// foreground or another came in front.
Never _stop(String why) {
  if (_out.isNotEmpty) {
    File(_out).writeAsStringSync(jsonEncode({'stopped': why}));
  }
  exit(3);
}

Future<void> _frames(int count) async {
  for (var n = 0; n < count; n++) {
    if (_oursInFront()) _stop('its window took the foreground');
    SchedulerBinding.instance.scheduleFrame();
    await SchedulerBinding.instance.endOfFrame;
  }
}

int get _now =>
    SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds;

/// What the frames that began within [span] took, in ms: how many, each
/// phase's mean, its 50th, 90th and 99th and its slowest, and how many took
/// longer than 16 ms in either.
Map<String, Object> _timesOf(List<FrameTiming> timings, (int, int) span) {
  double ms(Duration duration) => duration.inMicroseconds / 1000;
  int at(FrameTiming timing) =>
      timing.timestampInMicroseconds(FramePhase.vsyncStart);
  final builds = <double>[];
  final rasters = <double>[];
  for (final timing in timings) {
    final t = at(timing);
    if (t <= span.$1 || t > span.$2) continue;
    builds.add(ms(timing.buildDuration));
    rasters.add(ms(timing.rasterDuration));
  }
  Map<String, double> stats(List<double> values) {
    if (values.isEmpty) return const {};
    final sorted = [...values]..sort();
    double share(double at) => double.parse(
      sorted[((sorted.length - 1) * at).round()].toStringAsFixed(2),
    );
    return {
      'mean': double.parse(
        (values.reduce((a, b) => a + b) / values.length).toStringAsFixed(2),
      ),
      'p50': share(.5),
      'p90': share(.9),
      'p99': share(.99),
      'max': share(1),
    };
  }

  return {
    'frames': builds.length,
    'build': stats(builds),
    'raster': stats(rasters),
    'over16': [
      for (var n = 0; n < builds.length; n++)
        if (builds[n] > 16 || rasters[n] > 16) n,
    ].length,
  };
}

/// The value of [args]' `--<name>=`, or null.
String? _argument(List<String> args, String name) => args
    .where((arg) => arg.startsWith('--$name='))
    .map((arg) => arg.substring(name.length + 3))
    .firstOrNull;

Future<void> main(List<String> args) async {
  final fixturePath = _argument(args, 'fixture') ?? '';
  _out = _argument(args, 'out') ?? '';
  // The window in front as it starts, the owner's, which stays there to
  // its end.
  final front = _foreground();
  if (_ownerOf(front) == pid) _stop('its window was in front as it started');
  final pick = args.contains('--pick');
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final timings = <FrameTiming>[];
  binding.addTimingsCallback(timings.addAll);
  final fixture = readFixture(fixturePath);
  final backend = measuredBackend(fixture);
  final held = Held(backend, filesIn(fixture));
  // No WebView2 environment: the app's would take its data folder in the
  // owner's local app data (page_web.dart), and nothing here shows a page.
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      pageWebProvider.overrideWithValue(WebPageWeb(backend, windows: false)),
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
  final notes = await openMeasuredReview(
    container,
    pick: pick,
    frames: _frames,
    send: binding.handlePointerEvent,
  );
  await _frames(2);
  final from = _now;
  await scrollWhileLinesCome(
    held,
    frames: _frames,
    send: binding.handlePointerEvent,
  );
  final span = (from, _now);
  held.releaseAll();
  await _frames(30);
  if (_foreground() case final now when now != front) {
    _stop('the window in front changed, to one of process ${_ownerOf(now)}');
  }
  final report = jsonEncode({
    'pick': pick,
    'window': [
      for (final view in binding.platformDispatcher.views)
        '${view.physicalSize.width.round()}x'
            '${view.physicalSize.height.round()}@${view.devicePixelRatio}',
    ],
    'notes': notes,
    'scroll': _timesOf(timings, span),
    'maxRssMb': ProcessInfo.maxRss ~/ (1 << 20),
  });
  // Its report, then it waits to be stopped by its pid.
  File(_out).writeAsStringSync(report);
  await Completer<void>().future;
}
