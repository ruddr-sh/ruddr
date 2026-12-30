import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/live_glance.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart' show SiteLife;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LiveSiteView;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/calls.dart' show containerOf;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'head_beside_page_test.dart' show siteOnScreen, siteTab;
import 'new_page_test.dart' show drift, livePagesOf, testing, transactions;
import 'up_one_level_test.dart' show pressEscape;

// A site's clicks (live.md, *Round 2: the head beside the page*; web-nav/p3
// A; design page 50, rules 8 and 11): a middle click on a link opens it in
// a new tab behind the one on screen, a window the page asks for opens in a
// new tab in front, never in place, and a middle click on a tab closes it.
// Shift+click on a link opens it in a Glance over the panel, the page under
// it dimmed, which ✕, Escape or a click outside close, and Open as a tab
// makes a tab of. The page's own lines, which tell the app of such a click,
// run in headless Chromium (site_links_test).

/// Starts on Design pages, opens drift and Flutter's testing docs from its
/// chat's links, each titled as its site tells it, and shows drift again
/// from its tab.
Future<FakePageWeb> openDriftBeforeTesting(WidgetTester tester) async {
  final web = siteWeb()
    ..siteTitles.addAll({
      drift: 'drift',
      testing: 'Testing Flutter apps',
      transactions: 'Transactions',
    });
  await startWithPage(tester, PagesPage.backend(), web);
  await openLink(tester, drift);
  await openLink(tester, testing);
  await tester.tap(siteTab('drift'));
  await letPageSettle(tester);
  return web;
}

/// The site's surface that loaded [url] first.
FakeSiteSurface surfaceAt(FakePageWeb web, Uri url) =>
    web.sites.firstWhere((site) => site.loads.contains(url));

/// The Glance's box over the panel.
final glanceBox = find.byWidgetPredicate(
  (widget) =>
      widget is Semantics && widget.properties.label == LiveGlanceOver.label,
);

/// The Glance's button that says [label].
Finder glanceButton(String label) =>
    find.descendant(of: glanceBox, matching: find.bySemanticsLabel(label));

/// Where a site's Glance stands, over the panel's body: the site's own, never
/// that of a page of Ruddr's beside it, empty while a site asks (A727).
final siteGlanceOver = find.byWidgetPredicate(
  (widget) => widget is LiveGlanceOver && widget.over == GlanceOver.site,
);

/// Where drift's page asks for a Glance from: a point in the panel's body,
/// a link's, near its top left.
Offset linkPoint(WidgetTester tester) =>
    tester.getTopLeft(siteGlanceOver) + const Offset(120, 90);

/// Clicks drift's page at [at], as on a link there: the app hears the
/// pointer go up over the view.
Future<void> clickDriftAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pump();
}

/// Has drift's page ask for a Glance of the transactions page, as Shift+click
/// on its link at [linkPoint] does, and waits out what that moves.
Future<void> glanceAtTransactions(WidgetTester tester, FakePageWeb web) async {
  await clickDriftAt(tester, linkPoint(tester));
  surfaceAt(web, drift).asks(SiteLink(transactions, LinkWay.glance));
  await letPageSettle(tester);
}

/// The life of the site view that shows [surface].
SiteLife lifeOf(WidgetTester tester, FakeSiteSurface surface) => tester
    .widget<LiveSiteView>(
      find.byWidgetPredicate(
        (widget) => widget is LiveSiteView && widget.life.surface == surface,
      ),
    )
    .life;

/// Whether the live page at [url] is asleep.
bool asleepAt(WidgetTester tester, Uri url) => ProviderScope.containerOf(
  tester.element(siteGlanceOver),
).read(livePagesProvider).pages.singleWhere((page) => page.url == url).asleep;

/// Where [rect] stands once [from] is put back where the Glance grows from
/// or folds to, as a box [whole] scaled about [from] stands: zero for one
/// that grows or folds about [from] itself.
double offAbout(Rect rect, Rect whole, Offset from) {
  final scale = rect.width / whole.width;
  return (rect.topLeft - (from + (whole.topLeft - from) * scale)).distance;
}

