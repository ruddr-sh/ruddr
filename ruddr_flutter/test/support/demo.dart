import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, ViewReading;

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;

// The demo as its tests walk it (A651; phone.md, *A demo*).

/// Starts the app on the desktop on the demo's backend, its world made [at]
/// that time, and lets its first lists come. Chats at work move for as long
/// as they work, so nothing here waits for the window to come to rest.
Future<DemoBackend> showDemoOnDesktop(
  WidgetTester tester, {
  required DateTime at,
}) async {
  setDesktopDrawingSize(tester);
  final clock = drawingClock(at);
  final backend = DemoBackend(clock: clock);
  await pumpApp(tester, backend: backend, clock: clock, frame: FakeFrame());
  await readDecisions(tester);
  return backend;
}

/// What is wrong with what [place] shows five seconds from now: `waits`,
/// where it still reads something, or `blank`, where nothing is written
/// under its head, [head] tall, else its top fifth; null for neither.
Future<String?> wrongWith(
  WidgetTester tester,
  Finder place, {
  double? head,
}) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pump();
  final waits = tester.widgetList<OnItsWayFace>(
    find
        .descendant(of: place, matching: find.byType(OnItsWayFace))
        .hitTestable(),
  );
  if (waits.any((face) => face.wait is ViewReading)) return 'waits';
  final room = tester.getRect(place);
  final from = head == null
      ? room.top + room.height / 5
      : tester.renderObject<RenderBox>(place).localToGlobal(Offset(0, head)).dy;
  final written = find
      .descendant(of: place, matching: find.byType(RichText))
      .hitTestable();
  final under = written.evaluate().any((element) {
    final box = element.renderObject! as RenderBox;
    final foot = box.localToGlobal(box.size.bottomRight(Offset.zero));
    return box.size.width > 0 && foot.dy > from;
  });
  return under ? null : 'blank';
}
