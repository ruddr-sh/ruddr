import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../shell/head_beside_page_test.dart'
    show clickPageTitle, headButton, openBeside, widgetTests;
import '../shell/new_page_test.dart' show drift, testing;
import '../shell/page_title_test.dart' show markdownBackend;
import '../support/app.dart' show FakeFrame, FakeInstall, runningBuild;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/system.dart';

// A page's bar naming it once (page-bar/p1 A), captured at the window's
// size for design page 61's A (fidelity/p2 D): a page in Ruddr's own
// folder given the window, its title and its version, the mouse resting on
// its title, whose tip names the chat that holds it and its file; and the
// panel at its least, its version whole, Threads as its icon and ⋯ holding
// Seen, the notes' switch and Note (live.md, the narrow panel), ⋯ shut and
// open.

/// Opens the decisions page docked in Design pages, its panel at its least,
/// in [brightness], with [sites] open from its links, with another build
/// installed while [reopen], then shows the page and opens its head's ⋯,
/// which holds what the head folded (L361).
Future<void> showFoldedSites(
  WidgetTester tester,
  Brightness brightness, {
  required List<Uri> sites,
  required bool reopen,
}) async {
  setSystemBrightness(tester, brightness);
  await openBeside(
    tester,
    sites,
    expanded: false,
    frame: FakeFrame(
      sideWidths: const SideWidths(panel: SideWidths.panelLeast),
    ),
    overrides: reopen
        ? runningBuild('b1', install: FakeInstall(build: 'b2'))
        : const [],
  );
  await clickPageTitle(tester);
  await tester.tap(headButton('More'));
  await letPageSettle(tester);
}

/// Opens the Markdown page at [file], headed [heading], given the window,
/// in a desktop window as big as the design pages draw it, in
/// [brightness], and rests the mouse on its title.
Future<void> showTip(
  WidgetTester tester,
  Brightness brightness, {
  required String file,
  required String heading,
}) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    markdownBackend(file: file, drawn: '$file.html', heading: heading),
    FakePageWeb(),
    frame: FakeFrame(),
  );
  await openPageExpanded(tester);
  await restMouseOn(tester, inPageBar(find.text(heading)));
}

void main() {
  testWidgets(
    "Given the page .ruddr/pages/how-a-decision-opens.md, a Markdown page in Ruddr's own folder headed How a decision opens, given the window in Design pages, the mouse resting on its title, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showTip(
        tester,
        Brightness.light,
        file: '.ruddr/pages/how-a-decision-opens.md',
        heading: 'How a decision opens',
      );

      expect(
        await captureWindow(tester, 'a229/bar.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the page .ruddr/pages/how-a-decision-opens.md, a Markdown page in Ruddr's own folder headed How a decision opens, given the window in Design pages, the mouse resting on its title, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showTip(
        tester,
        Brightness.dark,
        file: '.ruddr/pages/how-a-decision-opens.md',
        heading: 'How a decision opens',
      );

      expect(await captureWindow(tester, 'a229/bar.1280.dark'), desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page at v2, changed since the v1 you saw, docked in Design pages, its panel at its least, in a desktop window with another build installed, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        FakePageWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await openPageIn(tester);

      expect(
        await captureWindow(tester, 'a229/least.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page at v2, changed since the v1 you saw, docked in Design pages, its panel at its least, in a desktop window with another build installed, its head's ⋯ open, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        FakePageWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await openPageIn(tester);
      await tester.tap(headButton('More'));
      await letPageSettle(tester);

      expect(
        await captureWindow(tester, 'a229/least-more.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, the page on screen, its head's ⋯ open, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.light,
        sites: [drift, testing, widgetTests],
        reopen: false,
      );

      expect(
        await captureWindow(tester, 'l361/least-three-sites.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, the page on screen, its head's ⋯ open, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.dark,
        sites: [drift, testing, widgetTests],
        reopen: false,
      );

      expect(
        await captureWindow(tester, 'l361/least-three-sites.1280.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, in a desktop window with another build installed, the page on screen, its head's ⋯ open, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.light,
        sites: [drift],
        reopen: true,
      );

      expect(
        await captureWindow(tester, 'l361/least-reopen-site.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, in a desktop window with another build installed, the page on screen, its head's ⋯ open, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFoldedSites(
        tester,
        Brightness.dark,
        sites: [drift],
        reopen: true,
      );

      expect(
        await captureWindow(tester, 'l361/least-reopen-site.1280.dark'),
        desktopDrawing,
      );
    },
  );
}
