import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/review_details.dart';
import '../support/system.dart';
import 'review_details_test.dart' show detailsBackend, openModelPeek;

// Captures of the review's details as page 4 drew them (A136): the
// definition's actions, followed to a class, with Back, Open in VS Code,
// Open file and Implementations; and the usages a declaration lists, the
// changed words of the first change on the lines above them.

/// Model's definition, followed from model's, in the peek.
Future<void> showFollowed(WidgetTester tester) async {
  await openModelPeek(tester, detailsBackend());
  await clickPeekWord(tester, 41, 'Model');
}

/// model's usages, listed at its declaration.
Future<void> showUsages(WidgetTester tester) async {
  await openModelPeek(tester, detailsBackend());
  await clickPeekWord(tester, 41, 'model');
}

void main() {
  testWidgets(
    "Given Model's definition followed from model's in the peek, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFollowed(tester);

      final size = await captureWindow(tester, 'review-peek-followed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Model's definition followed from model's in the peek, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFollowed(tester);

      final size = await captureWindow(tester, 'review-peek-followed.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given model's usages listed at its declaration in the peek, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showUsages(tester);

      final size = await captureWindow(tester, 'review-usages.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given model's usages listed at its declaration in the peek, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showUsages(tester);

      final size = await captureWindow(tester, 'review-usages.dark');

      expect(size, desktopDrawing);
    },
  );
}
