import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A pull on a phone's sheet as a finger makes it, in small moves a frame
// apart, and what it moves: the sheet, and the lines of what it holds.

/// Puts a finger on what [finder] finds and moves it 20 px [up] or down,
/// past the touch slop, from where the pull counts, and holds it there.
Future<TestGesture> takeHold(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  final pull = await tester.startGesture(tester.getCenter(finder));
  await pull.moveBy(Offset(0, up ? -20 : 20));
  await tester.pump();
  return pull;
}

/// Moves [pull] on by [by], down when more than zero, 8 px a frame, and
/// holds it there.
Future<void> moveOn(WidgetTester tester, TestGesture pull, double by) async {
  final frames = (by.abs() / 8).ceil();
  for (var frame = 0; frame < frames; frame++) {
    await pull.moveBy(Offset(0, by / frames));
    await tester.pump();
  }
}

/// Flings what [finder] finds down: 20 px, past the touch slop, and [by] more,
/// 10 px at a time and 8 ms apart, and lets it go at that speed.
Future<void> flingDown(
  WidgetTester tester,
  Finder finder, {
  required int by,
}) async {
  const apart = Duration(milliseconds: 8);
  final pull = await tester.startGesture(tester.getCenter(finder));
  final moves = 2 + by ~/ 10;
  for (var move = 1; move <= moves; move++) {
    await pull.moveBy(const Offset(0, 10), timeStamp: apart * move);
    await tester.pump(apart);
  }
  await pull.up(timeStamp: apart * moves);
}

/// How far down the screen a sheet's top stands, and a line of what it
/// holds.
typedef SheetStands = ({double sheet, double line});

/// Where [sheet]'s top stands now, and [line]'s, which the sheet's foot or
/// its head can hide.
SheetStands standsOf(WidgetTester tester, Finder sheet, Finder line) => (
  sheet: tester.getRect(sheet).top,
  line: tester.getRect(find.descendant(of: sheet, matching: line)).top,
);

/// How far down the sheet and the line went from [from] to [to], up when
/// less than zero, to a tenth of a pixel.
SheetStands wentDown(SheetStands from, SheetStands to) =>
    (sheet: _tenth(to.sheet - from.sheet), line: _tenth(to.line - from.line));

double _tenth(double pixels) => (pixels * 10).roundToDouble() / 10;

/// What [sheet] holds, as it is scrolled: the scroll its lines stand in,
/// rather than one of a line's own, as a code block's.
ScrollPosition scrollIn(WidgetTester tester, Finder sheet) => tester
    .state<ScrollableState>(
      find.descendant(of: sheet, matching: find.byType(Scrollable)).first,
    )
    .position;

/// Scrolls what [sheet] holds [share] of the way from its top, at 0, to its
/// foot, at 1.
Future<void> scrollTo(WidgetTester tester, Finder sheet, double share) async {
  final scroll = scrollIn(tester, sheet);
  scroll.jumpTo(scroll.maxScrollExtent * share);
  await tester.pump();
}
