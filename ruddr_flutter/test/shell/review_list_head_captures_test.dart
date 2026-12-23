import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/big_review.dart';
import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of a long review's list, its head in sight however far it
// scrolls (L520; review.md, *The list's head stays too*), on the desktop
// and on the phone, for the eye.

/// The file first in sight deep in the list.
final deep = '${BigReview.deskOf(25)}/replies/${BigReview.caseOf(9)}';

/// Shows the big review's list on [key], given the window or on the
/// [phone].
Future<void> showBigList(
  WidgetTester tester,
  String key, {
  required bool phone,
}) async {
  if (phone) {
    await openBigReviewOnPhone(tester, BigReview.backend());
  } else {
    await startWithReview(tester, BigReview.backend());
    await openReviewExpanded(tester);
  }
  await tester.tap(
    find.descendant(of: listKeys, matching: find.textContaining(key)),
  );
  await letPageSettle(tester);
}

/// Scrolls the list until [deep] stands a little under the folder's line,
/// part of the row before it in sight.
Future<void> scrollDeep(WidgetTester tester) async {
  await putRowAt(tester, deep, 400);
  await putRowAt(tester, deep, headFoot(tester) + 12);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Files at its top, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Files', phone: false);

      final size = await captureWindow(tester, 'review-head-files.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Files at its top, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Files', phone: false);

      final size = await captureWindow(tester, 'review-head-files.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Files, deep in desk 25's replies, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Files', phone: false);
      await scrollDeep(tester);

      final size = await captureWindow(tester, 'review-head-files-deep.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Files, deep in desk 25's replies, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Files', phone: false);
      await scrollDeep(tester);

      final size = await captureWindow(tester, 'review-head-files-deep.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Threads, scrolled through those waiting on you, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Threads', phone: false);
      await scrollReviewList(tester, 800);

      final size = await captureWindow(tester, 'review-head-threads.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Threads, scrolled through those waiting on you, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Threads', phone: false);
      await scrollReviewList(tester, 800);

      final size = await captureWindow(tester, 'review-head-threads.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Commits, scrolled to its middle, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Commits', phone: false);
      await scrollToMiddle(tester);

      final size = await captureWindow(tester, 'review-head-commits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list on Commits, scrolled to its middle, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Commits', phone: false);
      await scrollToMiddle(tester);

      final size = await captureWindow(tester, 'review-head-commits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Files at its top, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Files', phone: true);

      final size = await captureWindow(tester, 'review-head-files-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Files at its top, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Files', phone: true);

      final size = await captureWindow(tester, 'review-head-files-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Files, deep in desk 25's replies, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Files', phone: true);
      await scrollDeep(tester);

      final size = await captureWindow(
        tester,
        'review-head-files-deep-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Files, deep in desk 25's replies, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Files', phone: true);
      await scrollDeep(tester);

      final size = await captureWindow(
        tester,
        'review-head-files-deep-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Threads, scrolled through those waiting on you, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Threads', phone: true);
      await scrollReviewList(tester, 800);

      final size = await captureWindow(
        tester,
        'review-head-threads-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Threads, scrolled through those waiting on you, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Threads', phone: true);
      await scrollReviewList(tester, 800);

      final size = await captureWindow(
        tester,
        'review-head-threads-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Commits, scrolled to its middle, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBigList(tester, 'Commits', phone: true);
      await scrollToMiddle(tester);

      final size = await captureWindow(
        tester,
        'review-head-commits-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review of 5,052 files on the phone, its list on Commits, scrolled to its middle, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBigList(tester, 'Commits', phone: true);
      await scrollToMiddle(tester);

      final size = await captureWindow(
        tester,
        'review-head-commits-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
