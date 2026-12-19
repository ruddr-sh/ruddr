import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/head_beside_page_test.dart' show headButton, widgetTests;
import '../shell/new_page_test.dart' show drift, testing;
import '../shell/page_bar_test.dart' show openAtLeast;
import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'page_bar_test.dart' show showFoldedSites;

// The panel's head at its least and at the drawn docked width (L452;
// page-bar/p1 A; web-nav/p2 D), captured for the As built of design page
// 61's narrow panel: the page's title keeps its first letter, + and the
// page's tools in ⋯, Expand and ✕ whole; and docked in a full-HD window, +
// in ⋯ before the title is cut, Threads in the head.

/// Opens the decisions page at v2, changed since the v1 you saw, docked in
/// Design pages, its panel at its least, in a desktop window with another
/// build installed, in [brightness], and opens its head's ⋯.
Future<void> showLeastMore(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openAtLeast(
    tester,
    PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
      view: PagesPage.v2,
    ),
    FakePageWeb(),
    update: true,
  );
  await tester.tap(headButton('More'));
  await letPageSettle(tester);
}

/// Opens the decisions page docked in Design pages in a full-HD window, in
/// [brightness].
Future<void> showDocked(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    PagesPage.backend(),
    FakePageWeb(),
    frame: FakeFrame(),
    size: wideWindow,
  );
  await openPageIn(tester);
}

void main() {
  testWidgets(
    'Given the decisions page at v2, changed since the v1 you saw, docked in Design pages, its panel at its least, in a desktop window with another build installed, its head\'s ⋯ open, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showLeastMore(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'l452/least-more.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given the decisions page at v2, changed since the v1 you saw, docked in Design pages, its panel at its least, in a desktop window with another build installed, its head\'s ⋯ open, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showLeastMore(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'l452/least-more.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, in a desktop window with another build installed, the page on screen, its head's ⋯ open, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.light,
        sites: [drift, testing, widgetTests],
        reopen: true,
      );

      expect(
        await captureWindow(tester, 'l452/least-three-sites.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, in a desktop window with another build installed, the page on screen, its head's ⋯ open, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.dark,
        sites: [drift, testing, widgetTests],
        reopen: true,
      );

      expect(
        await captureWindow(tester, 'l452/least-three-sites.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given the decisions page docked in Design pages in a full-HD window, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      await showDocked(tester, Brightness.light);

      expect(await captureWindow(tester, 'l452/docked.light'), wideWindow);
    },
  );

  testWidgets(
    'Given the decisions page docked in Design pages in a full-HD window, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      await showDocked(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l452/docked.dark'), wideWindow);
    },
  );
}
