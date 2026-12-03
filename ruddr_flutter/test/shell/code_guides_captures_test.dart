import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/code_cursor.dart';
import '../support/nested_code.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_cursor_test.dart' show showNested;

// Captures of the code's guides (L301; review.md, *Round 4*, Brackets by
// depth): the cursor in note's body, four blocks deep, its block's guide in
// its brackets' colour, joined to its opening brace by a line under its
// opening line, every other guide gray.

/// The nested picker in the review, the cursor put in note's body.
Future<void> showCursorInNote(WidgetTester tester) async {
  await showNested(tester, NestedCode.reviewBackend());
  await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');
}

void main() {
  testWidgets(
    "Given the cursor in note's body in the nested picker, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCursorInNote(tester);

      final size = await captureWindow(tester, 'code-guides.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the cursor in note's body in the nested picker, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCursorInNote(tester);

      final size = await captureWindow(tester, 'code-guides.dark');

      expect(size, desktopDrawing);
    },
  );
}
