import 'dart:ui' show FrameTiming, TimingsCallback;

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';
import 'package:ruddr_flutter/src/shell/scroll_frames.dart';

/// The engine's frames that scroll something, which it numbers as the app asks
/// of each, the first of them 1, and whose times it tells: the engine numbers
/// and times none that a test draws.
class FakeFrames implements DrawnFrames {
  final _heard = <TimingsCallback>[];
  Duration? _at;
  var _scrolled = 0;

  @override
  int get now {
    final at = SchedulerBinding.instance.currentFrameTimeStamp;
    if (at != _at) _scrolled++;
    _at = at;
    return _scrolled;
  }

  /// Whether the app hears what each frame takes.
  bool get heard => _heard.isNotEmpty;

  @override
  void hear(TimingsCallback heard) => _heard.add(heard);

  @override
  void leave(TimingsCallback heard) => _heard.remove(heard);

  /// Tells what the frames so far took, as the engine does within a second of
  /// the last: [frameOf] each, but those of [taken], by their numbers. One
  /// numbered past them scrolled nothing.
  void tell([List<FrameTiming> taken = const []]) {
    final own = {
      for (var n = 1; n <= _scrolled; n++) n: frameOf(n),
      for (final timing in taken) timing.frameNumber: timing,
    };
    for (final heard in [..._heard]) {
      heard([...own.values]);
    }
  }
}

/// Draws [count] frames, 16 ms apart.
Future<void> drawFrames(WidgetTester tester, [int count = 1]) async {
  for (var n = 0; n < count; n++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// What frame [number] took, in milliseconds: the app [held] before its build,
/// then its [build] and its [raster].
FrameTiming frameOf(int number, {int held = 0, int build = 4, int raster = 4}) {
  final tick = number * 16000;
  final buildStart = tick + held * 1000;
  final buildFinish = buildStart + build * 1000;
  final rasterFinish = buildFinish + raster * 1000;
  return FrameTiming(
    vsyncStart: tick,
    buildStart: buildStart,
    buildFinish: buildFinish,
    rasterStart: buildFinish,
    rasterFinish: rasterFinish,
    rasterFinishWallTime: rasterFinish,
    frameNumber: number,
  );
}

/// Has the test's screen draw [rate] times a second, until the test ends.
void setRefreshRate(WidgetTester tester, double rate) {
  tester.view.display.refreshRate = rate;
  addTearDown(tester.view.display.resetRefreshRate);
}

/// Drags what [finder] finds [by] a frame with a finger, over [frames] of
/// them, and leaves it there. The frame before them, which takes the finger
/// past the touch slop, moves nothing.
Future<TestGesture> dragAndHold(
  WidgetTester tester,
  Finder finder, {
  required int frames,
  required double by,
}) async {
  final finger = await tester.startGesture(tester.getCenter(finder));
  await finger.moveBy(Offset(0, 40 * by.sign));
  await drawFrames(tester);
  for (var n = 0; n < frames; n++) {
    await finger.moveBy(Offset(0, by));
    await drawFrames(tester);
  }
  return finger;
}

/// Drags it so, and lets go once it stands.
Future<void> dragOver(
  WidgetTester tester,
  Finder finder, {
  required int frames,
  required double by,
}) async {
  final finger = await dragAndHold(tester, finder, frames: frames, by: by);
  await finger.up();
  await drawFrames(tester);
}

/// Lets the minute pass after which the server is told of your scrolls.
Future<void> letAMinutePass(WidgetTester tester) async {
  await tester.pump(ScrollFrames.tellsEvery);
  await tester.pump();
}

/// Each scroll [backend] was told of, in order: the view, where a sheet stood
/// by it, its frames and how many were late.
List<({ScrolledView view, SheetOver? sheet, int frames, int late})> scrollsTold(
  FakeBackend backend,
) => [
  for (final (:stretches, version: _) in backend.scrolled)
    for (final ScrollStretch(:view, :sheet, :frames, :late) in stretches)
      (view: view, sheet: sheet, frames: frames, late: late),
];
