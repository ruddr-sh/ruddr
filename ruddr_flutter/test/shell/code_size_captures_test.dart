import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'code_size_test.dart'
    show longFileBackend, openInFilesInWindow, openPickerInWindow;
import 'review_language_test.dart' show line42;

// Captures of L204, for the coordinator: the review's code and Files' at
// the first design's size, at real size in a desktop window at its 1.1, and the
// definition's peek under its line.

void main() {
  testWidgets(
    "Given the review given a desktop window at its 1.1, the picker's code shown, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPickerInWindow(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      final size = await captureWindow(tester, 'code-size.review.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given a desktop window at its 1.1, the picker's code shown, in the light theme, "
    'when model on line 42 is clicked with Ctrl held and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPickerInWindow(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );
      await ctrlClickWord(tester, line42, 'model');

      final size = await captureWindow(tester, 'code-size.peek.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's Files in a desktop window at its 1.1, long.dart open, 300 lines, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInFilesInWindow(tester, longFileBackend(), [
        'ruddr_server',
        'lib',
        'hc',
        'long.dart',
      ]);

      final size = await captureWindow(tester, 'code-size.files.light');

      expect(size, desktopDrawing);
    },
  );
}
