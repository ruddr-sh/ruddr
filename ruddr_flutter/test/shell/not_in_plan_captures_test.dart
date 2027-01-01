import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'attention_test.dart' show threadButton;
import 'not_in_plan_test.dart' show stoppedOn;

// Captures of a model its plan leaves out (S506, A348), for the
// coordinator to hold to the words and the stop's card: Design pages on
// Grok, stopped at 16:10 as GPT-6 Luna isn't in Grok's plan, at the picker
// page's 16:13; its row, its stop's card with Pick another model, the card
// that opens from it, and Interrupted.

/// Starts the app on the desktop at the picker page's time on [backend],
/// with Design pages open.
Future<void> showDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(PickerPage.now),
  );
  await deliver(tester);
  await showChat(tester, PickerPage.designPages.id);
}

/// Starts the app on the phone at the picker page's time on [backend].
Future<void> showPhoneHome(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(PickerPage.now));
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, in the light theme, "
    'when the window is captured with Design pages open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, stoppedOn('GPT-6 Luna'));

      final size = await captureWindow(tester, 'not-in-plan-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, in the dark theme, "
    'when the window is captured with Design pages open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(tester, stoppedOn('GPT-6 Luna'));

      final size = await captureWindow(tester, 'not-in-plan-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, in the light theme, "
    "when its stop's Pick another model is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, stoppedOn('GPT-6 Luna'));

      await tester.tap(threadButton('Pick another model'));
      await opens(tester);
      final size = await captureWindow(tester, 'not-in-plan-pick.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, in the light theme, "
    "when the bar's count is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, stoppedOn('GPT-6 Luna'));

      await tester.tap(barSays('1 interrupted'), kind: PointerDeviceKind.mouse);
      await opens(tester);
      final size = await captureWindow(tester, 'not-in-plan-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, on the phone, in the light theme, "
    'when Home is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneHome(tester, stoppedOn('GPT-6 Luna'));

      final size = await captureWindow(tester, 'not-in-plan-home.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, on the phone, in the light theme, "
    'when its chat opens and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneHome(tester, stoppedOn('GPT-6 Luna'));

      await showChat(tester, PickerPage.designPages.id);
      final size = await captureWindow(tester, 'not-in-plan-card.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages stopped as GPT-6 Luna isn't in Grok's plan, on the phone, in the light theme, "
    "when its stop's Pick another model is tapped and the window captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneHome(tester, stoppedOn('GPT-6 Luna'));
      await showChat(tester, PickerPage.designPages.id);

      await tester.tap(threadButton('Pick another model'));
      await opens(tester);
      final size = await captureWindow(tester, 'not-in-plan-pick.phone.light');

      expect(size, phoneDrawing);
    },
  );
}
