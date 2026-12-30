import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

// The lines between the rail or the side panel and the chat, as a drag and
// a double click take them. Each press on a line lets the frames after it
// come once a double click's least time between its clicks has gone by, as
// a double click on the line waits that long.

/// Where the rail is drawn.
Rect railOf(WidgetTester tester) => tester.getRect(find.byType(Rail));

/// Where the chat area is drawn.
Rect chatOf(WidgetTester tester) => tester.getRect(find.byType(ChatArea));

/// Where the line between the rail and the chat is, halfway down the
/// window's body.
Offset railLineOf(WidgetTester tester) => Offset(
  railOf(tester).right,
  tester.getRect(find.byType(WindowBody)).center.dy,
);

/// The side panel, and Threads' lane beside it on a wide window (threads.md,
/// *A lane on a wide window*).
final sidePanel = find.byWidgetPredicate(
  (widget) => widget is SidePanelView && !widget.lane,
);
final threadsLane = find.byWidgetPredicate(
  (widget) => widget is SidePanelView && widget.lane,
);

/// Where the line between the chat and the side panel is, halfway down the
/// window's body.
Offset panelLineOf(WidgetTester tester) => _lineOf(tester, sidePanel);

/// Where the line between the chat and Threads' lane is, as high.
Offset laneLineOf(WidgetTester tester) => _lineOf(tester, threadsLane);

Offset _lineOf(WidgetTester tester, Finder side) => Offset(
  tester.getRect(side).left,
  tester.getRect(find.byType(WindowBody)).center.dy,
);

/// How wide the panel is drawn for what needs room, a page or a review, in a
/// window [points] wide in the app's own.
double drawnWideIn(double points) => SideWidths.drawnWide(
  rail: SideWidths.drawnRail,
  room: (pixels: points, points: points),
);

/// Leaves the panel [width] wide for a page, a review and whatever else needs
/// room, as a drag of its line does.
void leaveWide(WidgetTester tester, double width) => ProviderScope.containerOf(
  tester.element(find.byType(WindowBody)),
).read(sideWidthsProvider.notifier).leavePanel(PanelSize.wide, width);

/// Presses the mouse at [at] and moves it [by] across, holding it, and lets
/// the frames after it come; the test lets it go.
Future<TestGesture> pressAndMove(
  WidgetTester tester,
  Offset at,
  double by,
) async {
  final mouse = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.moveBy(Offset(by, 0));
  await tester.pump(kDoubleTapMinTime);
  return mouse;
}

/// Drags the mouse from [at] [by] across, lets it go, and lets the frames
/// after it come.
Future<void> dragMouse(WidgetTester tester, Offset at, double by) async {
  final mouse = await pressAndMove(tester, at, by);
  await mouse.up();
  await tester.pump();
}

/// Double-clicks the mouse at [at], each click moving it [moving] across
/// before it lets go, and lets the frame after it come.
Future<void> doubleClickAt(
  WidgetTester tester,
  Offset at, {
  double moving = 0,
}) async {
  for (var click = 0; click < 2; click++) {
    final mouse = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
    if (moving != 0) await mouse.moveBy(Offset(moving, 0));
    await mouse.up();
    await tester.pump(kDoubleTapMinTime);
  }
}

/// Brings the mouse to rest at [at] until the test ends, and lets a frame
/// show what it is over.
Future<void> restMouse(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: at);
  await tester.pump();
}

/// The cursor the mouse shows, as the tests' mice are one device.
MouseCursor? get mouseCursor =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
