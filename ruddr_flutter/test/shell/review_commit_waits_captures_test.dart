import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/captures.dart';
import '../support/motion.dart' show settle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_commit_waits_test.dart' show noteAt41, openNoteDocked;

// Captures of a docked review's bar with a commit waiting and commits since
// your review (A513), for the coordinator to hold to review.md: a panel 518
// wide, the waiting commit its dot alone; one 460 wide, Since your review cut
// before its count; and one at its least.

/// Opens your note's thread docked in a panel [panel] wide, in
/// [brightness], and tells the third commit, which waits.
Future<void> _waitingIn(
  WidgetTester tester,
  Brightness brightness, {
  required double panel,
}) async {
  setSystemBrightness(tester, brightness);
  final backend = noteAt41(since: const [ReviewPage.second]);
  await openNoteDocked(tester, backend, panel: panel, window: desktopDrawing);
  backend.tellReview(ReviewPage.atThird());
  await settle(tester);
}

void main() {
  testWidgets(
    "Given the review docked in a panel 518 wide, a commit since your review, your note open on the picker's line 41 and a third commit waiting, in the light theme, "
    'when the window is captured, '
    'then the capture holds a commit waiting.',
    (tester) async {
      await _waitingIn(tester, Brightness.light, panel: 518);

      await captureWindow(tester, 'review-head-518.light');

      expect(commitWaits, findsOneWidget);
    },
  );

  testWidgets(
    "Given the review docked in a panel 518 wide, a commit since your review, your note open on the picker's line 41 and a third commit waiting, in the dark theme, "
    'when the window is captured, '
    'then the capture holds a commit waiting.',
    (tester) async {
      await _waitingIn(tester, Brightness.dark, panel: 518);

      await captureWindow(tester, 'review-head-518.dark');

      expect(commitWaits, findsOneWidget);
    },
  );

  testWidgets(
    "Given the review docked in a panel 460 wide, a commit since your review, your note open on the picker's line 41 and a third commit waiting, in the light theme, "
    'when the window is captured, '
    'then the capture holds a commit waiting.',
    (tester) async {
      await _waitingIn(tester, Brightness.light, panel: 460);

      await captureWindow(tester, 'review-head-460.light');

      expect(commitWaits, findsOneWidget);
    },
  );

  testWidgets(
    "Given the review docked in a panel at its least, a commit since your review, your note open on the picker's line 41 and a third commit waiting, in the light theme, "
    'when the window is captured, '
    'then the capture holds a commit waiting.',
    (tester) async {
      await _waitingIn(tester, Brightness.light, panel: SideWidths.panelLeast);

      await captureWindow(tester, 'review-head-least.light');

      expect(commitWaits, findsOneWidget);
    },
  );
}
