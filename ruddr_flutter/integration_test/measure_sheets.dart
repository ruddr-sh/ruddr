// A178's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A131's and A133's were.
//
// On the phone, on the fake backend ([LongSheets]): the decisions page,
// its sheet holding P9 whole with a long thread, then its forty threads,
// then n4's long thread, each dragged by its grab and flung; the keyboard
// coming up on n4's box and going down, and on the chat's box. Each action
// is measured four times: its own frames, by the engine's FrameTimings of
// the frames it began while it ran; then what it rebuilt, laid out and
// painted, one pass
// each, by FlutterTimeline's collection with the framework's build, layout
// and paint profiling, whose frames are timed too, to tell how much the
// profiling slows them. Then A184's steps ([webFlow]): the page's own
// content dragged and flung with its sheet away, the keyboard on the page's
// box, and a long site the run serves itself at 127.0.0.1, dragged and
// flung, each measured the same four times. The page and the site tell the
// run's server that they loaded and how far their content moved, and a
// drag or a fling whose content didn't move, or a keyboard that didn't
// come up or go, fails the run, as a page that never loaded does. How each
// web view is drawn goes in the report, under `composition`. The phone's
// own touches reach the app too, as adb's do.
//
// Build it in profile mode with `-t integration_test/measure_sheets.dart`
// in a checkout whose Android build gives it an id of its own, launch it,
// and read its report in the lines that start `A178-MEASURE`. Each step's
// timed pass alone, the one Flutter's frames in the report are of, stands
// between a line `A184-HOST begin <n> <step>` and one `A184-HOST end <n>
// <step>`, each waiting for the host's word that it read Android's frame
// stats there, so they cover the same stretch (`measure_android.sh`), and
// `A184-HOST done` ends the run.
//
// Built with `--dart-define=MEASURE=page`, it runs A420's steps alone
// ([pageBehindSheetsFlow]): the page, with its pictures, dragged and
// flung behind no sheet, the new note's, a thread's and the list's, each
// at rest. Each step then takes a fifth pass, of the timeline the engine
// and the framework record, which tells what each thread spent its time
// on, under `timeline`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';

import '../test/support/page_fixtures.dart' show LongSheets;
import 'sheets_flow.dart';

/// The frames [summary] tells of, watchPerformance's: how many, their
/// build and raster times, and the five slowest, in ms.
Map<String, Object?> _framesOf(Map<String, dynamic> summary, double budget) {
  final builds = (summary['frame_build_times'] as List).cast<int>();
  final rasters = (summary['frame_rasterizer_times'] as List).cast<int>();
  final order = [for (var i = 0; i < builds.length; i++) i]
    ..sort(
      (a, b) => (rasters[b] > builds[b] ? rasters[b] : builds[b]).compareTo(
        rasters[a] > builds[a] ? rasters[a] : builds[a],
      ),
    );
  double ms(num us) => (us / 10).round() / 100;
  final over = [
    for (var i = 0; i < builds.length; i++)
      if (builds[i] / 1000 > budget || rasters[i] / 1000 > budget) i,
  ];
  return {
    'frames': summary['frame_count'],
    'build ms avg/p90/p99/worst': [
      summary['average_frame_build_time_millis'],
      summary['90th_percentile_frame_build_time_millis'],
      summary['99th_percentile_frame_build_time_millis'],
      summary['worst_frame_build_time_millis'],
    ],
    'raster ms avg/p90/p99/worst': [
      summary['average_frame_rasterizer_time_millis'],
      summary['90th_percentile_frame_rasterizer_time_millis'],
      summary['99th_percentile_frame_rasterizer_time_millis'],
      summary['worst_frame_rasterizer_time_millis'],
    ],
    'over budget': over.length,
    'worst five [build, raster]': [
      for (final i in order.take(5)) [ms(builds[i]), ms(rasters[i])],
    ],
    'gc new/old': [summary['new_gen_gc_count'], summary['old_gen_gc_count']],
  };
}

