import 'package:flutter/material.dart' show EditableText, Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show SiteKey, pageWebProvider;
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/app.dart';
import '../support/images.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import 'chat_pages_test.dart' show headingsAndRows;

// A web page by its address in the side panel (decisions.md, *Any page by
// its address*; L52), a live page (live.md, *Its head*; L105): a chat's
// artifact line opens it there, docked or given the window, its head the
// panel's: ‹ to the chat's pages, the page's title and its site, Back,
// dimmed with nowhere to go, Reload, and ⋯ for Forward, its address,
// copying it and Open in your browser; Ctrl+L turns the title into its
// address, which takes what you type. None of a page's controls. Escape
// and Pages go to the chat's pages (L62). The phone opens it as a live
// page too, on a screen of its own (A93).

/// How wide the window is.
double windowWidth(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// The address the head takes typed.
Finder get addressField => inLiveHead(find.byType(EditableText));

/// The head's button that says [label], with nothing to do while it is off.
IconButtonGhost headButton(WidgetTester tester, String label) =>
    tester.widget<IconButtonGhost>(
      inLiveHead(
        find.byWidgetPredicate(
          (widget) => widget is IconButtonGhost && widget.label == label,
        ),
      ),
    );

/// Clicks the head's button that says [label], and lets the view tell
/// where it went.
Future<void> clickHead(WidgetTester tester, String label) async {
  await tester.tap(inLiveHead(find.bySemanticsLabel(label)));
  await letPageSettle(tester);
}

/// Opens the head's ⋯.
Future<void> openMore(WidgetTester tester) => clickHead(tester, 'More');

/// The item of the head's open ⋯ that says [label].
MenuItem moreItem(WidgetTester tester, String label) => tester.widget<MenuItem>(
  find.byWidgetPredicate(
    (widget) => widget is MenuItem && widget.label == label,
  ),
);

void main() {
  group("Given Design pages with the artifact's line, on the desktop,", () {
    late FakePageWeb web;
    late OpenedLinks links;

    setUp(() {
      web = siteWeb()..siteTitles[ClaudeArtifact.url] = 'Flow map';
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
        "then the panel's head shows the page's title and its site, "
        'claude.ai.', (tester) async {
      await clickLine(tester);

      expect(
        [
          inLiveHead(find.text('Flow map')),
          inLiveHead(find.text('claude.ai')),
        ].map((text) => text.evaluate().length),
        [1, 1],
      );
    });

    testWidgets(
      'when its line is clicked, '
      "then, with nowhere on the site to go yet, Back is off, and ‹ goes to the chat's pages, its tip saying so (L62; live/p2 A).",
      (tester) async {
        await clickLine(tester);

        expect(inLiveHead(find.byTooltip('Back to Pages')), findsOneWidget);
        expect(
          [
            headButton(tester, 'Back to Pages').onPressed,
            headButton(tester, 'Back').onPressed,
          ],
          [isNotNull, isNull],
        );
      },
    );

    testWidgets('when its line is clicked and its ⋯ opened, '
        'then Forward is off, with nowhere to go.', (tester) async {
      await clickLine(tester);

      await openMore(tester);

      expect(moreItem(tester, 'Forward').onTap, isNull);
    });

    testWidgets('when its line is clicked and then ‹, '
        "then Design pages' list takes the web page's place.", (tester) async {
      await clickLine(tester);

      await clickHead(tester, 'Back to Pages');

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
      expect(find.byType(WebPagePane), findsNothing);
    });

    testWidgets('when its line is clicked and Escape is pressed, '
        "then Design pages' list takes the web page's place, as ‹ does.", (
      tester,
    ) async {
      await clickLine(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
      expect(find.byType(WebPagePane), findsNothing);
    });

    testWidgets('when its line is clicked and then ‹, '
        'then the list fades in within the motion limit.', (tester) async {
      await clickLine(tester);

      await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
      await tester.pump();
      await tester.pump(midMotion);
      final fading = opacityOf(tester, pagesList);
      await tester.pump(motionLimit - midMotion);

      expect(fading, inExclusiveRange(0, 1));
      expect(opacityOf(tester, pagesList), 1);
    });

    testWidgets(
      'when its line is clicked, its own link takes it to its share page, and Back is clicked, '
      'then the view goes back to the artifact, and Forward is on in its ⋯.',
      (tester) async {
        await clickLine(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);

        await clickHead(tester, 'Back');

        expect(web.shownSite.loads, [ClaudeArtifact.url]);
        await openMore(tester);
        expect(moreItem(tester, 'Forward').onTap, isNotNull);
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

    testWidgets('when its line is clicked and Open in your browser is '
        'clicked in its ⋯, '
        'then the artifact opens in your browser.', (tester) async {
      await clickLine(tester);
      await openMore(tester);

      await tester.tap(find.text('Open in your browser'));
      await letPageSettle(tester);

      expect(links.opened, [
        (ClaudeArtifact.url, LaunchMode.externalApplication),
      ]);
    });

    testWidgets(
      'when its line is clicked, its own link takes it to its share page, and Copy the address is clicked in its ⋯, '
      "then the share page's address is copied, from the same view.",
      (tester) async {
        final clipboard = fakeClipboard(tester);
        await clickLine(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);
        await openMore(tester);

        await tester.tap(find.text('Copy the address'));
        await letPageSettle(tester);

        expect(clipboard.text, '${ClaudeArtifact.shared}');
        expect(web.sites, hasLength(1));
      },
    );

    testWidgets('when its line is clicked and then Reload, '
        'then the view loads the artifact again.', (tester) async {
      await clickLine(tester);

      await clickHead(tester, 'Reload');

      expect(web.shownSite.reloads, 1);
    });

    testWidgets('when its line is clicked and Address… is clicked in its ⋯, '
        "then the head takes an address in place of its title, the artifact's, "
        'but for https.', (tester) async {
      await clickLine(tester);
      await openMore(tester);

      await tester.tap(find.text('Address…'));
      await letPageSettle(tester);

      expect(
        tester.widget<EditableText>(addressField).controller.text,
        'claude.ai/code/artifact/8d0c4f1e-2b7a-4c55-9e1d-3f6a0b2c7d90',
      );
      expect(inLiveHead(find.text('Flow map')), findsNothing);
    });

    testWidgets(
      'when its line is clicked, Ctrl+L pressed in its page, an address typed, and Enter pressed, '
      'then the view loads that address, over https, the title back in the head.',
      (tester) async {
        await clickLine(tester);
        web.shownSite.press(SiteKey.address);
        await letPageSettle(tester);
        await tester.enterText(addressField, 'example.com/review');

        await tester.testTextInput.receiveAction(TextInputAction.go);
        await letPageSettle(tester);

        expect(
          web.shownSite.loads.last,
          Uri.parse('https://example.com/review'),
        );
        expect(addressField, findsNothing);
      },
    );

    testWidgets(
      'when its line is clicked, Address… clicked in its ⋯, an address typed, and Escape pressed, '
      'then the title is back in the head, and the view stays.',
      (tester) async {
        await clickLine(tester);
        await openMore(tester);
        await tester.tap(find.text('Address…'));
        await letPageSettle(tester);
        await tester.enterText(addressField, 'example.com/review');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(inLiveHead(find.text('Flow map')), findsOneWidget);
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

  testWidgets(
    "Given Design pages with the artifact's line, on the phone, "
    'when its line is tapped, '
    "then the artifact loads in the app, as a live page, not in Chrome's tab.",
    (tester) async {
      final links = OpenedLinks();
      final web = siteWeb();
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: artifactBackend(),
        overrides: [links.override, pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, PagesPage.chat.id);

      await tester.tap(artifactLine);
      await letPageSettle(tester);

      expect(web.shownSite.loads, [ClaudeArtifact.url]);
      expect(links.opened, isEmpty);
    },
  );
}
