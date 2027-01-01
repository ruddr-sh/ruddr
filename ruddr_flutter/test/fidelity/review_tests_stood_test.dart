import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/review_tests_stood.dart';
import '../support/review_tests_view.dart';
import '../support/system.dart';

// Captures of a Given's own code in a review's Tests, whose eleven tests stood
// among its lines (L769), on the desktop and the phone. The file is made up.

/// A Given over a tide table with its setUp and eleven tests, the last four
/// new.
const _elevenTests = '''
|void main() {
|  group('Given a tide table for a week,', () {
|    late TideTable table;
|
|    setUp(() {
|      table = TideTable.week(from: DateTime(2026, 5, 4));
|    });
|
|    test('when its first day is read, then it holds four tides.', () {
|      expect(table.at(1), isNotNull);
|    });
|
|    test('when a day past it is read, then it holds none.', () {
|      expect(table.at(2), isNotNull);
|    });
|
|    test('when two days are read, then their tides stand in order.', () {
|      expect(table.at(3), isNotNull);
|    });
|
|    test('when a tide is late, then the next one waits.', () {
|      expect(table.at(4), isNotNull);
|    });
|
|    test('when a tide is early, then it says how early.', () {
|      expect(table.at(5), isNotNull);
|    });
|
|    test('when the moon is new, then the tides are high.', () {
|      expect(table.at(6), isNotNull);
|    });
|
|    test('when the moon is half, then the tides are low.', () {
|      expect(table.at(7), isNotNull);
|    });
+
+    test('when the wind turns, then its heights are read again.', () {
+      expect(table.at(8), isNotNull);
+    });
+
+    test('when a harbor closes, then its tides stay.', () {
+      expect(table.at(9), isNotNull);
+    });
+
+    test('when a harbor opens, then its tides come.', () {
+      expect(table.at(10), isNotNull);
+    });
+
+    test('when the week ends, then the next one is read.', () {
+      expect(table.at(11), isNotNull);
+    });
   });
 }
''';

void main() {
  testWidgets(
    'Given a review whose Given holds a setUp and eleven tests, four of them new, given the window, in the light theme, '
    'when Tests and the Given are clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (L769).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTestsExpanded(tester, backendOfDiff(_elevenTests));
      await tester.tap(testRow('Given a tide table for a week,'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-stood.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a review whose Given holds a setUp and eleven tests, four of them new, given the window, in the dark theme, '
    'when Tests and the Given are clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (L769).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTestsExpanded(tester, backendOfDiff(_elevenTests));
      await tester.tap(testRow('Given a tide table for a week,'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-stood.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a review whose Given holds a setUp and eleven tests, four of them new, on the phone, in the light theme, '
    'when Tests and the Given are tapped and the screen is captured, '
    'then the capture is the size of a phone drawing (L769).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTestsOnPhone(tester, backendOfDiff(_elevenTests));
      await tester.tap(testRow('Given a tide table for a week,'));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'phone-review-tests-stood.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review whose Given holds a setUp and eleven tests, four of them new, on the phone, in the dark theme, '
    'when Tests and the Given are tapped and the screen is captured, '
    'then the capture is the size of a phone drawing (L769).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTestsOnPhone(tester, backendOfDiff(_elevenTests));
      await tester.tap(testRow('Given a tide table for a week,'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'phone-review-tests-stood.dark');

      expect(size, phoneDrawing);
    },
  );
}
