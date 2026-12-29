import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageWeb;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/swipe_away.dart';
import 'package:url_launcher/url_launcher.dart';

import '../shell/live_pages_test.dart' show openEach;
import '../support/app.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneStack;
import '../support/semantics.dart';
import '../support/system.dart';

// A live page on the phone (live.md, *The phone*; design page 19 v6's
// phone states; live/p4 B; A93): every link opens as one, claude.ai's too,
// on a screen of its own over the chat's pages; its app bar holds the
// page's title and site, the count of the chat's open pages, which opens
// them in a sheet, a swipe on a row closing it, and ⋯ with the desktop's
// controls, the site's Back and Reload at their top. Android's Back goes
// back in the site first. Two stay awake on the phone, one of them pinned,
// and the web's timers stop while the app is in the background.

/// Starts the app on the phone with Design pages open, its web pages on
/// [web], with [overrides].
Future<void> showDesignPages(
  WidgetTester tester,
  PageWeb web, {
  List<Override> overrides = const [],
}) async {
  await startPhoneWithPage(
    tester,
    artifactBackend(),
    web,
    overrides: overrides,
  );
  await showChat(tester, PagesPage.chat.id);
}

/// Opens the artifact from its line in Design pages, on the phone.
Future<void> openArtifact(WidgetTester tester) async {
  await tester.tap(artifactLine);
  await letPageSettle(tester);
}

/// What [finder] finds on the live page's screen.
Finder onLiveScreen(Finder finder) =>
    find.descendant(of: find.byType(LivePageScreen), matching: finder);

/// The screen's ←, in its app bar.
Finder get liveUp => onLiveScreen(
  find.descendant(
    of: find.byType(PhoneAppBar),
    matching: find.bySemanticsLabel('Back'),
  ),
);

/// Opens ⋯ in the live page's app bar.
Future<void> openMore(WidgetTester tester) async {
  await tester.tap(onLiveScreen(find.bySemanticsLabel('More')));
  await letPageSettle(tester);
}

/// Taps [item] in the sheet ⋯ opened.
Future<void> tapInMore(WidgetTester tester, String item) async {
  await tester.tap(find.widgetWithText(MenuItem, item));
  await letPageSettle(tester);
}

/// Drags the open pages' sheet's [row] past half its width and lets it go,
/// then draws the frame after.
Future<void> letGoPastHalf(WidgetTester tester, Finder row) async {
  final at = tester.getRect(row);
  final gesture = await tester.startGesture(at.center);
  await gesture.moveBy(const Offset(-30, 0));
  await tester.pump();
  await gesture.moveBy(Offset(-at.width * .6, 0));
  await gesture.up();
  await tester.pump();
}

/// Opens the sheet of the chat's open pages from the app bar's count.
Future<void> openOpenPages(WidgetTester tester) async {
  await tester.tap(find.byType(LiveOpenPages));
  await letPageSettle(tester);
}

/// What the app bar's count says.
Finder countSaying(String count) =>
    find.descendant(of: find.byType(LiveOpenPages), matching: find.text(count));

/// The row of the open pages' sheet titled [title], as it folds.
Finder sheetRow(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SwipeAway));

/// What the row titled [title] shows, as a swipe takes it across.
Finder sheetRowShown(String title) =>
    find.descendant(of: sheetRow(title), matching: find.byType(LivePageRow));

