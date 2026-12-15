import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/code_cursor.dart';
import '../support/files_fixtures.dart';
import '../support/nested_code.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'files_cursor_test.dart' show showNestedFile;
import 'review_cursor_test.dart' show showNested;

// Captures of the code's ground (A298; code-ground/p1 A), for the
// coordinator's comparison with design page 82's #files-a: the nested
// picker scrolled into note's body, pick, keep and note kept over it, in
// Files and in a review, in both themes.

void main() {
  testWidgets(
    "Given herdr's Files in the dark theme with the nested picker open, "
    "when the code scrolls into note's body and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNestedFile(tester, NestedCode.filesBackend());

      await scrollNotches(tester, tester.getCenter(filesCode), 15);

      expect(
        await captureWindow(tester, 'a298/files-kept.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given herdr's Files in the light theme with the nested picker open, "
    "when the code scrolls into note's body and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNestedFile(tester, NestedCode.filesBackend());

      await scrollNotches(tester, tester.getCenter(filesCode), 15);

      expect(
        await captureWindow(tester, 'a298/files-kept.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets('Given the nested picker shown in the review in the dark theme, '
      "when the code scrolls into note's body and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showNested(tester, NestedCode.reviewBackend());

    await scrollNotches(tester, tester.getCenter(reviewCode), 15);

    expect(
      await captureWindow(tester, 'a298/review-kept.dark'),
      desktopDrawing,
    );
  });

  testWidgets('Given the nested picker shown in the review in the light theme, '
      "when the code scrolls into note's body and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showNested(tester, NestedCode.reviewBackend());

    await scrollNotches(tester, tester.getCenter(reviewCode), 15);

    expect(
      await captureWindow(tester, 'a298/review-kept.light'),
      desktopDrawing,
    );
  });
}
