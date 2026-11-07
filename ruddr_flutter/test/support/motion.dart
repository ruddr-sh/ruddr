import 'package:command_flutter/src/theme/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A moment inside any transition: half the shortest of motion.md's durations.
final midMotion = Motion.full.short ~/ 2;

/// motion.md's limit: every transition has ended this long after it started.
const motionLimit = Duration(milliseconds: 300);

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
