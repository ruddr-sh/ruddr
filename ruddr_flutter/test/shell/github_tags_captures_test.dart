import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/github_picture_drawings.dart';
import '../support/github_pictures.dart';
import '../support/github_tags.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart' show startOnIssues;
import '../support/motion.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/system.dart';
import '../support/unposted.dart';

// GitHub's words with none of their tags captured (L772; design page 162's
// first state, `a`, and `log`, by its own words and its pictures; A813), harbor's
// #6150 at the page's 1280 × 800, light and dark, for the coordinator to hold to the
// page, and the card that asks before a reply goes (L778). The phone's are
// test/phone's.

/// Opens #6150 as page 162 draws it.
Future<void> openTideChart(WidgetTester tester) async {
  await openLocalDatabase(
    tester,
    backendOfIssue(tideChartPost, comments: const [tideChartComment])
      ..sends(chart, chartDrawn)
      ..sends(phoneShot, phoneDrawn),
  );
  // Their shapes are read, then drawn.
  await settle(tester);
}

/// Opens the fold its log is in.
Future<void> openLog(WidgetTester tester) async {
  await tester.tap(inIssue(find.text('What the log says', findRichText: true)));
  await settle(tester);
}

void main() {
  testWidgets(
    'Given #6150 in the words of design page 162, and the light theme, '
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTideChart(tester);

      final size = await captureWindow(tester, 'github-tags');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given #6150 in the words of design page 162, and the dark theme, '
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTideChart(tester);

      final size = await captureWindow(tester, 'github-tags.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given #6150 open in the words of design page 162, and the light theme, '
    'when its log is opened and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTideChart(tester);
      await openLog(tester);

      final size = await captureWindow(tester, 'github-tags-log');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given #6150 open in the words of design page 162, and the dark theme, '
    'when its log is opened and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTideChart(tester);
      await openLog(tester);

      final size = await captureWindow(tester, 'github-tags-log.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's Unposted, Post reply…'s card open on your reply to #5921, which names a key and holds a fold, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborUnposted.backend();
      await backend.replyToIssue(
        MadeUp.harbor.id,
        5921,
        'Press <kbd>Ctrl</kbd> <kbd>C</kbd> twice, as #6150 says, and the '
        'berth goes.\n\n'
        '<details><summary>What the log says</summary>\n\n'
        'It waits.\n\n'
        '</details>',
      );
      await startOnIssues(tester, backend);
      await chooseTab(tester, 'Unposted');
      await clickInHover(tester, 5921, 'Post reply…');

      final size = await captureWindow(tester, 'github-tags-post-reply');

      expect(size, desktopDrawing);
    },
  );
}
