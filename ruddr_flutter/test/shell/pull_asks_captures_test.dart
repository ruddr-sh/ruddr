import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// A PR's review from its row, and Ask an agent's sheet, captured (A392;
// design page 98 v8), at the page's 1280 × 800, light and dark, for the
// coordinator to draw their As built from: the sheet from the row's
// hover, New reviewer's card open in it, the review where the lane was
// with Ask an agent in its head, its sheet with a note of yours going, and
// the lane after Start reviewer, with its toast.

void main() {
  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the light theme, "
    "when Ask an agent on PR #5602's row is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-ask');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the dark theme, "
    "when Ask an agent on PR #5602's row is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-ask.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the light theme, "
    "when Ask an agent on PR #5602's row is clicked, New reviewer is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'project-prs-ask-reviewer');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the dark theme, "
    "when Ask an agent on PR #5602's row is clicked, New reviewer is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'project-prs-ask-reviewer.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the light theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (github-prs/p3 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the dark theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (github-prs/p3 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the light theme, "
    "when Ask an agent on PR #5602's row is clicked, New reviewer is clicked, Start reviewer is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New reviewer');
      await clickInSheet(tester, 'Start reviewer');

      final size = await captureWindow(tester, 'project-prs-started');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, and the dark theme, "
    "when Ask an agent on PR #5602's row is clicked, New reviewer is clicked, Start reviewer is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (A392).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New reviewer');
      await clickInSheet(tester, 'Start reviewer');

      final size = await captureWindow(tester, 'project-prs-started.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the light theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'project-prs-review-ask');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the dark theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'project-prs-review-ask.dark');

      expect(size, desktopDrawing);
    },
  );
}
