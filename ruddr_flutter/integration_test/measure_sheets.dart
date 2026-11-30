// A178's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A131's and A133's were.
//
// On the phone, on the fake backend ([LongSheets]): the decisions page,
// its sheet holding P9 whole with a long thread, then its forty threads,
// then n4's long thread, each dragged by its grab and flung; the keyboard
// coming up on n4's box and going down, and on the chat's box. Each action
// is measured four times: its frames, by integration_test's
// watchPerformance; then what it rebuilt, laid out and painted, one pass
// each, by FlutterTimeline's collection with the framework's build, layout
// and paint profiling, whose frames are timed too, to tell how much the
// profiling slows them.
//
// Build it in profile mode with `-t integration_test/measure_sheets.dart`
// in a checkout whose Android build gives it an id of its own, launch it,
// and read its report in the lines that start `A178-MEASURE`.
import 'dart:convert';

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

/// The device's run: each action's frames by watchPerformance, then a pass
/// each of what it builds, lays out and paints.
class _DeviceSteps implements Steps {
  _DeviceSteps(this.binding, this.report, this.budget);

  final IntegrationTestWidgetsFlutterBinding binding;
  final Map<String, Object?> report;
  final double budget;

  @override
  Future<void> frame() => SchedulerBinding.instance.endOfFrame;

  @override
  Future<void> wait(Duration duration) => Future<void>.delayed(duration);

  @override
  Future<void> measure(
    String name,
    Future<void> Function() action, {
    Future<void> Function()? reset,
  }) async {
    final entry = <String, Object?>{};
    report[name] = entry;
    try {
      await binding.watchPerformance(action, reportKey: name);
      entry['timed'] = _framesOf(
        binding.reportData![name] as Map<String, dynamic>,
        budget,
      );
    } on Object catch (error) {
      // Without the VM's service, its own FrameTimings.
      final timings = <FrameTiming>[];
      binding.addTimingsCallback(timings.addAll);
      await action();
      await Future<void>.delayed(const Duration(seconds: 2));
      binding.removeTimingsCallback(timings.addAll);
      entry['timed'] = _framesOf(
        FrameTimingSummarizer(timings).summary,
        budget,
      );
      entry['watchPerformance failed'] = '$error';
    }
    for (final kind in ['builds', 'layouts', 'paints']) {
      await reset?.call();
      final key = '$name, $kind';
      late Map<String, Object?> traced;
      try {
        await binding.watchPerformance(() async {
          traced = await _traced(kind, action);
        }, reportKey: key);
        traced['timed'] = _framesOf(
          binding.reportData![key] as Map<String, dynamic>,
          budget,
        );
      } on Object catch (error) {
        traced = await _traced(kind, action);
        traced['watchPerformance failed'] = '$error';
      }
      entry[kind] = traced;
    }
    _say({'step': name});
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(LongSheets.backend())],
        child: const RuddrApp(),
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    try {
      await sheetsFlow(tester, _DeviceSteps(binding, report, budget));
    } on Object catch (error, stack) {
      report['failed'] = '$error\n$stack'.substring(0, 1500);
    }
    _say(report);
  }, timeout: Timeout.none);
}
