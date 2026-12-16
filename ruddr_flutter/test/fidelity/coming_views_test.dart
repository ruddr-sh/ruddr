import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/page_threads_wait_test.dart'
    show holdPageViews, openProjectsThreads, projectsPageUnheld;
import '../shell/review_language_test.dart' show line42, modelAt, openPicker;
import '../shell/review_popups_test.dart' show ctrlClickOnly, pickerBackend;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';

// L258's captures (loading.md): a definition's peek opened at once in the
// review, still bars where its lines will come, on the desktop; and kestrel's
// Projects page's Threads while its view is on its way, Brief's face where
// they will stand, in the margin on the desktop and in the sheet on the
// phone; each in the light theme and the dark.

/// The review given the window, the picker picked, [brightness] the
/// system's, model on line 42 clicked with Ctrl held while its definition
/// is on its way, its card grown.
Future<void> showPeekBars(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final held = Completer<void>();
  addTearDown(held.complete);
  final backend = pickerBackend()..reviewLanguageHeld[modelAt] = held.future;
  await openPicker(tester, backend);
  await ctrlClickOnly(tester, line42, 'model');
  await tester.pump(motionLimit);
}

/// Kestrel's Projects page and its Threads on the desktop, [brightness] the
/// system's, its view on its way for 600 ms, and its face come.
Future<void> showThreadsWaiting(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = projectsPageUnheld();
  holdPageViews(backend);
  await startWithPage(tester, backend, FakePageWeb());
  await openProjectsThreads(tester, const Duration(milliseconds: 600));
  // The face fading in once the wait has held.
  await tester.pump(motionLimit);
}

/// Kestrel's Projects page and its Threads on the phone, [brightness] the
/// system's, its view on its way for 600 ms, and its face come.
Future<void> showThreadsWaitingOnPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = projectsPageUnheld();
  holdPageViews(backend);
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await openProjectsThreads(tester, const Duration(milliseconds: 600));
  // The face fading in once the wait has held, then the sheet growing to
  // hold it.
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given a definition's peek in the review on its way, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showPeekBars(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'l258/peek-bars.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a definition's peek in the review on its way, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showPeekBars(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'l258/peek-bars.1280.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given kestrel's Projects page's Threads in its margin while its view is on its way, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showThreadsWaiting(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'l258/threads-waiting.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given kestrel's Projects page's Threads in its margin while its view is on its way, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showThreadsWaiting(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'l258/threads-waiting.1280.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given kestrel's Projects page's Threads in its sheet on the phone while its view is on its way, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showThreadsWaitingOnPhone(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'l258/threads-waiting.412.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    "Given kestrel's Projects page's Threads in its sheet on the phone while its view is on its way, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showThreadsWaitingOnPhone(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'l258/threads-waiting.412.dark'),
        phoneDrawing,
      );
    },
  );
}
