import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'demo_root_test.dart' show openOnPairing, tryTheDemo;

// Captures of Try a demo (A391; stores-demo/p1 A to p3 A; design page
// 100): Pair with your PC with Try a demo at its foot, and the demo's Home
// with its band, each in the light theme and the dark, at the drawing's
// size, for the coordinator to hold to the page.

void main() {
  testWidgets('Given an Android phone that holds no token, in the light theme, '
      'when Pair with your PC is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openOnPairing(tester);

    final size = await captureWindow(tester, 'demo-try.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given an Android phone that holds no token, in the dark theme, '
      'when Pair with your PC is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openOnPairing(tester);

    final size = await captureWindow(tester, 'demo-try.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given an Android phone that holds no token, in the light theme, '
      'when Try a demo is tapped and Home is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openOnPairing(tester);
    await tryTheDemo(tester);

    final size = await captureWindow(tester, 'demo-home.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given an Android phone that holds no token, in the dark theme, '
      'when Try a demo is tapped and Home is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openOnPairing(tester);
    await tryTheDemo(tester);

    final size = await captureWindow(tester, 'demo-home.dark');

    expect(size, phoneDrawing);
  });
}
