import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ask_fields.dart';
import '../support/captures.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// A PR's review from its row, and Ask an agent's sheet, captured (A392;
// design page 98 v8), at the page's 1280 × 800, light and dark, for the
// coordinator to draw their As built from: the sheet from the row's
// hover, New reviewer's card open in it, the review beside the lane
// with Ask an agent in its head, its sheet with a note of yours going, and
// the lane after Start reviewer, with its toast; the sheet over the
// button of the lane's lowest row, its card open (A429); and the line after
// your notes changed, and emptied (A675).

/// Larger desktop windows than the drawing's.
const _wide = Size(1600, 900);
const _widest = Size(1920, 1080);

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
    'then the capture, its review beside the lane, is the size of a desktop drawing (github-prs/p3 A; A659).',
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
    'then the capture, its review beside the lane, is the size of a desktop drawing (github-prs/p3 A; A659).',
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

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the light theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked, the line under the ask changed to Fix what each note says. Ask me before you touch the tests. and the window is captured, "
    'then the capture is the size of a desktop drawing (A675).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(
        tester,
        lineFieldIn(askSheet),
        'Fix what each note says. Ask me before you touch the tests.',
      );

      final size = await captureWindow(
        tester,
        'project-prs-review-ask-changed',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the dark theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked, the line under the ask changed to Fix what each note says. Ask me before you touch the tests. and the window is captured, "
    'then the capture is the size of a desktop drawing (A675).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(
        tester,
        lineFieldIn(askSheet),
        'Fix what each note says. Ask me before you touch the tests.',
      );

      final size = await captureWindow(
        tester,
        'project-prs-review-ask-changed.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the light theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked, the line under the ask emptied and the window is captured, "
    'then the capture is the size of a desktop drawing (A675).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(tester, lineFieldIn(askSheet), '');

      final size = await captureWindow(
        tester,
        'project-prs-review-ask-emptied',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, and the dark theme, "
    "when PR #5602's row is clicked, Ask an agent in its review's head is clicked, the line under the ask emptied and the window is captured, "
    'then the capture is the size of a desktop drawing (A675).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(thread: [HarborAsk.note]));
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(tester, lineFieldIn(askSheet), '');

      final size = await captureWindow(
        tester,
        'project-prs-review-ask-emptied.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #6128's row at the foot of its lane, and the light theme, "
    'when Ask an agent on it is clicked, New reviewer is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A429).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(alsoFrom: 6128));
      await askFromRow(tester, 6128);
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'project-prs-ask-low');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #6128's row at the foot of its lane, and the dark theme, "
    'when Ask an agent on it is clicked, New reviewer is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A429).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(alsoFrom: 6128));
      await askFromRow(tester, 6128);
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'project-prs-ask-low.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window 1,600 by 900, PR #5602's review yet to open, and the light theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture, its review beside the lane, is 1,600 by 900 (A659).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(), window: _wide);
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review.1600');

      expect(size, _wide);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window 1,600 by 900, PR #5602's review yet to open, and the dark theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture, its review beside the lane, is 1,600 by 900 (A659).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(), window: _wide);
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review.1600.dark');

      expect(size, _wide);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window 1,920 by 1,080, PR #5602's review yet to open, and the light theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture, its review beside the lane, is 1,920 by 1,080 (A659).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend(), window: _widest);
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review.1920');

      expect(size, _widest);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window 1,920 by 1,080, PR #5602's review yet to open, and the dark theme, "
    "when PR #5602's row is clicked and the window is captured, "
    'then the capture, its review beside the lane, is 1,920 by 1,080 (A659).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend(), window: _widest);
      await openPullFromRow(tester, 5602);

      final size = await captureWindow(tester, 'project-prs-review.1920.dark');

      expect(size, _widest);
    },
  );
}