/// Runs [action] with the framework's [kind] of profiling on, and tells
/// how many frames it drew and, of what it profiled, the most often done,
/// by name: how many times, and how many times a frame.
Future<Map<String, Object?>> _traced(
  String kind,
  Future<void> Function() action,
) async {
  var frames = 0;
  var counting = true;
  void count(Duration _) {
    if (!counting) return;
    frames++;
    SchedulerBinding.instance.addPostFrameCallback(count);
  }

  SchedulerBinding.instance.addPostFrameCallback(count);
  debugProfileBuildsEnabled = kind == 'builds';
  debugProfileLayoutsEnabled = kind == 'layouts';
  debugProfilePaintsEnabled = kind == 'paints';
  FlutterTimeline.debugCollectionEnabled = true;
  try {
    await action();
  } finally {
    counting = false;
    debugProfileBuildsEnabled = false;
    debugProfileLayoutsEnabled = false;
    debugProfilePaintsEnabled = false;
  }
  final timings = FlutterTimeline.debugCollect();
  FlutterTimeline.debugCollectionEnabled = false;
  const phases = {
    'BUILD',
    'LAYOUT',
    'PAINT',
    'COMPOSITING',
    'FINALIZE TREE',
    'UPDATING COMPOSITING BITS',
    'SEMANTICS',
    'Animate',
  };
  final blocks = [
    for (final block in timings.aggregatedBlocks)
      if (!phases.contains(block.name)) block,
  ]..sort((a, b) => b.count.compareTo(a.count));
  return {
    'frames': frames,
    'phases': {
      for (final block in timings.aggregatedBlocks)
        if (phases.contains(block.name)) block.name: block.count,
    },
    'top': [
      for (final block in blocks.take(40))
        '${block.name} ${block.count} '
            '(${frames == 0 ? 0 : (block.count / frames).toStringAsFixed(1)}/f)',
    ],
  };
}

/// Which steps the run measures: A178's and A184's, or, as `page`,
/// A420's alone.
const _measures = String.fromEnvironment('MEASURE');

/// What each thread spent its time on in [timeline], the VM's, as the
/// engine's and the framework's events tell it: the five threads busiest,
/// each by its name, how long it was busy in all, as its outermost events
/// cover it, and its fifteen events that took longest in all, each with how
/// many times it ran, how long in all, its own and what it ran within it,
/// and its longest once, in ms.
Map<String, Object?> _spentOf(Map<String, dynamic> timeline) {
  final events = [
    for (final event in (timeline['traceEvents'] as List? ?? const []))
      if (event is Map) event,
  ];
  final names = <int, String>{
    for (final event in events)
      if (event['ph'] == 'M' &&
          event['name'] == 'thread_name' &&
          event['tid'] is int)
        event['tid'] as int: '${(event['args'] as Map?)?['name']}',
  };
  // Each event's span on its thread, its begin and end paired.
  final spans = <int, List<({String name, int from, int to})>>{};
  final open = <int, List<Map<dynamic, dynamic>>>{};
  int at(Object? us) => us is num ? us.toInt() : 0;
  for (final event in events) {
    final tid = event['tid'];
    if (tid is! int) continue;
    switch (event['ph']) {
      case 'X':
        final from = at(event['ts']);
        (spans[tid] ??= []).add((
          name: '${event['name']}',
          from: from,
          to: from + at(event['dur']),
        ));
      case 'B':
        (open[tid] ??= []).add(event);
      case 'E':
        final began = open[tid];
        if (began == null || began.isEmpty) continue;
        final begin = began.removeLast();
        (spans[tid] ??= []).add((
          name: '${begin['name']}',
          from: at(begin['ts']),
          to: at(event['ts']),
        ));
    }
  }
  double ms(int us) => (us / 10).round() / 100;
  final threads = <({String name, int busy, List<Object> top})>[];
  for (final MapEntry(key: tid, value: own) in spans.entries) {
    own.sort((a, b) => a.from.compareTo(b.from));
    // How long it was busy: its spans merged, as its outermost cover it.
    var busy = 0;
    int? from;
    var to = 0;
    for (final span in own) {
      if (from == null || span.from > to) {
        if (from != null) busy += to - from;
        from = span.from;
        to = span.to;
      } else if (span.to > to) {
        to = span.to;
      }
    }
    if (from != null) busy += to - from;
    final byName = <String, ({int count, int us, int longest})>{};
    for (final span in own) {
      final was = byName[span.name];
      final took = span.to - span.from;
      byName[span.name] = (
        count: (was?.count ?? 0) + 1,
        us: (was?.us ?? 0) + took,
        longest: math.max(was?.longest ?? 0, took),
      );
    }
    final top = byName.entries.toList()
      ..sort((a, b) => b.value.us.compareTo(a.value.us));
    threads.add((
      name: names[tid] ?? 'thread $tid',
      busy: busy,
      top: [
        for (final MapEntry(:key, :value) in top.take(15))
          '$key ${value.count}x ${ms(value.us)} ms, '
              'longest ${ms(value.longest)}',
      ],
    ));
  }
  threads.sort((a, b) => b.busy.compareTo(a.busy));
  return {
    for (final thread in threads.take(5))
      thread.name: {'busy ms': ms(thread.busy), 'top': thread.top},
  };
}

