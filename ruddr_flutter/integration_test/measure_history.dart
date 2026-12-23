// A430's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A131's and A184's are.
//
// On the fake backend, Search's history in S598's shape, its counts only,
// every word made up: thirty turns of 1,331 steps between your question and
// its answer, the six pieces above its turn in its model. From its foot, ten
// screens scrolled up, each in a quarter of a second, each page of history
// taking 200 ms to come. With `--dart-define=MEASURE_PIECES=12`, pages come
// by pieces, twelve a page, as a server since S598 cuts them; without it,
// fifty items a page, as a server before it sends them. It reports the
// frames of the scroll, by the engine's FrameTimings: how many, their
// average and longest build and raster, and how many went past 16 ms, with
// the pages it read and the oldest turn it reached, in lines that start
// `A430-MEASURE`.
//
// Run it with `flutter test integration_test/measure_history.dart -d
// flutter-tester`, or on an emulator in profile mode, named by its serial,
// as `-d emulator-5554`.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../test/support/app.dart';
import '../test/support/fixtures.dart';
import '../test/support/steps_history.dart';

/// How many pieces a page holds; none for pages of fifty items.
const _pieces = int.fromEnvironment('MEASURE_PIECES');

/// [timings]' frames: how many, their builds' and rasters' average and
/// longest, in ms, and how many went past a 60 Hz frame's 16 ms in either.
Map<String, Object> _framesOf(List<FrameTiming> timings) {
  double ms(Duration time) => time.inMicroseconds / 1000;
  double average(Iterable<double> all) =>
      all.isEmpty ? 0 : all.reduce((a, b) => a + b) / all.length;
  double round(double ms) => (ms * 100).round() / 100;
  final builds = [for (final frame in timings) ms(frame.buildDuration)];
  final rasters = [for (final frame in timings) ms(frame.rasterDuration)];
  return {
    'frames': timings.length,
    'build ms avg/longest': [
      round(average(builds)),
      round(builds.fold(0.0, math.max)),
    ],
    'raster ms avg/longest': [
      round(average(rasters)),
      round(rasters.fold(0.0, math.max)),
    ],
    'past 16 ms': [
      for (var at = 0; at < timings.length; at++)
        if (builds[at] > 16 || rasters[at] > 16) at,
    ].length,
  };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Every frame the app asks for is drawn, as on a device.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('A430-MEASURE: ten screens up a chat in S598\'s shape', (
    tester,
  ) async {
    final search = ChatState.search.id;
    final backend =
        FakeBackend(chats: ChatState.atRest, threads: {search: stepsTurns(30)})
          ..historyPieces = _pieces == 0 ? null : _pieces
          ..historyTakes = const Duration(milliseconds: 200);
    fillAboveTurn(backend, search, pieces: 6);
    await pumpApp(tester, backend: backend);
    await showChat(tester, search);
    await tester.pump(const Duration(seconds: 1));

    final timings = <FrameTiming>[];
    SchedulerBinding.instance.addTimingsCallback(timings.addAll);
    final scroll = threadScrollIn(tester);
    final oldest = <int?>[];
    for (var screen = 0; screen < 10; screen++) {
      await scroll.animateTo(
        math.min(
          scroll.pixels + scroll.viewportDimension,
          scroll.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 250),
        curve: Curves.linear,
      );
      await tester.pump();
      final turns = turnsInSight(tester);
      oldest.add(turns.isEmpty ? null : turns.reduce(math.min));
    }
    // The last frames' timings come after them.
    await tester.pump(const Duration(milliseconds: 500));
    SchedulerBinding.instance.removeTimingsCallback(timings.addAll);

    final report = jsonEncode({
      'pages': _pieces == 0 ? 'fifty items' : '$_pieces pieces',
      'binding': binding.runtimeType.toString(),
      'scroll': _framesOf(timings),
      'pages read': backend.historyAsked[search]?.length ?? 0,
      'oldest turn in sight, a screen at a time': oldest,
    });
    // ignore: avoid_print
    print('A430-MEASURE $report');
  });
}
