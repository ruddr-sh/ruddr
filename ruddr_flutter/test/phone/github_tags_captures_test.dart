import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/github_picture_drawings.dart';
import '../support/github_pictures.dart';
import '../support/github_tags.dart';
import '../support/motion.dart';
import '../support/phone_issues.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/system.dart';

// GitHub's words with none of their tags captured (L772; design page 162's
// `#phone`, its states `a` and `log`, by its own words and its pictures; A813),
// harbor's #6150 on the phone at the page's 412 × 861, light and dark, for the
// coordinator to hold to the page. The desktop's are test/shell's.

/// Opens #6150 as page 162 draws it.
Future<void> openTideChart(WidgetTester tester) async {
  await openLocalDatabaseOnPhone(
    tester,
    backendOfIssue(tideChartPost, comments: const [tideChartComment])
      ..sends(chart, chartDrawn)
      ..sends(phoneShot, phoneDrawn),
    size: phoneScreen,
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
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTideChart(tester);

      final size = await captureWindow(tester, 'phone-github-tags');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 in the words of design page 162, and the dark theme, '
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTideChart(tester);

      final size = await captureWindow(tester, 'phone-github-tags.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 open on the phone in the words of design page 162, and the light theme, '
    'when its log is opened and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTideChart(tester);
      await openLog(tester);

      final size = await captureWindow(tester, 'phone-github-tags-log');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 open on the phone in the words of design page 162, and the dark theme, '
    'when its log is opened and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTideChart(tester);
      await openLog(tester);

      final size = await captureWindow(tester, 'phone-github-tags-log.dark');

      expect(size, phoneScreen);
    },
  );
}
