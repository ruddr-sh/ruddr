import 'package:command_flutter/src/theme/motion.dart';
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
