import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/code_cursor.dart';
import '../support/nested_code.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_cursor_test.dart' show showChanged, showNested;

// Captures of the code's guides (L301; review.md, *Round 4*, Brackets by
// depth): the cursor in note's body, four blocks deep, its block's guide in
// its brackets' colour, joined to its opening brace by a line under its
// opening line, every other guide gray; and, where VS Code stands its
// bracket pair's guide apart from its opening line (A355), an if whose
// condition wraps, its guide at its closing brace's column, and a call
// whose parenthesis closes after its last argument, the guide meeting both
// brackets.

/// The nested picker in the review, the cursor put in note's body.
Future<void> showCursorInNote(WidgetTester tester) async {
  await showNested(tester, NestedCode.reviewBackend());
  await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');
}

/// The cursor in the body of the if whose condition wraps, in the review.
Future<void> showCursorInWrappedIf(WidgetTester tester) async {
  await showChanged(
    tester,
    GuideCode.reviewBackend(GuideCode.wrapped),
    'guides.dart',
  );
  await clickWord(tester, reviewCode, '    work();', 'work');
}

/// The cursor on the first argument of the call over lines, in the review.
Future<void> showCursorInCall(WidgetTester tester) async {
  await showChanged(
    tester,
    GuideCode.reviewBackend(GuideCode.call),
    'guides.dart',
  );
  await clickWord(tester, reviewCode, '    a,', 'a');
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

  testWidgets(
    'Given the cursor in the body of an if whose condition wraps, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCursorInWrappedIf(tester);

      final size = await captureWindow(tester, 'code-guides.wrapped.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the cursor in the body of an if whose condition wraps, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCursorInWrappedIf(tester);

      final size = await captureWindow(tester, 'code-guides.wrapped.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the cursor on the first argument of a call over lines, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCursorInCall(tester);

      final size = await captureWindow(tester, 'code-guides.call.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the cursor on the first argument of a call over lines, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCursorInCall(tester);

      final size = await captureWindow(tester, 'code-guides.call.dark');

      expect(size, desktopDrawing);
    },
  );
}