/// The device's run: each action's frames by their timings, between the
/// host's reads ([_timed]), then a pass each of what it builds, lays out
/// and paints, by watchPerformance.
class _DeviceSteps implements Steps {
  _DeviceSteps(this.binding, this.report, this.budget, this.host);

  final IntegrationTestWidgetsFlutterBinding binding;
  final Map<String, Object?> report;
  final double budget;
  final _Host host;

  /// How many steps were measured.
  var _count = 0;

  @override
  Future<void> frame() => SchedulerBinding.instance.endOfFrame;

  @override
  Future<void> wait(Duration duration) => Future<void>.delayed(duration);

  /// [action]'s frames alone, its timed pass, between the host's reads
  /// of the device (`A184-HOST begin|end`, [_Host.asks]), which wait for
  /// nothing else: the frames the engine began while it ran, by their
  /// numbers ([FrameData.frameNumber], [FrameTiming.frameNumber]), never
  /// one before it or after, as their timings tell them. Those come in
  /// batches, so it draws a frame at a time after the host's read until
  /// its last frame's came. An action that fails fails the run, never
  /// run again.
  Future<Map<String, Object?>> _timed(
    int step,
    String name,
    Future<void> Function() action,
    Map<String, Object?> entry,
  ) async {
    final timings = <FrameTiming>[];
    binding.addTimingsCallback(timings.addAll);
    try {
      final reads = entry['host'] = [await host.asks('begin $step $name')];
      final first = binding.platformDispatcher.frameData.frameNumber;
      late final int last;
      try {
        await action();
      } finally {
        last = binding.platformDispatcher.frameData.frameNumber;
        reads.add(await host.asks('end $step $name'));
      }
      final until = DateTime.now().add(const Duration(seconds: 5));
      while (!timings.any((timing) => timing.frameNumber >= last) &&
          DateTime.now().isBefore(until)) {
        SchedulerBinding.instance.scheduleFrame();
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      final own = [
        for (final timing in timings)
          if (timing.frameNumber > first && timing.frameNumber <= last) timing,
      ];
      return {
        if (own.isEmpty)
          'frames': 0
        else
          ..._framesOf(FrameTimingSummarizer(own).summary, budget),
        'frame numbers': [first + 1, last],
      };
    } finally {
      binding.removeTimingsCallback(timings.addAll);
    }
  }

  @override
  Future<void> measure(
    String name,
    Future<void> Function() action, {
    Future<void> Function()? reset,
  }) async {
    final entry = <String, Object?>{};
    report[name] = entry;
    final step = ++_count;
    entry['host step'] = step;
    entry['timed'] = await _timed(step, name, action, entry);
    for (final kind in ['builds', 'layouts', 'paints']) {
      await reset?.call();
      final key = '$name, $kind';
      late Map<String, Object?> traced;
      final failed = ActionFailure();
      try {
        await binding.watchPerformance(() async {
          traced = await _traced(kind, failed.keeping(action));
        }, reportKey: key);
        failed.rethrowIt();
        traced['timed'] = _framesOf(
          binding.reportData![key] as Map<String, dynamic>,
          budget,
        );
      } on Object catch (error) {
        if (failed.it != null) rethrow;
        traced = await _traced(kind, action);
        traced['watchPerformance failed'] = '$error';
      }
      entry[kind] = traced;
    }
    // What each thread spent the action's frames on, A420's run alone.
    if (_measures == 'page') {
      await reset?.call();
      final failed = ActionFailure();
      Map<String, dynamic>? timeline;
      try {
        timeline = (await binding.traceTimeline(
          failed.keeping(action),
          streams: const ['Dart', 'Embedder', 'GC'],
        )).toJson();
      } on Object catch (error) {
        entry['timeline'] = 'failed: $error';
      }
      failed.rethrowIt();
      if (timeline != null) entry['timeline'] = _spentOf(timeline);
    }
    _say({'step': name});
  }
}

/// The host that reads Android's frame stats around each step's timed
/// pass (`measure_android.sh`): it follows the log's lines that start
/// `A184-HOST`, and says it read the device for each by a request to the
/// run's server, `/host?read=<n>-begin`, through adb's forward of its port,
/// which its line `A184-HOST port <port>` tells it, said before each ask
/// until the host's first word.
class _Host {
  _Host(this.port);

