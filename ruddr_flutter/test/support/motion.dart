import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A moment inside any transition: half the shortest of motion.md's durations.
final midMotion = Motion.full.short ~/ 2;

/// motion.md's limit: every transition has ended this long after it started.
const motionLimit = Duration(milliseconds: 300);

/// Pumps frames [midMotion] apart for as long as anything moves, then the
/// frames that follow with nothing moving, and returns how long it moved.
/// Those last frames don't count: a scroll view takes one to report its new
/// size. A loop that never ends stops counting after ten seconds.
Future<Duration> settle(WidgetTester tester) async {
  const loop = Duration(seconds: 10);
  var moved = Duration.zero;
  while (tester.hasRunningAnimations && moved < loop) {
    await tester.pump(midMotion);
    moved += midMotion;
  }
  if (moved < loop) await tester.pumpAndSettle();
  return moved;
}

/// What the clips around what [finder] finds leave of it to draw, on the
/// screen, as a fold cuts what it holds: everywhere when nothing cuts it.
Rect uncutOf(WidgetTester tester, Finder finder) {
  var uncut = Rect.largest;
  RenderObject child = tester.renderObject(finder);
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      uncut = uncut.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
  }
  return uncut;
}

/// How many frames the app asks for while [time] passes, looking every
/// millisecond and drawing each frame as it is asked: one a step while a
/// working avatar moves (avatars.md, *Light on the GPU*), none while nothing
/// moves, and one every millisecond for what moves at every frame.
Future<int> framesAskedOver(WidgetTester tester, Duration time) async {
  const look = Duration(milliseconds: 1);
  var asked = 0;
  for (var passed = Duration.zero; passed < time; passed += look) {
    await tester.binding.delayed(look);
    if (tester.binding.hasScheduledFrame) {
      asked++;
      await tester.pump();
    }
  }
  return asked;
}

/// How opaque what [finder] finds is drawn, through every fade around it.
double opacityOf(WidgetTester tester, Finder finder) {
  final element = tester.element(finder);
  var opacity = 1.0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is FadeTransition) opacity *= widget.opacity.value;
    return true;
  });
  return opacity;
}
