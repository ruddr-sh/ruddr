import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/check_logs.dart' show pressOn;
import '../support/keys_review_fixtures.dart';
import '../support/pull_checks.dart' show checkLine, openChecks;
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a pull request's review with each page under its key (A788), for the
// coordinator to hold to design page 155's A, `#list`: Threads, Files, Files with
// some read, Checks and Commits. The phone's are in
// test/phone/review_keys_captures_test.dart.

/// Opens harbor's PR #5710 given the window, the files at [read] reviewed.
Future<void> _open(WidgetTester tester, {Set<String> read = const {}}) async {
  await startWithReview(tester, KeysReview.backend(read: read));
  await openReviewExpanded(tester);
}

/// Goes to its Files, and opens the reader.
Future<void> _openReader(WidgetTester tester) async {
  await pressReviewKey(tester, 'Files');
  await pressOn(tester, inReviewList(find.text('tide_reader.dart')));
}

void main() {
  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Threads, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _open(tester);

      final size = await captureWindow(tester, 'review-keys-threads.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Threads, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _open(tester);

      final size = await captureWindow(tester, 'review-keys-threads.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Files, the reader open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _open(tester);
      await _openReader(tester);

      final size = await captureWindow(tester, 'review-keys-files.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Files, the reader open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _open(tester);
      await _openReader(tester);

      final size = await captureWindow(tester, 'review-keys-files.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its table read, its list on Files, the reader open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _open(tester, read: {KeysReview.table});
      await _openReader(tester);

      final size = await captureWindow(tester, 'review-keys-begun.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its table read, its list on Files, the reader open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _open(tester, read: {KeysReview.table});
      await _openReader(tester);

      final size = await captureWindow(tester, 'review-keys-begun.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Checks, the log of the one that failed open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _open(tester);
      await openChecks(tester);
      await pressOn(tester, checkLine(KeysReview.failed.name));

      final size = await captureWindow(tester, 'review-keys-checks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Checks, the log of the one that failed open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _open(tester);
      await openChecks(tester);
      await pressOn(tester, checkLine(KeysReview.failed.name));

      final size = await captureWindow(tester, 'review-keys-checks.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Commits, History open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _open(tester);
      await pressReviewKey(tester, 'Commits');
      await pressOn(tester, inReviewList(find.text('History')));

      final size = await captureWindow(tester, 'review-keys-commits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 given the window, its list on Commits, History open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _open(tester);
      await pressReviewKey(tester, 'Commits');
      await pressOn(tester, inReviewList(find.text('History')));

      final size = await captureWindow(tester, 'review-keys-commits.dark');

      expect(size, desktopDrawing);
    },
  );
}