/// Rests the pointer on the Glance's edge, and waits out what it opens.
Future<void> restOnGlanceEdge(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(
    location: tester.getTopLeft(glanceBox) + const Offset(200, 3),
  );
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given drift and Flutter's testing docs open from Design pages' links, drift on screen again,",
    () {
      testWidgets(
        "when drift's page asks to open its transactions page behind, as a middle click on its link does, "
        "then the transactions page's tab stands right after drift's, drift still on screen.",
        (tester) async {
          final web = await openDriftBeforeTesting(tester);

          surfaceAt(web, drift).asks(SiteLink(transactions, LinkWay.behind));
          await letPageSettle(tester);

          expect(
            {'tabs': livePagesOf(tester), 'on screen': siteOnScreen(tester)},
            {
              'tabs': [drift, transactions, testing],
              'on screen': drift,
            },
          );
        },
      );

      testWidgets(
        "when drift's page asks to open Flutter's testing docs behind, as a middle click on its link does, "
        "then a second tab of the testing docs stands right after drift's, drift still on screen.",
        (tester) async {
          final web = await openDriftBeforeTesting(tester);

          surfaceAt(web, drift).asks(SiteLink(testing, LinkWay.behind));
          await letPageSettle(tester);

          expect(
            {'tabs': livePagesOf(tester), 'on screen': siteOnScreen(tester)},
            {
              'tabs': [drift, testing, testing],
              'on screen': drift,
            },
          );
        },
      );

      testWidgets(
        "when drift's page asks to open its transactions page behind, and it stays out of sight for as long as a page stays awake away, "
        'then the transactions page is asleep.',
        (tester) async {
          final web = await openDriftBeforeTesting(tester);

          surfaceAt(web, drift).asks(SiteLink(transactions, LinkWay.behind));
          await letPageSettle(tester);
          await tester.pump(LiveLimits.away);
          await letPageSettle(tester);

          expect(asleepAt(tester, transactions), isTrue);
        },
      );

      testWidgets(
        "when drift's page asks for a new window at its transactions page, as a link to _blank does, "
        "then the transactions page's tab stands right after drift's, on screen, in the window drift's page asked for, "
        'and neither view loads it itself.',
        (tester) async {
          final web = await openDriftBeforeTesting(tester);

          surfaceAt(
            web,
            drift,
          ).asks(SiteLink(transactions, LinkWay.front, window: 7));
          await letPageSettle(tester);

          expect(
            {
              'tabs': livePagesOf(tester),
              'on screen': siteOnScreen(tester),
              'window': web.sites.last.window,
              'loads': [for (final site in web.sites) site.loads],
            },
            {
              'tabs': [drift, transactions, testing],
              'on screen': transactions,
              'window': 7,
              'loads': [
                [drift],
                [testing],
                <Uri>[],
              ],
            },
          );
        },
      );

      testWidgets("when the testing docs' tab is middle-clicked, "
          'then its tab closes, drift still on screen.', (tester) async {
        await openDriftBeforeTesting(tester);

        await tester.tap(
          siteTab('Testing Flutter apps'),
          buttons: kMiddleMouseButton,
          kind: PointerDeviceKind.mouse,
        );
        await letPageSettle(tester);

        expect(
          {'tabs': livePagesOf(tester), 'on screen': siteOnScreen(tester)},
          {
            'tabs': [drift],
            'on screen': drift,
          },
        );
      });

      testWidgets(
        "when drift's page asks for a Glance of its transactions page, as Shift+click on its link does, "
        'then the Glance stands over the panel with the transactions page loaded in it, its bar a thin edge with no buttons, drift still on screen under it and no tab added.',
        (tester) async {
          final web = await openDriftBeforeTesting(tester);

          await glanceAtTransactions(tester, web);

          expect(
            {
              'glance': glanceBox.hitTestable().evaluate().length,
              'bar': glanceButton(LiveGlanceOver.closeLabel).evaluate().length,
              'loads': web.sites.last.loads,
              'tabs': livePagesOf(tester),
              'on screen': siteOnScreen(tester),
            },
            {
              'glance': 1,
              'bar': 0,
              'loads': [transactions],
              'tabs': [drift, testing],
              'on screen': drift,
            },
          );
        },
      );

      testWidgets(
        "when drift's page is clicked on a link near the body's top left, and asks for a Glance of its transactions page, as Shift+click on that link does, "
        'then the Glance grows from that link, which stands still as it grows, and stands whole within its limit.',
        (tester) async {
          final web = await openDriftBeforeTesting(tester);
          final from = linkPoint(tester);

          await clickDriftAt(tester, from);
          surfaceAt(web, drift).asks(SiteLink(transactions, LinkWay.glance));
          // Its page's word comes, then the Glance's first frame.
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(glanceBox);
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(glanceBox);
          await letPageSettle(tester);
          final whole = tester.getRect(glanceBox);

          expect(
            (
              smaller: midway.width < whole.width,
              aboutTheLink: offAbout(midway, whole, from) < 1,
              atLimit: atLimit == whole,
            ),
            (smaller: true, aboutTheLink: true, atLimit: true),
          );
        },
      );
    },
  );

  group("Given drift and Flutter's testing docs open from Design pages' links, drift on screen again, "
      'and a Glance of its transactions page asked for over it,', () {
    testWidgets(
      'when the pointer rests on its edge, '
      "then its bar shows the transactions page's title, drift's site, Open as a tab and ✕.",
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);

        await restOnGlanceEdge(tester);

        expect(
          {
            'title': find
                .descendant(of: glanceBox, matching: find.text('Transactions'))
                .hitTestable()
                .evaluate()
                .length,
            'site': find
                .descendant(
                  of: glanceBox,
                  matching: find.text('drift.simonbinder.eu'),
                )
                .hitTestable()
                .evaluate()
                .length,
            'as a tab': glanceButton(
              LiveGlanceOver.tabLabel,
            ).hitTestable().evaluate().length,
            '✕': glanceButton(
              LiveGlanceOver.closeLabel,
            ).hitTestable().evaluate().length,
          },
          {'title': 1, 'site': 1, 'as a tab': 1, '✕': 1},
        );
      },
    );

    testWidgets('when the pointer rests on its edge, '
        "then its bar shows ✕ only once a hover's wait has passed.", (
      tester,
    ) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);
      final close = glanceButton(LiveGlanceOver.closeLabel);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(
        location: tester.getTopLeft(glanceBox) + const Offset(200, 3),
      );
      // Halfway, in two frames, so that what would open at once has moved.
      final quarter = Motion.hoverDelay ~/ 4;
      await tester.pump(quarter);
      await tester.pump(quarter);
      final halfway = close.evaluate().length;
      await tester.pump(Motion.hoverDelay - quarter * 2);
      await letPageSettle(tester);

      expect(
        (halfway: halfway, rested: close.evaluate().length),
        (halfway: 0, rested: 1),
      );
    });

    testWidgets(
      "when the pointer rests on its edge for half a hover's wait, its page's title comes, "
      'and the pointer moves 1 px and rests there for the other half, '
      'then its bar shows ✕ as the wait ends.',
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final edge = tester.getTopLeft(glanceBox) + const Offset(200, 3);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: edge);
        await tester.pump(Motion.hoverDelay ~/ 2);
        surfaceAt(
          web,
          transactions,
        ).go(transactions, title: 'Transactions loaded');
        // The frames its title takes to reach its bar.
        await tester.pump();
        await tester.pump();
        await mouse.moveTo(edge.translate(1, 0));
        await tester.pump(Motion.hoverDelay - Motion.hoverDelay ~/ 2);
        // The frame its bar starts opening in, then its opening.
        await tester.pump();
        await tester.pump(Motion.full.short);

        expect(glanceButton(LiveGlanceOver.closeLabel), findsOneWidget);
      },
    );

    testWidgets('when the pointer rests on its edge and its ✕ is clicked, '
        'then it closes, its view let go, drift on screen.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);
      final glanced = web.sites.last;

      await restOnGlanceEdge(tester);
      await tester.tap(glanceButton(LiveGlanceOver.closeLabel));
      await letPageSettle(tester);

      expect(
        {
          'glance': glanceBox.evaluate().length,
          'let go': glanced.disposed,
          'on screen': siteOnScreen(tester),
        },
        {'glance': 0, 'let go': true, 'on screen': drift},
      );
    });

    testWidgets('when Escape is pressed, '
        'then it closes, drift on screen.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);

      await pressEscape(tester);

      expect(
        {
          'glance': glanceBox.evaluate().length,
          'on screen': siteOnScreen(tester),
        },
        {'glance': 0, 'on screen': drift},
      );
    });

    testWidgets("when Escape is pressed in the Glance's own page, "
        'then it closes, drift on screen.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);

      web.sites.last.press(SiteKey.escape);
      await letPageSettle(tester);

      expect(
        {
          'glance': glanceBox.evaluate().length,
          'on screen': siteOnScreen(tester),
        },
        {'glance': 0, 'on screen': drift},
      );
    });

    testWidgets('when drift, dimmed under it, is clicked outside it, '
        'then it closes, drift on screen.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);

      // In the margin the Glance leaves at the body's top left.
      await tester.tapAt(
        tester.getTopLeft(siteGlanceOver) + const Offset(10, 10),
      );
      await letPageSettle(tester);

      expect(
        {
          'glance': glanceBox.evaluate().length,
          'on screen': siteOnScreen(tester),
        },
        {'glance': 0, 'on screen': drift},
      );
    });

    testWidgets(
      "when the pointer rests on its edge and its Open as a tab is clicked, "
      "then the transactions page's tab stands right after drift's, on screen in the Glance's view, loaded once.",
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final glanced = web.sites.last;

        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.evaluate().length,
            'tabs': livePagesOf(tester),
            'on screen': siteOnScreen(tester),
            'surfaces': web.sites.length,
            'loads': glanced.loads,
            'let go': glanced.disposed,
          },
          {
            'glance': 0,
            'tabs': [drift, transactions, testing],
            'on screen': transactions,
            'surfaces': 3,
            'loads': [transactions],
            'let go': false,
          },
        );
      },
    );

    testWidgets(
      'when the pointer rests on its edge and its Open as a tab is clicked, '
      "then on the motion's first frame the transactions page is on screen, its view standing in the Glance alone.",
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final glanced = web.sites.last;

        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await tester.pump();
        final firstFrame = {
          'on screen': siteOnScreen(tester),
          'its views': find
              .byWidgetPredicate(
                (widget) =>
                    widget is LiveSiteView && widget.life.surface == glanced,
              )
              .evaluate()
              .length,
        };
        await letPageSettle(tester);

        expect(firstFrame, {'on screen': transactions, 'its views': 1});
      },
    );

    testWidgets(
      "when the pointer rests on its edge, its Open as a tab is clicked, and its page is clicked on the motion's first frame, "
      "then the click goes to the transactions page's view, and none to drift's.",
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final driftView = lifeOf(tester, surfaceAt(web, drift));
        final glancedView = lifeOf(tester, surfaceAt(web, transactions));
        final driftClicked = driftView.pointerUp;

        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await tester.pump();
        final click = tester.getCenter(glanceBox);
        await tester.tapAt(click);
        await letPageSettle(tester);

        expect(
          {
            "transactions' view": glancedView.pointerUp,
            "drift's view": driftView.pointerUp,
          },
          {"transactions' view": click, "drift's view": driftClicked},
        );
      },
    );

    testWidgets(
      'when its page follows a link, the pointer rests on its edge, its Open as a tab is clicked and the site\'s Back is clicked, '
      'then the site goes back to the transactions page in its tab.',
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        surfaceAt(web, transactions).go(transactions.resolve('page/2'));
        await letPageSettle(tester);

        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await letPageSettle(tester);
        await tester.tap(find.bySemanticsLabel('Back'));
        await letPageSettle(tester);

        expect(siteOnScreen(tester), transactions);
      },
    );

    testWidgets(
      'when the pointer rests on its edge, its Open as a tab is clicked, and its renderer goes, '
      'then its tab loads the transactions page again in a new view.',
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final glanced = web.sites.last;
        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await letPageSettle(tester);

        glanced.rendererGoes();
        await letPageSettle(tester);

        expect(
          {
            'new view': !identical(web.sites.last, glanced),
            'loads': web.sites.last.loads,
            'on screen': siteOnScreen(tester),
          },
          {
            'new view': true,
            'loads': [transactions],
            'on screen': transactions,
          },
        );
      },
    );

    testWidgets("when its renderer goes, "
        'then it closes, its view let go, drift on screen.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);
      final glanced = web.sites.last;

      glanced.rendererGoes();
      await letPageSettle(tester);

      expect(
        {
          'glance': glanceBox.evaluate().length,
          'let go': glanced.disposed,
          'on screen': siteOnScreen(tester),
        },
        {'glance': 0, 'let go': true, 'on screen': drift},
      );
    });

    testWidgets(
      "when drift's page hands the app Ctrl+W, closing drift's tab under it, "
      'then the Glance is gone with it, the testing docs on screen.',
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);

        surfaceAt(web, drift).press(SiteKey.close);
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.evaluate().length,
            'on screen': siteOnScreen(tester),
          },
          {'glance': 0, 'on screen': testing},
        );
      },
    );

    testWidgets("when the chat's decisions are listed in drift's place, "
        'then the Glance goes with drift, its view let go.', (tester) async {
      final web = await openDriftBeforeTesting(tester);
      await glanceAtTransactions(tester, web);
      final glanced = web.sites.last;

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).listDecisions(PagesPage.chat.id);
      await letPageSettle(tester);

      expect(
        {'glance': glanceBox.evaluate().length, 'let go': glanced.disposed},
        {'glance': 0, 'let go': true},
      );
    });

    testWidgets(
      'when it is closed with Escape, '
      'then it folds back to the link it was asked from, which stands still as it folds, and is gone within its limit.',
      (tester) async {
        final web = await openDriftBeforeTesting(tester);
        await glanceAtTransactions(tester, web);
        final from = linkPoint(tester);
        final whole = tester.getRect(glanceBox);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(glanceBox);
        await tester.pump(motionLimit - midMotion);
        await tester.pump();
        final atLimit = glanceBox.evaluate().length;

        expect(
          (
            smaller: midway.width < whole.width,
            aboutTheLink: offAbout(midway, whole, from) < 1,
            atLimit: atLimit,
          ),
          (smaller: true, aboutTheLink: true, atLimit: 0),
        );
      },
    );
  });
}
