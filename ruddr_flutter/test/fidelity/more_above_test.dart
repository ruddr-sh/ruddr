import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/long_turn.dart';
import '../support/motion.dart';
import '../support/system.dart';

// A thread that scrolls up while there's more (L104), on the desktop: Retry
// fix in a turn of yours whose calls fill 25 pages, read as far as the fill
// reads, what it draws fitting the window; at rest, and scrolled up by the
// wheel while the page before comes, its scrollbar showing. Each test runs
// on Windows, whose scrollbar the app's theme draws from its first build in
// this file.

/// The desktop the scrollbar shows on.
final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

/// Opens Retry fix in a desktop window, its 21st page before the newest on
/// its way, and lets it read as far as it reads.
Future<void> openLongTurn(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  final api = longTurn(pages: 25, lead: inYourTurn)..heldPages.add((1, 'p21'));
  await openRetryFix(tester, api);
  await readOn(tester);
}

/// Turns the wheel up over the thread, lets the line where its history will
/// stand open in, and points at the thread's edge, where the scrollbar
/// shows.
Future<void> wheelUp(WidgetTester tester) async {
  await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -120);
  await readOn(tester);
  final thread = tester.getRect(find.byType(ThreadView));
  // The same mouse that turned the wheel, as turnWheel names it.
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(
    mouse.hover(Offset(thread.right - 4, thread.center.dy)),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given Retry fix in a long turn read as far as it reads, in the light '
    'theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLongTurn(tester);

      final size = await captureWindow(tester, 'more-above.rest.light');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );

  testWidgets(
    'Given Retry fix in a long turn read as far as it reads, in the dark '
    'theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLongTurn(tester);

      final size = await captureWindow(tester, 'more-above.rest.dark');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );

  testWidgets(
    'Given Retry fix in a long turn read as far as it reads, in the light '
    'theme, scrolled up by the wheel, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLongTurn(tester);
      await wheelUp(tester);

      final size = await captureWindow(tester, 'more-above.up.light');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );

  testWidgets(
    'Given Retry fix in a long turn read as far as it reads, in the dark '
    'theme, scrolled up by the wheel, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLongTurn(tester);
      await wheelUp(tester);

      final size = await captureWindow(tester, 'more-above.up.dark');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );
}