  final int port;
  final _reads = <String, Completer<void>>{};
  var _heard = false;

  /// Takes the host's word that it read the device for [read].
  void heard(Uri told) {
    if (told.queryParameters['read'] case final read?) {
      _heard = true;
      (_reads[read] ??= Completer<void>()).complete();
    }
  }

  /// Says [line] to the host, its port first while it never answered.
  void _ask(String line) {
    if (!_heard) _say('port $port');
    _say(line);
  }

  /// Whether no host follows the run: none answered its first ask.
  var _none = false;

  /// Asks the host to read the device for [line], `begin <n> <step>` or
  /// `end <n> <step>`, and waits for its word, saying it again every 5 s,
  /// as logcat can lose a line or hold it a while (A184's emulator run held
  /// one 30 s): for at most 30 s while the host never answered, none
  /// following the run then, and 120 s once it has. None goes on, and says
  /// so; with no host, it asks no more.
  Future<String> asks(String line) async {
    final [what, step, ...] = line.split(' ');
    if (_none) return '$what not read, no host';
    final read = _reads['$step-$what'] ??= Completer<void>();
    final asked = DateTime.now();
    _ask(line);
    final again = Timer.periodic(const Duration(seconds: 5), (_) => _ask(line));
    try {
      await read.future.timeout(Duration(seconds: _heard ? 120 : 30));
      return '$what read in ${DateTime.now().difference(asked).inMilliseconds} ms';
    } on TimeoutException {
      _none = !_heard;
      return '$what never read';
    } finally {
      again.cancel();
    }
  }

  static void _say(String line) {
    // ignore: avoid_print
    print('A184-HOST $line');
  }
}

/// Prints [report] in lines of at most 700 characters, each starting
/// `A178-MEASURE <n>`, for logcat.
void _say(Map<String, Object?> report) {
  final text = jsonEncode(report);
  final id = DateTime.now().millisecondsSinceEpoch;
  for (var at = 0; at < text.length; at += 700) {
    final end = at + 700 < text.length ? at + 700 : text.length;
    // ignore: avoid_print
    print('A178-MEASURE $id ${at ~/ 700} ${text.substring(at, end)}');
  }
  // ignore: avoid_print
  print('A178-MEASURE $id end');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  // The phone's own touches, and adb's, reach the app, which the binding
  // would drop.
  binding.shouldPropagateDevicePointerEvents = true;

  testWidgets('A178 measure', (tester) async {
    final display = binding.platformDispatcher.displays.first;
    final budget = 1000 / display.refreshRate;
    final report = <String, Object?>{
      'refreshRate': display.refreshRate,
      'budgetMs': budget,
      'window': [
        for (final view in binding.platformDispatcher.views)
          '${view.physicalSize.width.round()}x'
              '${view.physicalSize.height.round()}@${view.devicePixelRatio}',
      ],
    };
    // The site's long page, served at 127.0.0.1, and what it and the page
    // tell of themselves.
    final told = WebTold();
    final site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final host = _Host(site.port);
      site.listen((request) async {
        told.heard(request.uri);
        host.heard(request.uri);
        if (request.uri.path == '/long.html') {
          request.response.headers.contentType = ContentType.html;
          request.response.add(utf8.encode(LongSheets.site));
        }
        await request.response.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(
              LongSheets.backend(
                tellsTo: site.port,
                pictures: _measures == 'page',
              ),
            ),
          ],
          child: const RuddrApp(),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      final steps = _DeviceSteps(binding, report, budget, host);
      if (_measures == 'page') {
        await pageBehindSheetsFlow(tester, steps, told);
      } else {
        await sheetsFlow(tester, steps);
        await webFlow(
          tester,
          steps,
          Uri.parse('http://127.0.0.1:${site.port}/long.html'),
          told,
        );
      }
    } on Object catch (error, stack) {
      final text = '$error\n$stack';
      report['failed'] = text.substring(0, text.length.clamp(0, 1500));
    } finally {
      report['composition'] = told.drawn;
      await site.close(force: true);
    }
    _say(report);
    // The host exits 1 for a run that failed.
    if (report['failed'] != null) _Host._say('failed');
    _Host._say('done');
  }, timeout: Timeout.none);
}
