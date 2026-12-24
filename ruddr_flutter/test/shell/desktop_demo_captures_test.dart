import 'dart:ui' show Brightness;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show readDecisions;
import '../support/captures.dart';
import '../support/desktop_roots.dart';
import '../support/first_minutes.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/system.dart';

// The desktop's demo captured (A402; page 104 v4, section first; phone.md,
// *A demo*), at 1280 × 800, light and dark: Ruddr's stop of Windows' first
// start with Try a demo under its words, and the demo's window, its band in
// the status bar's place, for the coordinator to hold page 104 and A391's
// band to.

final windows = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Ruddr's stop shows with Try a demo and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startFirstRoots(tester, notAnsweringYet());
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr-demo.windows');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the dark theme, "
    "when Ruddr's stop shows with Try a demo and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startFirstRoots(tester, notAnsweringYet());
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr-demo.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Try a demo is clicked and the demo's window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startFirstRoots(tester, notAnsweringYet());
      await tryTheDemo(tester);
      await readDecisions(tester);
      await decodePictures(tester);

      final size = await captureWindow(tester, 'desktop-demo.windows');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the dark theme, "
    "when Try a demo is clicked and the demo's window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startFirstRoots(tester, notAnsweringYet());
      await tryTheDemo(tester);
      await readDecisions(tester);
      await decodePictures(tester);

      final size = await captureWindow(tester, 'desktop-demo.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );
}
