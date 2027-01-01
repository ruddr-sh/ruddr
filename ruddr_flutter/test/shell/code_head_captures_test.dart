import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/system.dart';
import 'code_head_test.dart' show openCodeFiles, startOnKestrelIn;

// Captures of L482, for the coordinator: Code's head in the narrowest
// window a desktop's is, 600 wide, while Files shows, everything in it
// given way, in the light theme and the dark.

void main() {
  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, in the light theme, "
    'when its Code shows its Files and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelIn(tester, 600);
      await openCodeFiles(tester);

      final size = await captureWindow(tester, 'code-head.narrowest.light');

      expect(size, const Size(600, 800));
    },
  );

  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, in the dark theme, "
    'when its Code shows its Files and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelIn(tester, 600);
      await openCodeFiles(tester);

      final size = await captureWindow(tester, 'code-head.narrowest.dark');

      expect(size, const Size(600, 800));
    },
  );
}
