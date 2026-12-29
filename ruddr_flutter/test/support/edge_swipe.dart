import 'package:flutter_test/flutter_test.dart';

import 'motion.dart';

// A finger's swipe from the phone's left edge, as an iPhone goes back (A560),
// mechanics only: each test says where it starts and how far it goes.

/// The width of the phone's screen, in the window's points.
double screenWidth(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// Puts a finger down [from] points in from the screen's left edge, halfway
/// down it, and takes it past the touch's slop toward the right, where a
/// swipe starts.
Future<TestGesture> takeEdge(
  WidgetTester tester, {
  required double from,
}) async {
  final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  final finger = await tester.startGesture(Offset(from, height / 2));
  await finger.moveBy(const Offset(20, 0));
  await tester.pump();
  return finger;
}

/// Puts a finger down [from] points in from the screen's left edge and takes
/// it [across] of the screen's width toward the right, slowly, holding it
/// there.
Future<TestGesture> holdFromEdge(
  WidgetTester tester, {
  required double from,
  required double across,
}) async {
  final finger = await takeEdge(tester, from: from);
  for (var step = 1; step <= 4; step++) {
    await finger.moveBy(Offset(screenWidth(tester) * across / 4, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return finger;
}

/// Flicks a finger [by] points across from [from] points in from the
/// screen's left edge, at [speed] points a second, and lets go.
Future<void> flickFromEdge(
  WidgetTester tester, {
  required double from,
  required double by,
  required double speed,
}) => tester.flingFrom(
  Offset(from, tester.view.physicalSize.height / 2),
  Offset(by, 0),
  speed,
);

/// How far in from the screen's left edge what [finder] finds stands, in the
/// screen's widths; null once it's gone or out of sight.
double? acrossOf(WidgetTester tester, Finder finder) =>
    finder.evaluate().isEmpty
    ? null
    : tester.getTopLeft(finder).dx / screenWidth(tester);

/// How much of the screen what [finder] finds still takes, from 1 in its
/// place to 0 off the screen, at each frame until all it moves rests; null
/// once it's gone.
Future<List<double?>> leavesEachFrame(WidgetTester tester, Finder finder) =>
    eachFrame(tester, motionLimit * 1.2, () {
      final across = acrossOf(tester, finder);
      return across == null ? null : 1 - across;
    });
