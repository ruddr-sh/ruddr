import 'package:flutter/material.dart' show EditableText, Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/app.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import 'chat_pages_test.dart' show headingsAndRows;

// A web page by its address in the side panel (decisions.md, *Any page by
// its address*; L52): a chat's artifact line opens it there, docked or
// given the window, a browser on purpose, as the shell page's `d-artifacts`
// draws it: back, forward and reload, the address in its field, which
// takes what you type, and Open in your browser, over the site's own page,
// with none of a page's controls; the panel's head names the chat it came
// from. Back, once the site can't go back, and Pages go to the chat's
// pages (L62). The phone opens it in a Chrome tab inside the app.

/// How wide the window is.
double windowWidth(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// The web page's address field.
Finder get addressField => inWebPage(find.byType(EditableText));

/// The bar's button that says [label], with nothing to do while it is off.
IconButtonGhost barButton(WidgetTester tester, String label) =>
    tester.widget<IconButtonGhost>(
      inWebPage(
        find.byWidgetPredicate(
          (widget) => widget is IconButtonGhost && widget.label == label,
        ),
      ),
    );

/// Clicks the bar's button that says [label], and lets the view tell where
/// it went.
Future<void> clickBar(WidgetTester tester, String label) async {
  await tester.tap(inWebPage(find.bySemanticsLabel(label)));
  await letPageSettle(tester);
}

void main() {
  group("Given Design pages with the artifact's line, on the desktop,", () {
    late FakePageWeb web;
    late OpenedLinks links;

    setUp(() {
      web = siteWeb();
      links = OpenedLinks();
    });

    /// Starts the app on Design pages and clicks the artifact's line.
    Future<void> clickLine(WidgetTester tester) async {
      await startWithPage(
        tester,
        artifactBackend(),
        web,
        overrides: [links.override],
      );
      await tester.tap(artifactLine);
      await letPageSettle(tester);
    }

    testWidgets('when its line is clicked, '
        'then the side panel loads the artifact by its address.', (
      tester,
    ) async {
      await clickLine(tester);

      expect(web.shownSite.loads, [ClaudeArtifact.url]);
    });

    testWidgets('when its line is clicked, '
        'then the web page lies docked beside the chat, '
        'laid out as wide as the panel.', (tester) async {
      await clickLine(tester);

      final panel = tester.getSize(find.byType(SidePanelView)).width;
      expect(panel, lessThan(windowWidth(tester) / 2));
      expect(web.shownSite.sizes.last.width, panel);
    });

    testWidgets('when its line is clicked, '
        "then the field shows the artifact's address, but for https.", (
      tester,
    ) async {
      await clickLine(tester);

      expect(
        inWebPage(
          find.text(
            'claude.ai/code/artifact/8d0c4f1e-2b7a-4c55-9e1d-3f6a0b2c7d90',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when its line is clicked, '
      "then, with nowhere on the site to go yet, Back goes to the chat's pages, its tip saying so, and Forward is off (L62).",
      (tester) async {
        await clickLine(tester);

        expect(inWebPage(find.byTooltip('Back to Pages')), findsOneWidget);
        expect(
          [
            barButton(tester, 'Back to Pages').onPressed,
            barButton(tester, 'Forward').onPressed,
          ],
          [isNotNull, isNull],
        );
      },
    );

    testWidgets('when its line is clicked and then Back, '
        "then Design pages' list takes the web page's place.", (tester) async {
      await clickLine(tester);

      await clickBar(tester, 'Back to Pages');

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
      expect(find.byType(WebPagePane), findsNothing);
    });

    testWidgets('when its line is clicked and Escape is pressed, '
        "then Design pages' list takes the web page's place, as Back's does.", (
      tester,
    ) async {
      await clickLine(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
      expect(find.byType(WebPagePane), findsNothing);
    });

    testWidgets('when its line is clicked and then Back, '
        'then the list fades in within the motion limit.', (tester) async {
      await clickLine(tester);

      await tester.tap(inWebPage(find.bySemanticsLabel('Back to Pages')));
      await tester.pump();
      await tester.pump(midMotion);
      final fading = opacityOf(tester, pagesList);
      await tester.pump(motionLimit - midMotion);

      expect(fading, inExclusiveRange(0, 1));
      expect(opacityOf(tester, pagesList), 1);
    });

    testWidgets(
      'when its line is clicked, its own link takes it to its share page, and Back is clicked twice, '
      "then Design pages' list takes the web page's place.",
      (tester) async {
        await clickLine(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);

        await clickBar(tester, 'Back');
        // Back on the artifact, the site can't go back, and Back says so.
        await clickBar(tester, 'Back to Pages');

        expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
        expect(find.byType(WebPagePane), findsNothing);
      },
    );

    testWidgets('when its line is clicked and then Pages, '
        "then Design pages' list takes the web page's place.", (tester) async {
      await clickLine(tester);

      await tester.tap(pagesButton);
      await letPageSettle(tester);

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
      expect(find.byType(WebPagePane), findsNothing);
    });

    testWidgets('when its line is clicked, '
        "then the panel's head names Pages, where it opened.", (tester) async {
      await clickLine(tester);

      expect(panelNamed('Pages'), findsOneWidget);
    });

    testWidgets('when its line is clicked, '
        "then the panel's head names the chat it came from, as "
        'herdr · Design pages.', (tester) async {
      await clickLine(tester);

      expect(
        find.descendant(
          of: find.byType(SidePanelView),
          matching: find.text('herdr · Design pages'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when its line is clicked, '
        "then none of a page's controls shows: no Note, Threads or Seen.", (
      tester,
    ) async {
      await clickLine(tester);

      expect(find.byType(PagePane), findsNothing);
      expect(
        [
          find.text('Note'),
          find.text('Seen'),
          find.byWidgetPredicate(
            (widget) => widget is Tooltip && widget.message == 'Threads',
          ),
        ].map((control) => control.evaluate().length),
        [0, 0, 0],
      );
    });

    testWidgets('when its line is clicked and then Open in your browser, '
        'then the artifact opens in your browser.', (tester) async {
      await clickLine(tester);

      await clickBar(tester, 'Open in your browser');

      expect(links.opened, [
        (ClaudeArtifact.url, LaunchMode.externalApplication),
      ]);
    });

    testWidgets(
      'when its line is clicked and its own link takes it to its share page, '
      "then the field shows the share page's address, in the same view.",
      (tester) async {
        await clickLine(tester);

        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);

        expect(
          inWebPage(find.text('${ClaudeArtifact.shared}'.substring(8))),
          findsOneWidget,
        );
        expect(web.sites, hasLength(1));
      },
    );

    testWidgets(
      'when its line is clicked, its own link takes it to its share page, and Back is clicked, '
      "then the field shows the artifact's address again, and Forward is on.",
      (tester) async {
        await clickLine(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);

        await clickBar(tester, 'Back');

        expect(
          inWebPage(find.text('${ClaudeArtifact.url}'.substring(8))),
          findsOneWidget,
        );
        expect(barButton(tester, 'Forward').onPressed, isNotNull);
      },
    );

    testWidgets('when its line is clicked and then Reload, '
        'then the view loads the artifact again.', (tester) async {
      await clickLine(tester);

      await clickBar(tester, 'Reload');

      expect(web.shownSite.reloads, 1);
    });

    testWidgets(
      'when its line is clicked, an address is typed into its field, and Enter is pressed, '
      'then the view loads that address, over https.',
      (tester) async {
        await clickLine(tester);
        await tester.enterText(addressField, 'example.com/review');

        await tester.testTextInput.receiveAction(TextInputAction.go);
        await letPageSettle(tester);

        expect(
          web.shownSite.loads.last,
          Uri.parse('https://example.com/review'),
        );
      },
    );

    testWidgets(
      'when its line is clicked, an address is typed into its field, and Escape is pressed, '
      "then the field shows the artifact's address again, and the view stays.",
      (tester) async {
        await clickLine(tester);
        await tester.enterText(addressField, 'example.com/review');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          inWebPage(find.text('${ClaudeArtifact.url}'.substring(8))),
          findsOneWidget,
        );
        expect(web.shownSite.loads, [ClaudeArtifact.url]);
      },
    );

    testWidgets('when its line is clicked and then Expand, '
        'then the web page is laid out as wide as the window.', (tester) async {
      await clickLine(tester);

      await tester.tap(find.bySemanticsLabel('Expand'));
      await letPageSettle(tester);

      expect(web.shownSite.sizes.last.width, windowWidth(tester));
    });
  });

  testWidgets("Given Design pages with the artifact's line, on the phone, "
      'when its line is tapped, '
      'then the artifact opens in a Chrome tab inside the app.', (
    tester,
  ) async {
    final links = OpenedLinks();
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: artifactBackend(),
      overrides: [links.override],
    );
    await showChat(tester, PagesPage.chat.id);

    await tester.tap(artifactLine);
    await tester.pump();

    expect(links.opened, [(ClaudeArtifact.url, LaunchMode.inAppBrowserView)]);
  });
}
