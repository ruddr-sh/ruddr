import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/system.dart';

// Captures of a review's Tests whose words take more lines than one (A416):
// a group, a new test open over its lines, a reworded one and a removed
// one, and a file whose own name is long, on the desktop and the phone. The
// words, titles and paths are the fixtures' own, made up.

void main() {
  testWidgets(
    'Given a review whose tests say more than a line of the view holds, given the window, in the light theme, '
    'when Tests and a new test are clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A416).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTestsExpanded(tester, BoardTests.backend());
      await tester.tap(testRow(BoardTests.replaced));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-words.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a review whose tests say more than a line of the view holds, given the window, in the dark theme, '
    'when Tests and a new test are clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A416).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTestsExpanded(tester, BoardTests.backend());
      await tester.tap(testRow(BoardTests.replaced));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-words.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a review whose tests say more than a line of the view holds, on the phone, in the light theme, '
    'when Tests and a new test are tapped and the screen is captured, '
    'then the capture is the size of a phone drawing (A416).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTestsOnPhone(tester, BoardTests.backend());
      await tester.tap(testRow(BoardTests.replaced));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'phone-review-tests-words.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review whose tests say more than a line of the view holds, on the phone, in the dark theme, '
    'when Tests and a new test are tapped and the screen is captured, '
    'then the capture is the size of a phone drawing (A416).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTestsOnPhone(tester, BoardTests.backend());
      await tester.tap(testRow(BoardTests.replaced));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'phone-review-tests-words.dark');

      expect(size, phoneDrawing);
    },
  );
}
