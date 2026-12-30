import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/review_two_cards_captures_test.dart' show answeredThread;
import '../shell/review_two_cards_test.dart' show talkOnTheirs, theirs;
import '../support/app.dart' show drawingClock;
import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread;

// Captures of page 154's A on the phone (A786; thread-apart/p1 A), for the
// coordinator to hold to its phone: GitHub's thread with mira-k's answer over your
// talk with the agent in the sheet, light and dark, and with tvaldez's comment
// tapped, which shows what it takes. The desktop's are in
// test/shell/review_two_cards_captures_test.dart.

/// Opens the thread in the review's sheet, in [theme].
Future<void> _show(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await openReviewOnPhone(
    tester,
    answeredThread(talkOnTheirs),
    clock: drawingClock(DateTime(2026, 11, 23, 15)),
  );
  await openSheetOn(tester, 'Lines 42–43  picker.dart');
}

void main() {
  readsSemantics();

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent in the phone's sheet, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.light);

      final size = await captureWindow(tester, 'a786/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent in the phone's sheet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a786/phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread in the phone's sheet, its first comment tapped, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.light);
      await tester.tap(
        inSheetThread(find.textContaining(theirs, findRichText: true)),
      );
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'a786/phone-tapped.light');

      expect(size, phoneDrawing);
    },
  );
}
