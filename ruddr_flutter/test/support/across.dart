import 'package:flutter_test/flutter_test.dart';

/// How [finder] stands across the screen: in its middle, with room on both
/// sides, from side to side, with the same narrow margin at each, or aside.
String acrossOf(WidgetTester tester, Finder finder) {
  final screen = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final at = tester.getRect(finder);
  final (left, right) = (at.left, screen - at.right);
  if ((left - right).abs() > 2) return 'aside';
  return left > screen / 10 ? 'in the middle' : 'from side to side';
}

/// Whether [one] and [other] start and end at the same places across the
/// screen, to the pixel they're drawn on.
bool inLine(WidgetTester tester, Finder one, Finder other) {
  final (a, b) = (tester.getRect(one), tester.getRect(other));
  return (a.left - b.left).abs() <= 1 && (a.right - b.right).abs() <= 1;
}
