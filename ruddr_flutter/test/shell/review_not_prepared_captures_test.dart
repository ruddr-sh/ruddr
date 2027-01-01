import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/review_steps.dart';
import '../support/reviews.dart' show ctrlClickWord;
import '../support/sent_notes.dart' show restOn;
import '../support/system.dart';
import 'review_language_test.dart' show line42, openPicker;
import 'review_popups_test.dart' show pickerBackend;

// A review whose packages wait for your word, captured (A744; design page 147's
// `#code-a`), for the coordinator to hold to the page: its line at the list's
// foot with its tip, beside the conversation, the list at its least, and the toast of a click for a
// name's definition meanwhile.

/// The page's window, the list beside the conversation.
const _wide = Size(1920, 1000);

/// harbor's PRs in [theme], PR #5602's review open beside them, in with its
/// packages waiting, the pointer on their line.
Future<void> _waiting(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final review = ComingReview();
  await startOnHarbor(
    tester,
    review.backend,
    window: _wide,
    frame: FakeFrame(
      sideWidths: const SideWidths(
        panel: besidePanel,
        reviewList: SideWidths.railLeast,
      ),
    ),
  );
  await openComing(tester);
  review
    ..talks()
    ..comes()
    ..tells(coming: packagesWait);
  await waitOutMotion(tester);
  await waitOutMotion(tester);
  await restOn(tester, find.text('Code navigation is off'));
}

/// The picker's review in [theme], its packages waiting, a name of it clicked
/// for its definition.
Future<void> _clicked(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await openPicker(
    tester,
    pickerBackend()..tellReviewArrival(
      ReviewPage.id,
      const ReviewArrival(coming: packagesWait),
    ),
  );
  await ctrlClickWord(tester, line42, 'model');
}

void main() {
  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when PR #5602's packages wait for your word, the pointer rests on their line and the window is captured, "
      "then the capture is the window's size (A744).", (tester) async {
    await _waiting(tester, Brightness.light);

    final size = await captureWindow(tester, 'review-not-prepared.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the dark theme, "
      "when PR #5602's packages wait for your word, the pointer rests on their line and the window is captured, "
      "then the capture is the window's size (A744).", (tester) async {
    await _waiting(tester, Brightness.dark);

    final size = await captureWindow(tester, 'review-not-prepared.dark');

    expect(size, _wide);
  });

  testWidgets(
    'Given a review whose packages wait for your word, in the light theme, '
    "when a name's definition is asked by a click and the window is captured, "
    "then the capture is the window's size (A744).",
    (tester) async {
      await _clicked(tester, Brightness.light);

      final size = await captureWindow(
        tester,
        'review-not-prepared-toast.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a review whose packages wait for your word, in the dark theme, '
    "when a name's definition is asked by a click and the window is captured, "
    "then the capture is the window's size (A744).",
    (tester) async {
      await _clicked(tester, Brightness.dark);

      final size = await captureWindow(
        tester,
        'review-not-prepared-toast.dark',
      );

      expect(size, desktopDrawing);
    },
  );
}
