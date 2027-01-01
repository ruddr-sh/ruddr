import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';

import '../support/system_window.dart';

// The window as ✕ closes it (A546), on Windows and on Linux, whose runners do
// it as the system asks: hidden, where Ruddr goes on without it, or ending it.

/// The desktops where Ruddr can go on by the clock: a Mac keeps its own way.
final byTheClock = TargetPlatformVariant({
  TargetPlatform.windows,
  TargetPlatform.linux,
});

/// Starts Ruddr closed, in the place of one that was, its window [window]'s,
/// where [places] has it left.
Future<DesktopFrame> startClosed(
  WidgetTester tester,
  SystemWindow window,
  KeptPlaces places,
) async {
  window.answers(tester);
  addTearDown(tester.view.reset);
  final frame = await DesktopFrame.start(places: places);
  addTearDown(frame.dispose);
  await tester.pumpWidget(const SizedBox());
  await frame.startClosed();
  await tester.pump(const Duration(seconds: 1));
  return frame;
}

void main() {
  group('Given a window Ruddr goes on without, open and in front,', () {
    late SystemWindow window;
    late KeptPlaces places;
    late DesktopFrame frame;

    Future<void> open(WidgetTester tester) async {
      window = SystemWindow();
      places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800)),
      );
      frame = await openWindow(tester, window, places);
      frame.goesOn = true;
      await tester.pump();
    }

    testWidgets('when ✕ closes it, '
        'then it is hidden, and Ruddr runs on.', (tester) async {
      await open(tester);

      frame.close();
      await tester.pump();

      expect(
        (hidden: window.hidden, ended: window.ended),
        (hidden: true, ended: false),
      );
      expect(
        (closed: frame.closed.value, focused: frame.focused.value),
        (closed: true, focused: false),
      );
    }, variant: byTheClock);

    testWidgets('when it moves and ✕ closes it at once, '
        'then the place it moved to is kept.', (tester) async {
      await open(tester);

      window.bounds = const Rect.fromLTWH(300, 200, 1000, 700);
      tester.view.physicalSize = const Size(1000, 700);
      await tester.pump(const Duration(milliseconds: 16));
      frame.close();
      await tester.pump(const Duration(seconds: 1));

      expect(places.written, [
        WindowPlace(
          const Rect.fromLTWH(300, 200, 1000, 700),
          screen: window.screen.mark,
        ),
      ]);
    }, variant: byTheClock);

    testWidgets('when Quit ends Ruddr, '
        'then it ends, though told since that it goes on.', (tester) async {
      await open(tester);

      frame.quit();
      frame.goesOn = true;
      await tester.pump();

      expect(window.ended, isTrue);
    }, variant: byTheClock);
  });

  testWidgets('Given a window Ruddr goes on without, closed, '
      'when Ruddr brings it forward, as a call does, '
      'then it shows where it was.', (tester) async {
    final window = SystemWindow();
    final frame = await openWindow(
      tester,
      window,
      KeptPlaces(const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800))),
    );
    frame.goesOn = true;
    frame.close();
    await tester.pump();

    await frame.bringForward();
    await tester.pump();

    expect(
      (hidden: window.hidden, closed: frame.closed.value),
      (hidden: false, closed: false),
    );
    expect(window.bounds, const Rect.fromLTWH(100, 100, 1280, 800));
  }, variant: byTheClock);

  testWidgets('Given a minimized window that you closed from the taskbar, '
      'when you open it, '
      'then it shows, and Ruddr has it open.', (tester) async {
    final window = SystemWindow();
    final frame = await openWindow(tester, window, KeptPlaces(null));
    frame.goesOn = true;
    window
      ..minimized = true
      ..closeFromTaskbar();
    await tester.pump();

    await frame.bringForward();
    await tester.pump();

    expect(
      (
        hidden: window.hidden,
        minimized: window.minimized,
        closed: frame.closed.value,
      ),
      (hidden: false, minimized: false, closed: false),
    );
  }, variant: byTheClock);

  testWidgets('Given a window nobody said Ruddr goes on without, '
      'when ✕ closes it, '
      'then Ruddr ends.', (tester) async {
    final window = SystemWindow();
    final frame = await openWindow(tester, window, KeptPlaces(null));

    frame.close();
    await tester.pump();

    expect(window.ended, isTrue);
  }, variant: TargetPlatformVariant.desktop());

  group('Given a window left maximized,', () {
    testWidgets('when a Ruddr started closed draws its first frame, '
        'then the window stays hidden.', (tester) async {
      final window = SystemWindow();
      final frame = await startClosed(
        tester,
        window,
        KeptPlaces(
          const WindowPlace(
            Rect.fromLTWH(100, 100, 1280, 800),
            maximized: true,
          ),
        ),
      );

      expect(
        (hidden: window.hidden, closed: frame.closed.value),
        (hidden: true, closed: true),
      );
    }, variant: byTheClock);

    testWidgets('when a Ruddr started closed brings it forward, '
        'then it opens maximized.', (tester) async {
      final window = SystemWindow();
      final frame = await startClosed(
        tester,
        window,
        KeptPlaces(
          const WindowPlace(
            Rect.fromLTWH(100, 100, 1280, 800),
            maximized: true,
          ),
        ),
      );

      await frame.bringForward();
      await tester.pump(const Duration(seconds: 1));

      expect(
        (hidden: window.hidden, maximized: window.maximized),
        (hidden: false, maximized: true),
      );
    }, variant: byTheClock);

    testWidgets('when a Ruddr started closed brings it forward, '
        'then Ruddr has it open.', (tester) async {
      final frame = await startClosed(
        tester,
        SystemWindow(),
        KeptPlaces(
          const WindowPlace(
            Rect.fromLTWH(100, 100, 1280, 800),
            maximized: true,
          ),
        ),
      );

      await frame.bringForward();
      await tester.pump(const Duration(seconds: 1));

      expect(
        (closed: frame.closed.value, now: await frame.closedNow()),
        (closed: false, now: false),
      );
    }, variant: byTheClock);

    testWidgets('when a Ruddr started closed ends before you open it, '
        'then its place is kept as it was, maximized.', (tester) async {
      final window = SystemWindow();
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800), maximized: true),
      );
      final frame = await startClosed(tester, window, places);

      await frame.didRequestAppExit();

      expect(places.written, isEmpty);
    }, variant: byTheClock);

    testWidgets('when a Ruddr started closed is opened, restored and quit, '
        'then its place is kept restored.', (tester) async {
      final window = SystemWindow();
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800), maximized: true),
      );
      final frame = await startClosed(tester, window, places);
      await frame.bringForward();
      await tester.pump(const Duration(seconds: 1));

      window.restore();
      await frame.didRequestAppExit();

      expect(places.written.last.maximized, isFalse);
    }, variant: byTheClock);
  });

  testWidgets('Given a Ruddr started closed that you open before it is drawn, '
      'when it draws its first frame, '
      'then its window shows.', (tester) async {
    final window = SystemWindow()..openedEarly = true;

    final frame = await startClosed(tester, window, KeptPlaces(null));

    expect(
      (hidden: window.hidden, closed: frame.closed.value),
      (hidden: false, closed: false),
    );
  }, variant: byTheClock);
}
