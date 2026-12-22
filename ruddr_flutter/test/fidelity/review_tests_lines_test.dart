import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/system.dart';

// Captures of a review's Tests with a test's lines open (A388): the
// reworded test of picker_test.dart, its lines in the colours its file's
// lines take in the code, the review sent as the server sends it, each
// file's lines once it shows. The words, titles and paths are the
// fixtures' own, made up.

void main() {
  testWidgets(
    "Given a review whose tests add six and reword one, each file's lines sent once it shows, in the light theme, "
    "when Tests and the reworded test's row are clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A388).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTestsExpanded(tester, TestsPage.backend()..sendsStaged = true);
      await tester.tap(testRow(TestsPage.pickedAgain));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-lines.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review whose tests add six and reword one, each file's lines sent once it shows, in the dark theme, "
    "when Tests and the reworded test's row are clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A388).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTestsExpanded(tester, TestsPage.backend()..sendsStaged = true);
      await tester.tap(testRow(TestsPage.pickedAgain));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-tests-lines.dark');

      expect(size, desktopDrawing);
    },
  );
}
