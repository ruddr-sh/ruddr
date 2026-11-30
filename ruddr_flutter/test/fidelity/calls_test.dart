import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Draws the shell page's Decision lands state in [brightness]: Search's
/// chat open with its thread in a desktop drawing at the chat state's time,
/// and Observações's check in its toast, come to rest.
Future<void> drawToastOnDesktop(
  WidgetTester tester,
  Brightness brightness,
) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = DecisionsPage.backend(
    threads: {ChatState.search.id: ChatState.searchThread},
  );
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(CallsPage.at),
  );
  await readDecisions(tester);
  await showChat(tester, ChatState.search.id);
  await letToastIn(tester, backend);
}

/// Draws Home at the phone drawing's size in [brightness], at the chat
/// state's time, with Observações's check in its toast, come to rest.
Future<void> drawToastOnPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setPhoneDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = callsBackend();
  await pumpApp(tester, backend: backend, clock: drawingClock(CallsPage.at));
  await readDecisions(tester);
  await letToastIn(tester, backend);
}

/// Makes Observações's check to the app on [backend], and lets its toast
/// come to rest.
Future<void> letToastIn(WidgetTester tester, FakeBackend backend) async {
  backend.call(CallsPage.screenCheck);
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Observações's check in its toast over Search's chat, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawToastOnDesktop(tester, Brightness.light);

      final size = await captureWindow(tester, 'call-toast.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's check in its toast over Search's chat, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawToastOnDesktop(tester, Brightness.dark);

      final size = await captureWindow(tester, 'call-toast.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's check in its toast over Home, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawToastOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-call-toast.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's check in its toast over Home, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawToastOnPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'phone-call-toast.dark');

      expect(size, phoneDrawing);
    },
  );
}