/// The live page on Design pages' screen, as the window holds it.
LivePage? shownPage(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(livePagesProvider).currentOf(PagesPage.chat.id);

/// The three made-up sites the tests open, by their address, and their
/// titles.
const syncDemo = 'http://localhost:5173/#/uploads';
const pullRequest = 'https://github.com/acme/pebble_sync/pull/203';
const flutterTesting = 'https://docs.flutter.dev/testing';

/// A page web whose sites tell the three's titles.
FakePageWeb threeSitesWeb() => siteWeb()
  ..siteTitles.addAll({
    Uri.parse(syncDemo): 'Sync demo',
    Uri.parse(pullRequest): 'Retry the chip on the last error · #203',
    Uri.parse(flutterTesting): 'Testing Flutter apps',
  });

void main() {
  readsSemantics();

  group("Given Design pages on the phone, the artifact's line in its chat,", () {
    late FakePageWeb web;

    setUp(
      () => web = siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map',
    );

    testWidgets(
      'when its line is tapped, '
      'then the artifact opens on a screen of its own, its app bar saying its title and its site.',
      (tester) async {
        await showDesignPages(tester, web);

        await openArtifact(tester);

        expect(
          (
            title: onLiveScreen(find.text('Search flow map')).evaluate().length,
            site: onLiveScreen(find.text('claude.ai')).evaluate().length,
          ),
          (title: 1, site: 1),
        );
      },
    );

    testWidgets('when its line is tapped, '
        "then the app bar's count says the one page open.", (tester) async {
      await showDesignPages(tester, web);

      await openArtifact(tester);

      expect(countSaying('1'), findsOneWidget);
    });

    testWidgets('when its line is tapped, '
        "then the app bar's count stands in a ring 24 across, "
        'inside its 32 to tap.', (tester) async {
      await showDesignPages(tester, web);

      await openArtifact(tester);

      expect(
        tester.getSize(
          find
              .ancestor(
                of: countSaying('1'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        ),
        const Size(24, 24),
      );
    });
  });

  group(
    'Given the artifact on its own screen on the phone, its own link gone on to its share page,',
    () {
      late FakePageWeb web;
      late OpenedLinks links;

      setUp(() {
        web = siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map';
        links = OpenedLinks();
      });

      Future<void> openShared(WidgetTester tester) async {
        await showDesignPages(tester, web, overrides: [links.override]);
        await openArtifact(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);
      }

      testWidgets("when Android's Back is pressed, "
          'then the screen stays, its page back at the artifact.', (
        tester,
      ) async {
        await openShared(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            screen: find.byType(LivePageScreen).evaluate().length,
            at: shownPage(tester)?.url,
          ),
          (screen: 1, at: ClaudeArtifact.url),
        );
      });

      testWidgets("when Android's Back is pressed twice, "
          "then the chat shows, the page still awake in its Pages.", (
        tester,
      ) async {
        await openShared(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        final shown = phoneStack(tester).last;
        await tester.tap(pagesButton);
        await letPageSettle(tester);

        expect(
          (
            shown: shown,
            awake: find
                .descendant(
                  of: find.byType(PagesScreen),
                  matching: find.text('awake'),
                )
                .evaluate()
                .length,
          ),
          (shown: 'ChatScreen', awake: 1),
        );
      });

      testWidgets(
        "when the app bar's ← is tapped, "
        'then the chat shows at once, the page still at its share page in its Pages.',
        (tester) async {
          await openShared(tester);

          await tester.tap(liveUp);
          await letPageSettle(tester);
          final shown = phoneStack(tester).last;
          await tester.tap(pagesButton);
          await letPageSettle(tester);

          expect(
            (
              shown: shown,
              at: find
                  .descendant(
                    of: find.byType(PagesScreen),
                    matching: find.text(addressShownOf(ClaudeArtifact.shared)),
                  )
                  .evaluate()
                  .length,
            ),
            (shown: 'ChatScreen', at: 1),
          );
        },
      );

      testWidgets(
        'when ⋯ is tapped, '
        "then its sheet holds the site's Back and Reload first, the desktop's items after them, Open in Chrome in place of Open in your browser.",
        (tester) async {
          await openShared(tester);

          await openMore(tester);

          expect(
            [
              for (final item in tester.widgetList<MenuItem>(
                find.byType(MenuItem),
              ))
                item.label,
            ],
            [
              'Back',
              'Reload',
              'Forward',
              'Address…',
              'Copy the address',
              'Open in Chrome',
              'Pin: keep it awake when away',
              'Close the page',
            ],
          );
        },
      );

      testWidgets('when ⋯ is tapped, '
          'then its sheet names no keys.', (tester) async {
        await openShared(tester);

        await openMore(tester);

        expect(find.textContaining(RegExp(r'^(Ctrl|Alt)\+')), findsNothing);
      });

      testWidgets(
        'when the sync demo at localhost:5173 opens and ⋯ is tapped, '
        'then Open in Chrome is dim, saying that only Ruddr reaches the page on your PC (L696).',
        (tester) async {
          await openShared(tester);
          await openEach(tester, [syncDemo]);

          await openMore(tester);

          final row = find.widgetWithText(MenuItem, 'Open in Chrome');
          expect(tester.widget<MenuItem>(row).onTap, isNull);
          expect(
            find.descendant(
              of: row,
              matching: find.text('Only Ruddr reaches this page on your PC'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when ⋯ is tapped on an iPhone, '
        "then its sheet says Open in Safari, whose own view it opens in (L700).",
        (tester) async {
          await openShared(tester);

          await openMore(tester);

          expect(
            (
              safari: find.text('Open in Safari').evaluate().length,
              chrome: find.text('Open in Chrome').evaluate().length,
            ),
            (safari: 1, chrome: 0),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets('when ⋯ and then Open in Chrome are tapped, '
          "then the share page opens in Chrome's tab.", (tester) async {
        await openShared(tester);

        await openMore(tester);
        await tapInMore(tester, 'Open in Chrome');

        expect(links.opened, [
          (ClaudeArtifact.shared, LaunchMode.inAppBrowserView),
        ]);
      });

      testWidgets('when ⋯ and then Back are tapped, '
          'then its page goes back to the artifact.', (tester) async {
        await openShared(tester);

        await openMore(tester);
        await tapInMore(tester, 'Back');

        expect(shownPage(tester)?.url, ClaudeArtifact.url);
      });

      testWidgets('when ⋯ and then Reload are tapped, '
          'then its page loads again.', (tester) async {
        await openShared(tester);

        await openMore(tester);
        await tapInMore(tester, 'Reload');

        expect(web.shownSite.reloads, 1);
      });
    },
  );

  group(
    'Given the sync demo, the pull request and the Flutter docs open in Design pages on the phone, in that order, the docs on screen,',
    () {
      late FakePageWeb web;

      setUp(() => web = threeSitesWeb());

      Future<void> openThree(WidgetTester tester) async {
        await showDesignPages(tester, web);
        await openEach(tester, [syncDemo, pullRequest, flutterTesting]);
      }

      testWidgets('when it shows, '
          "then the app bar's count says 3.", (tester) async {
        await openThree(tester);

        expect(countSaying('3'), findsOneWidget);
      });

      testWidgets(
        'when the count is tapped, '
        'then its sheet spans the screen from edge to edge, as every sheet does, whatever width its menu takes on the desktop.',
        (tester) async {
          await openThree(tester);

          await openOpenPages(tester);

          final sheet = tester.getRect(
            find.ancestor(
              of: find.byType(LivePageRow).first,
              matching: find.byType(MenuPanel),
            ),
          );
          final screen =
              tester.view.physicalSize / tester.view.devicePixelRatio;
          expect(
            (left: sheet.left, right: sheet.right),
            (left: 0.0, right: screen.width),
          );
        },
      );

      testWidgets(
        'when the count is tapped, '
        'then its sheet lists the three under Open in this chat, as they opened.',
        (tester) async {
          await openThree(tester);

          await openOpenPages(tester);

          expect(
            [
              for (final row in tester.widgetList<LivePageRow>(
                find.descendant(
                  of: find.byType(SwipeAway),
                  matching: find.byType(LivePageRow),
                ),
              ))
                row.page.label,
            ],
            [
              'Sync demo',
              'Retry the chip on the last error · #203',
              'Testing Flutter apps',
            ],
          );
        },
      );

      testWidgets(
        'when the count is tapped, '
        'then its sheet marks the sync demo asleep and the other two awake, as two stay awake on the phone.',
        (tester) async {
          await openThree(tester);

          await openOpenPages(tester);

          String markOf(String title) => [
            for (final mark in ['asleep', 'awake'])
              if (find
                  .descendant(of: sheetRow(title), matching: find.text(mark))
                  .evaluate()
                  .isNotEmpty)
                mark,
          ].join();
          expect(
            [
              markOf('Sync demo'),
              markOf('Retry the chip on the last error · #203'),
              markOf('Testing Flutter apps'),
            ],
            ['asleep', 'awake', 'awake'],
          );
        },
      );

      testWidgets(
        "when the count is tapped and then the sync demo's row, "
        'then the sync demo shows on the screen, opened again from its address.',
        (tester) async {
          await openThree(tester);

          await openOpenPages(tester);
          await tester.tap(find.text('Sync demo'));
          await letPageSettle(tester);

          expect(onLiveScreen(find.text('Sync demo')), findsOneWidget);
          expect(web.shownSite.loads, [Uri.parse(syncDemo)]);
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is swiped away, "
        'then the pull request closes, the count saying 2.',
        (tester) async {
          await openThree(tester);
          final pullRequestSite = web.sites[1];

          await openOpenPages(tester);
          await tester.drag(
            sheetRow('Retry the chip on the last error · #203'),
            const Offset(-300, 0),
          );
          await letPageSettle(tester);

          expect(
            (
              closed: pullRequestSite.disposed,
              two: countSaying('2').evaluate().length,
            ),
            (closed: true, two: 1),
          );
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is dragged 100 pixels left, "
        'then the row follows the finger.',
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final row = sheetRowShown('Retry the chip on the last error · #203');
          final gesture = await tester.startGesture(tester.getCenter(row));
          await gesture.moveBy(const Offset(-30, 0));
          await tester.pump();
          final before = tester.getTopLeft(row).dx;

          await gesture.moveBy(const Offset(-100, 0));
          await tester.pump();

          expect(tester.getTopLeft(row).dx, moreOrLessEquals(before - 100));
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is dragged past half its width and let go, "
        'then by the next frame the count says 2, its row still folding away.',
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final fold = sheetRow('Retry the chip on the last error · #203');
          final at = tester.getRect(fold);
          final gesture = await tester.startGesture(at.center);
          await gesture.moveBy(const Offset(-30, 0));
          await tester.pump();
          await gesture.moveBy(Offset(-at.width * .6, 0));
          await tester.pump(const Duration(seconds: 1));

          await gesture.up();
          await tester.pump();

          expect(
            (
              two: countSaying('2').evaluate().length,
              folding: fold.evaluate().length,
            ),
            (two: 1, folding: 1),
          );
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is dragged past half its width, let go and tapped midway as it folds, "
        "then the sheet stays open, the sync demo's row in it.",
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final fold = sheetRow('Retry the chip on the last error · #203');
          final row = sheetRowShown('Retry the chip on the last error · #203');
          final at = tester.getRect(row);
          final gesture = await tester.startGesture(at.center);
          await gesture.moveBy(const Offset(-30, 0));
          await tester.pump();
          await gesture.moveBy(Offset(-at.width * .6, 0));
          await tester.pump(const Duration(seconds: 1));

          await gesture.up();
          await tester.pump();
          await tester.pump(midMotion);
          // Where what's left of the row shows, in what's left of its fold.
          await tester.tapAt(
            Offset(tester.getRect(row).right - 8, tester.getCenter(fold).dy),
          );
          await letPageSettle(tester);

          expect(sheetRow('Sync demo'), findsOneWidget);
        },
      );

      testWidgets(
        "when the count is tapped, the docs' row swiped away, and the pull request's as the docs' still folds, "
        'then both fold in their places under the sync demo, the pull request over the docs.',
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final demo = sheetRow('Sync demo');
          final pullRequest = sheetRow(
            'Retry the chip on the last error · #203',
          );
          final docs = sheetRow('Testing Flutter apps');

          await letGoPastHalf(tester, docs);
          await tester.pump(midMotion);
          await letGoPastHalf(tester, pullRequest);
          final tops = [
            for (final row in [demo, pullRequest, docs])
              tester.getTopLeft(row).dy,
          ];

          expect(
            (demoOver: tops[0] < tops[1], pullRequestOver: tops[1] < tops[2]),
            (demoOver: true, pullRequestOver: true),
          );
        },
      );

      testWidgets(
        "when the count is tapped, the pull request's row swiped away, and the docs' as the pull request's still folds, "
        'then both fold in their places under the sync demo, the pull request over the docs.',
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final demo = sheetRow('Sync demo');
          final pullRequest = sheetRow(
            'Retry the chip on the last error · #203',
          );
          final docs = sheetRow('Testing Flutter apps');

          await letGoPastHalf(tester, pullRequest);
          await tester.pump(midMotion);
          await letGoPastHalf(tester, docs);
          final tops = [
            for (final row in [demo, pullRequest, docs])
              tester.getTopLeft(row).dy,
          ];

          expect(
            (demoOver: tops[0] < tops[1], pullRequestOver: tops[1] < tops[2]),
            (demoOver: true, pullRequestOver: true),
          );
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is dragged past half its width and let go, "
        "then midway it is on its way out and folding, and by motion.md's limit it is gone.",
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final fold = sheetRow('Retry the chip on the last error · #203');
          final row = sheetRowShown('Retry the chip on the last error · #203');
          final at = tester.getRect(row);
          final tall = tester.getSize(fold).height;
          final gesture = await tester.startGesture(at.center);
          await gesture.moveBy(const Offset(-30, 0));
          await tester.pump();
          await gesture.moveBy(Offset(-at.width * .6, 0));
          await tester.pump(const Duration(seconds: 1));
          final released = tester.getRect(row);

          await gesture.up();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = (
            left: tester.getTopLeft(row).dx,
            height: tester.getSize(fold).height,
          );
          await tester.pump(motionLimit - midMotion);

          expect(
            (
              out:
                  midway.left < released.left &&
                  midway.left > at.left - at.width,
              folding: midway.height < tall && midway.height > 0,
              gone: fold.evaluate().length,
            ),
            (out: true, folding: true, gone: 0),
          );
        },
      );

      testWidgets(
        "when the count is tapped and the pull request's row is dragged a quarter of its width and let go, "
        "then midway it is on its way back, and by motion.md's limit it is back in its place.",
        (tester) async {
          await openThree(tester);
          await openOpenPages(tester);
          final row = sheetRowShown('Retry the chip on the last error · #203');
          final at = tester.getRect(row);
          final gesture = await tester.startGesture(at.center);
          await gesture.moveBy(const Offset(-30, 0));
          await tester.pump();
          await gesture.moveBy(Offset(-at.width * .25 + 30, 0));
          await tester.pump(const Duration(seconds: 1));
          final released = tester.getTopLeft(row).dx;

          await gesture.up();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(row).dx;
          await tester.pump(motionLimit - midMotion);

          expect(
            (
              midway: midway > released && midway < at.left,
              back: tester.getRect(row) == at,
            ),
            (midway: true, back: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and the sync demo, the pull request and the Flutter docs open in Design pages on the phone, '
    "when the count is tapped and the pull request's row is dragged a quarter of its width and let go, "
    'then a frame later it is back in its place.',
    (tester) async {
      setReducedMotion(tester);
      final web = threeSitesWeb();
      await showDesignPages(tester, web);
      await openEach(tester, [syncDemo, pullRequest, flutterTesting]);
      await openOpenPages(tester);
      final row = sheetRowShown('Retry the chip on the last error · #203');
      final at = tester.getRect(row);
      final gesture = await tester.startGesture(at.center);
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      await gesture.moveBy(Offset(-at.width * .25 + 30, 0));
      await tester.pump(const Duration(seconds: 1));

      await gesture.up();
      await tester.pump();
      await tester.pump();

      expect(tester.getRect(row), at);
    },
  );

  testWidgets(
    'Given reduced motion and the sync demo, the pull request and the Flutter docs open in Design pages on the phone, '
    "when the count is tapped and the pull request's row is dragged past half its width and let go, "
    'then a frame later it is gone.',
    (tester) async {
      setReducedMotion(tester);
      final web = threeSitesWeb();
      await showDesignPages(tester, web);
      await openEach(tester, [syncDemo, pullRequest, flutterTesting]);
      await openOpenPages(tester);
      final row = sheetRow('Retry the chip on the last error · #203');
      final at = tester.getRect(row);
      final gesture = await tester.startGesture(at.center);
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      await gesture.moveBy(Offset(-at.width * .6, 0));
      await tester.pump(const Duration(seconds: 1));

      await gesture.up();
      await tester.pump();
      await tester.pump();

      expect(row, findsNothing);
    },
  );

  group(
    'Given the sync demo pinned in Design pages on the phone, and the pull request opened after it, on screen,',
    () {
      late FakePageWeb web;

      setUp(() => web = threeSitesWeb());

      testWidgets(
        'when ⋯ is tapped, '
        'then its Pin does nothing, as one of the two awake may be pinned on the phone.',
        (tester) async {
          await showDesignPages(tester, web);
          await openEach(tester, [syncDemo]);
          await openMore(tester);
          await tapInMore(tester, 'Pin: keep it awake when away');
          await openEach(tester, [pullRequest]);

          await openMore(tester);

          expect(
            tester
                .widget<MenuItem>(
                  find.widgetWithText(MenuItem, 'Pin: keep it awake when away'),
                )
                .onTap,
            isNull,
          );
        },
      );
    },
  );

  group('Given the artifact on its own screen on the phone,', () {
    late FakePageWeb web;

    setUp(() => web = siteWeb());

    testWidgets('when the app goes to the background, '
        "then the web's timers stop.", (tester) async {
      await showDesignPages(tester, web);
      await openArtifact(tester);

      await moveAppTo(tester, AppLifecycleState.paused);
      await tester.pump();

      expect(web.timersRunning, [false]);
    });

    testWidgets('when the app goes to the background and comes back, '
        "then the web's timers run again.", (tester) async {
      await showDesignPages(tester, web);
      await openArtifact(tester);

      await moveAppTo(tester, AppLifecycleState.paused);
      await moveAppTo(tester, AppLifecycleState.resumed);
      await tester.pump();

      expect(web.timersRunning, [false, true]);
    });
  });
}
