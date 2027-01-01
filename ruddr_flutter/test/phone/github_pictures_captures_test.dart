import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/github_picture_drawings.dart';
import '../support/github_pictures.dart';
import '../support/github_tags.dart';
import '../support/phone_issues.dart';
import '../support/system.dart';

// GitHub's pictures that aren't there, captured (A813; design page 162's states `way`
// and `failed`), harbor's #6150 by the page's words, light and dark, for the
// coordinator to hold to it. Those that are there stand in
// `github_tags_captures_test.dart`'s.

/// Opens #6150 as page 162 draws it, both of its pictures on their way.
Future<void> openOnTheirWay(WidgetTester tester) => openLocalDatabaseOnPhone(
  tester,
  backendOfIssue(tideChartPost, comments: const [tideChartComment])
    ..onItsWay(chart)
    ..onItsWay(phoneShot),
  size: phoneScreen,
);

/// Opens it, GitHub having sent the second alone.
Future<void> openWithoutTheFirst(WidgetTester tester) async {
  final backend = backendOfIssue(
    tideChartPost,
    comments: const [tideChartComment],
  )..sends(phoneShot, phoneDrawn);
  final way = backend.onItsWay(chart);
  await openLocalDatabaseOnPhone(tester, backend, size: phoneScreen);
  await way.fails(tester, passes: true);
}

void main() {
  testWidgets(
    'Given #6150 in the words of design page 162, both pictures on their way, and the light theme, '
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnTheirWay(tester);

      final size = await captureWindow(tester, 'phone-github-pictures-way');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 in the words of design page 162, both pictures on their way, and the dark theme, '
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnTheirWay(tester);

      final size = await captureWindow(
        tester,
        'phone-github-pictures-way.dark',
      );

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 in the words of design page 162, its first picture not sent by GitHub, and the light theme, '
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithoutTheFirst(tester);

      final size = await captureWindow(tester, 'phone-github-pictures-failed');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given #6150 in the words of design page 162, its first picture not sent by GitHub, and the dark theme, '
    'when it opens on the phone and the screen is captured, '
    "then the capture is the size of the page's phone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWithoutTheFirst(tester);

      final size = await captureWindow(
        tester,
        'phone-github-pictures-failed.dark',
      );

      expect(size, phoneScreen);
    },
  );
}
