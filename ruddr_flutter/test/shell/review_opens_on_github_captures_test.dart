import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../phone/review_opens_on_github_test.dart' show moreInBar;
import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/keys_place.dart' show besideWindow;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of GitHub's door in a PR's review (L753), for the coordinator to
// hold to the list's row's: its bar beside its chat, and in the narrowest
// panel, on its Conversation; and its menu on the phone.

/// PR #212's review beside its chat in a window 1,280 wide, its panel
/// [panel] wide.
Future<void> showBeside(WidgetTester tester, {required double panel}) async {
  await startWithReview(
    tester,
    PullReview.backend(),
    size: besideWindow,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  await openReviewDocked(tester);
}

void main() {
  testWidgets(
    "Given PR #212's review beside its chat in a window 1,280 wide, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBeside(tester, panel: 640);

      final size = await captureWindow(tester, 'review-github-beside.light');

      expect(size, besideWindow);
    },
  );

  testWidgets(
    "Given PR #212's review beside its chat in a window 1,280 wide, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBeside(tester, panel: 640);

      final size = await captureWindow(tester, 'review-github-beside.dark');

      expect(size, besideWindow);
    },
  );

  testWidgets(
    "Given PR #212's review beside its chat in the narrowest panel, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBeside(tester, panel: SideWidths.panelLeast);

      final size = await captureWindow(tester, 'review-github-400.light');

      expect(size, besideWindow);
    },
  );

  testWidgets(
    "Given PR #212's review beside its chat in the narrowest panel, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBeside(tester, panel: SideWidths.panelLeast);

      final size = await captureWindow(tester, 'review-github-400.dark');

      expect(size, besideWindow);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its bar's menu open, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, PullReview.backend());
      await tester.tap(moreInBar);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its bar's menu open, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, PullReview.backend());
      await tester.tap(moreInBar);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, on its Conversation, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, PullReview.backend());
      await openConversation(tester);

      final size = await captureWindow(
        tester,
        'review-github-phone-number.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
