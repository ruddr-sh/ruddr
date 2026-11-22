import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/older_messages_line_test.dart' show halfASecond, shortTalk;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_pages.dart';
import '../support/threads.dart';

// The loading line while older messages come (L145): at the top of a
// chat's thread as it opens and reads back, on the desktop and the phone,
// and at the top of a thread's card, each in both themes.

/// Search open in [brightness], what its newest page brought drawn and the
/// page before it on its way, for half a second.
Future<void> drawThread(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: HeldOlderPages(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: shortTalk(30)},
      pageSize: 6,
      lead: const PageLead(yours: false, turnEnded: true),
    ),
  );
  await showChat(tester, ChatState.search.id);
  await tester.pump(halfASecond);
  await tester.pump(motionLimit);
}

/// A context with no window's card open in [brightness], its newest
/// messages drawn and the page before them on its way, for half a second.
Future<void> drawCard(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(
    tester,
    ThreadedBackend(threadPageSize: 2)..holdOlderPages(),
  );
  await settle(tester);
  await tester.tap(pillOf(Threaded.context));
  await tester.pump();
  await tester.pump(halfASecond);
  await tester.pump(motionLimit);
  // The card grows to what the line adds once it measured it.
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Search opening, the page before its newest on its way, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    await drawThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'reading-thread.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search opening, the page before its newest on its way, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    await drawThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'reading-thread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search opening on the phone, the page before its newest '
      'on its way, '
      'in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    await drawThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'reading-phone-thread.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Search opening on the phone, the page before its newest '
      'on its way, '
      'in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    await drawThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'reading-phone-thread.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given A context with no window's card opening, the page "
      'before its newest messages on its way, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawCard(tester, Brightness.light);

    final size = await captureWindow(tester, 'reading-thread-card.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given A context with no window's card opening, the page "
      'before its newest messages on its way, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawCard(tester, Brightness.dark);

    final size = await captureWindow(tester, 'reading-thread-card.dark');

    expect(size, desktopDrawing);
  });
}
