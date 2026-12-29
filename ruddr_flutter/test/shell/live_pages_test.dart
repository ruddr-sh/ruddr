import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/time.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';

import '../phone/live_page_test.dart' show shownPage;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'formatted_bubble_test.dart' show rangeOf;
import 'head_beside_page_test.dart' show siteOnScreen;
import 'new_page_test.dart' show livePagesOf, typeAndGo;
import 'reopen_view_test.dart' show clickReopen;
import 'web_page_test.dart' show addressField;

// Live pages (live.md; design page 19; L105): a chat's web page lasts as
// you leave the chat and come back, suspended while hidden; up to six stay
// awake across the chats, the one seen longest ago falling asleep past
// them, as one out of sight for 30 minutes does, saying so as it opens
// again from its address; a pinned one stays awake; and each chat's open
// pages come back across a Reopen and a restart, asleep in their places.

/// Leaves Design pages for Brief, and comes back after [away].
Future<void> leaveAndComeBack(
  WidgetTester tester, {
  Duration away = Duration.zero,
}) async {
  await showChat(tester, DecisionsPage.brief.id);
  await tester.pump(away);
  await showChat(tester, PagesPage.chat.id);
  await letPageSettle(tester);
}

/// Opens each of [addresses] from Design pages, one after the other.
Future<void> openEach(WidgetTester tester, List<String> addresses) async {
  for (final address in addresses) {
    await openLink(tester, Uri.parse(address));
  }
}

/// Starts on Design pages, whose agent said `Your app runs here.`, its last
/// word a link to [link].
Future<void> startWithAppAt(
  WidgetTester tester,
  FakePageWeb web, {
  required String link,
}) => startWithPage(
  tester,
  PagesPage.backend(
    lines: [
      AgentMessage(
        id: 'runs',
        at: DateTime(2026, 11, 6, 14),
        text: 'Your app runs [here]($link).',
      ),
    ],
  ),
  web,
);

/// Clicks the agent's link to your app in its message.
Future<void> clickAppLink(WidgetTester tester) async {
  await tester.tapOnText(rangeOf('here'));
  await letPageSettle(tester);
}

/// Has the view on screen tell it's at [address].
Future<void> viewTells(FakePageWeb web, WidgetTester tester, String address) {
  web.shownSite.go(Uri.parse(address));
  return letPageSettle(tester);
}

/// Design pages' live pages and the one on screen, by address.
Map<String, Object?> pagesNow(WidgetTester tester) => {
  'tabs': [for (final url in livePagesOf(tester)) '$url'],
  'on screen': '${siteOnScreen(tester)}',
};

/// Opens the head's ⋯ and clicks [item] in it.
Future<void> fromMore(WidgetTester tester, String item) async {
  await tester.tap(inLiveHead(find.bySemanticsLabel('More')));
  await letPageSettle(tester);
  await tester.tap(find.text(item));
  await letPageSettle(tester);
}

/// The time on the window's clock now, as a line says it.
String timeNow(WidgetTester tester) {
  final now = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(clockProvider).now();
  return stampLabel(now, now);
}

void main() {
  readsSemantics();

  group("Given the artifact opened from Design pages' line, "
      'its own link gone on to its share page, on the desktop,', () {
    late FakePageWeb web;

    setUp(() => web = siteWeb());

    Future<void> openArtifact(WidgetTester tester) async {
      await startWithPage(tester, artifactBackend(), web);
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      web.shownSite.go(ClaudeArtifact.shared);
      await letPageSettle(tester);
    }

    testWidgets('when you leave for Brief and come back, '
        'then the panel shows the same view at the share page, '
        'never loading it again.', (tester) async {
      await openArtifact(tester);

      await leaveAndComeBack(tester);

      expect(web.sites, hasLength(1));
      expect(web.shownSite.disposed, isFalse);
      expect(web.shownSite.loads, [ClaudeArtifact.url]);
      expect(
        inLiveHead(find.text('claude.ai')),
        findsOneWidget,
        reason: 'the head shows the page it holds',
      );
    });

    testWidgets('when you leave for Brief, '
        'then its view is suspended.', (tester) async {
      await openArtifact(tester);

      await showChat(tester, DecisionsPage.brief.id);

      expect(web.shownSite.paused, isTrue);
    });

    testWidgets('when you leave for Brief and come back, '
        'then its view wakes, once.', (tester) async {
      await openArtifact(tester);

      await leaveAndComeBack(tester);

      expect([web.shownSite.paused, web.shownSite.resumes], [false, 1]);
    });

    testWidgets('when you leave for Brief for 30 minutes and come back, '
        'then the page opens again from the share page, '
        'its line saying it fell asleep as the 30 minutes ended.', (
      tester,
    ) async {
      await openArtifact(tester);
      await showChat(tester, DecisionsPage.brief.id);
      await tester.pump(LiveLimits.away);
      final asleep = timeNow(tester);

      await showChat(tester, PagesPage.chat.id);
      await letPageSettle(tester);

      expect(web.sites, hasLength(2));
      expect(web.sites.first.disposed, isTrue);
      expect(web.shownSite.loads, [ClaudeArtifact.shared]);
      expect(
        find.textContaining(
          'Asleep since $asleep, so it opened again from its address.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when it goes to a second address, and you leave for Brief for 30 minutes and come back, '
      'then it has no Back or Forward to a history that went (L696).',
      (tester) async {
        await openArtifact(tester);
        web.shownSite.go(ClaudeArtifact.shared.resolve('/next'));
        await letPageSettle(tester);
        final had = shownPage(tester)?.canBack;
        await showChat(tester, DecisionsPage.brief.id);
        await tester.pump(LiveLimits.away);

        await showChat(tester, PagesPage.chat.id);
        await letPageSettle(tester);

        final page = shownPage(tester);
        expect(had, isTrue);
        expect((page?.canBack, page?.canForward), (false, false));
      },
    );

    testWidgets('when you leave for Brief for 29 minutes and come back, '
        'then the same view shows, with no line.', (tester) async {
      await openArtifact(tester);

      await leaveAndComeBack(tester, away: const Duration(minutes: 29));

      expect(web.sites, hasLength(1));
      expect(find.textContaining('Asleep since'), findsNothing);
    });

    testWidgets(
      'when it is pinned from its ⋯, and you leave for Brief for 30 minutes and come back, '
      'then the same view shows, awake all along.',
      (tester) async {
        await openArtifact(tester);
        await fromMore(tester, 'Pin: keep it awake when away');

        await leaveAndComeBack(tester, away: LiveLimits.away);

        expect(web.sites, hasLength(1));
        expect(web.shownSite.disposed, isFalse);
      },
    );

    testWidgets(
      'when it slept 30 minutes away, and Pin it is clicked in its line as you come back, '
      'then the line goes, and its ⋯ offers to unpin it.',
      (tester) async {
        await openArtifact(tester);
        await leaveAndComeBack(tester, away: LiveLimits.away);

        await tester.tap(find.text('Pin it'));
        await letPageSettle(tester);

        expect(find.textContaining('Asleep since'), findsNothing);
        await tester.tap(inLiveHead(find.bySemanticsLabel('More')));
        await letPageSettle(tester);
        expect(find.text('Unpin: let it sleep when away'), findsOneWidget);
      },
    );

    testWidgets(
      'when Ctrl+W is pressed in its page, '
      'then it closes, and the panel with it, back on the chat its line is in.',
      (tester) async {
        await openArtifact(tester);

        web.shownSite.press(SiteKey.close);
        await letPageSettle(tester);

        expect(web.shownSite.disposed, isTrue);
        expect(find.byType(SidePanelView), findsNothing);
      },
    );

    testWidgets(
      'when Ctrl+L is pressed in its page, '
      "then its head takes an address in place of its title, the share page's.",
      (tester) async {
        await openArtifact(tester);

        web.shownSite.press(SiteKey.address);
        await letPageSettle(tester);

        expect(
          inLiveHead(find.text('${ClaudeArtifact.shared}'.substring(8))),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when another address opens from the chat, and the first tab is clicked, '
      'then the first view shows again as it was, the other suspended.',
      (tester) async {
        await openArtifact(tester);
        await openLink(tester, Uri.parse('https://example.com/review'));

        await tester.tap(inLiveHead(find.bySemanticsLabel('claude.ai')));
        await letPageSettle(tester);

        expect(web.sites, hasLength(2));
        expect([web.sites.first.paused, web.sites.last.paused], [false, true]);
        expect(web.sites.first.loads, [ClaudeArtifact.url]);
      },
    );
  });

  group('Given Design pages on the desktop, six pages opened from it,', () {
    late FakePageWeb web;

    setUp(() => web = siteWeb());

    const six = [
      'https://example.com/1',
      'https://example.com/2',
      'https://example.com/3',
      'https://example.com/4',
      'https://example.com/5',
      'https://example.com/6',
    ];

    testWidgets('when a seventh opens, '
        'then the first, seen longest ago, falls asleep, '
        'and the other six stay awake.', (tester) async {
      await startWithPage(tester, PagesPage.backend(), web);
      await openEach(tester, six);

      await openLink(tester, Uri.parse('https://example.com/7'));

      expect(
        [for (final site in web.sites) site.disposed],
        [true, false, false, false, false, false, false],
      );
    });

    testWidgets('when the first is pinned and a seventh opens, '
        'then the second falls asleep instead.', (tester) async {
      await startWithPage(tester, PagesPage.backend(), web);
      await openEach(tester, six.take(1).toList());
      await fromMore(tester, 'Pin: keep it awake when away');
      await openEach(tester, six.skip(1).toList());

      await openLink(tester, Uri.parse('https://example.com/7'));

      expect(
        [for (final site in web.sites) site.disposed],
        [false, true, false, false, false, false, false],
      );
    });

    testWidgets(
      'when a seventh opens and the chat\'s Pages shows, '
      'then it lists the first five open, the other two folded under 2 more.',
      (tester) async {
        await startWithPage(tester, PagesPage.backend(), web);
        await openEach(tester, six);
        await openLink(tester, Uri.parse('https://example.com/7'));

        await tester.tap(pagesButton);
        await letPageSettle(tester);

        expect(
          [
            for (final row in tester.widgetList<LivePageRow>(
              find.byType(LivePageRow),
            ))
              row.page.url.path,
          ],
          ['/1', '/2', '/3', '/4', '/5'],
        );
        expect(
          find.descendant(of: pagesList, matching: find.text('2 more')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when a seventh opens, the chat's Pages shows and its 2 more is clicked, "
      'then it lists the seven open, the first asleep.',
      (tester) async {
        await startWithPage(tester, PagesPage.backend(), web);
        await openEach(tester, six);
        await openLink(tester, Uri.parse('https://example.com/7'));
        await tester.tap(pagesButton);
        await letPageSettle(tester);

        await tester.tap(
          find.descendant(of: pagesList, matching: find.text('2 more')),
        );
        await letPageSettle(tester);

        expect(
          [
            for (final row in tester.widgetList<LivePageRow>(
              find.byType(LivePageRow),
            ))
              (row.page.url.path, row.page.asleep),
          ],
          [
            ('/1', true),
            ('/2', false),
            ('/3', false),
            ('/4', false),
            ('/5', false),
            ('/6', false),
            ('/7', false),
          ],
        );
      },
    );
  });

  testWidgets(
    'Given Design pages in a desktop window, its panel docked 4 points narrower than it opens, '
    'when three pages open from it, '
    'then its head shows a tab for each, folded to its icon, none under N more.',
    (tester) async {
      final web = siteWeb()
        ..siteTitles.addAll({
          Uri.parse('https://example.com/1'): 'Sync demo',
          Uri.parse('https://example.com/2'): 'DevTools',
          Uri.parse('https://example.com/3'):
              'Retry the chip on the last error',
        });
      // The site's ‹ is the panel's, 4 points narrower than the 28 it was
      // (L370): the room its tabs had at the panel's drawn width.
      await startWithPage(
        tester,
        PagesPage.backend(),
        web,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.drawnPanel - 4),
        ),
      );

      await openEach(tester, [
        'https://example.com/1',
        'https://example.com/2',
        'https://example.com/3',
      ]);

      const titles = [
        'Sync demo',
        'DevTools',
        'Retry the chip on the last error',
      ];
      expect(
        {
          'tabs': [
            for (final title in titles)
              inLiveHead(find.bySemanticsLabel(title)).evaluate().length,
          ],
          'words': [
            for (final title in titles)
              inLiveHead(find.text(title)).evaluate().length,
          ],
        },
        {
          'tabs': [1, 1, 1],
          'words': [0, 0, 0],
        },
      );
      expect(inLiveHead(find.textContaining(' more')), findsNothing);
    },
  );

  group('Given two pages opened beside Design pages, the first pinned, '
      'in a desktop window with another build installed,', () {
    late KeptLivePages kept;
    late FakeInstall install;

    setUp(() {
      kept = KeptLivePages();
      install = FakeInstall(build: 'b2');
    });

    /// Opens the two, pins the first, and clicks Reopen; the window it
    /// starts comes up on [web].
    Future<void> reopenOn(WidgetTester tester, FakePageWeb web) async {
      final backend = PagesPage.backend();
      await startWithPage(
        tester,
        backend,
        siteWeb(),
        frame: FakeFrame(),
        overrides: [
          ...runningBuild('b1', install: install),
          ...kept.keeps,
        ],
      );
      await openLink(tester, Uri.parse('https://example.com/pinned'));
      await fromMore(tester, 'Pin: keep it awake when away');
      await openLink(tester, Uri.parse('https://example.com/shown'));
      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: web,
        overrides: kept.startsWith,
      );
    }

    testWidgets('when Reopen is clicked and the app it starts comes up, '
        'then its panel shows the second, from its address.', (tester) async {
      final web = siteWeb();

      await reopenOn(tester, web);

      expect(web.sites, hasLength(1));
      expect(web.shownSite.loads, [Uri.parse('https://example.com/shown')]);
    });

    testWidgets(
      'when Reopen is clicked, the app it starts comes up, and its Pages shows, '
      'then it lists both open, the pinned one first and asleep.',
      (tester) async {
        await reopenOn(tester, siteWeb());

        await tester.tap(pagesButton);
        await letPageSettle(tester);

        expect(
          [
            for (final row in tester.widgetList<LivePageRow>(
              find.byType(LivePageRow),
            ))
              (row.page.url.path, row.page.pinned, row.page.asleep),
          ],
          [('/pinned', true, true), ('/shown', false, false)],
        );
      },
    );
  });

  group('Given two pages kept beside Design pages by the window before, '
      'the second shown,', () {
    late KeptLivePages kept;

    setUp(() {
      kept = KeptLivePages()
        ..kept = LivePagesFile.encode(
          LivePages(
            pages: [
              LivePage(
                id: 1,
                chat: PagesPage.chat.id,
                url: Uri.parse('https://example.com/first'),
                title: 'First',
              ),
              LivePage(
                id: 2,
                chat: PagesPage.chat.id,
                url: Uri.parse('https://example.com/second'),
                title: 'Second',
              ),
            ],
            current: {PagesPage.chat.id: 2},
          ),
        );
    });

    testWidgets("when the app starts and Design pages' Pages opens, "
        'then it lists both open, asleep, loading neither.', (tester) async {
      final web = siteWeb();
      await startWithPage(
        tester,
        PagesPage.backend(),
        web,
        overrides: kept.startsWith,
      );

      await openPages(tester);

      expect(
        [
          for (final row in tester.widgetList<LivePageRow>(
            find.byType(LivePageRow),
          ))
            (row.page.label, row.page.asleep),
        ],
        [('First', true), ('Second', true)],
      );
      expect(web.sites, isEmpty);
    });

    testWidgets(
      "when the app starts, Design pages' Pages opens, and the first is clicked, "
      'then it opens from its address, with no line.',
      (tester) async {
        final web = siteWeb();
        await startWithPage(
          tester,
          PagesPage.backend(),
          web,
          overrides: kept.startsWith,
        );
        await openPages(tester);

        await tester.tap(find.text('First'));
        await letPageSettle(tester);

        expect(web.shownSite.loads, [Uri.parse('https://example.com/first')]);
        expect(find.textContaining('Asleep since'), findsNothing);
      },
    );
  });

  group("Given Design pages' agent linking your app at http://localhost:5173, the link clicked, "
      "and its page's view telling it's at http://localhost:5173/,", () {
    late FakePageWeb web;

    setUp(() {
      web = siteWeb();
    });

    /// Starts there.
    Future<void> openApp(WidgetTester tester) async {
      await startWithAppAt(tester, web, link: 'http://localhost:5173');
      await clickAppLink(tester);
      await viewTells(web, tester, 'http://localhost:5173/');
    }

    testWidgets('when the link is clicked again, '
        'then its page stays on screen, with no second tab (L552).', (
      tester,
    ) async {
      await openApp(tester);

      await clickAppLink(tester);

      expect(pagesNow(tester), {
        'tabs': ['http://localhost:5173/'],
        'on screen': 'http://localhost:5173/',
      });
    });

    testWidgets(
      "when Flutter's testing docs open after it and the link is clicked again, "
      'then its page is on screen again, never loaded again, with no third tab (L552).',
      (tester) async {
        await openApp(tester);
        final app = web.shownSite;

        await openLink(tester, Uri.parse('https://docs.flutter.dev/testing'));
        await clickAppLink(tester);

        expect(
          {...pagesNow(tester), 'loads': app.loads.length},
          {
            'tabs': [
              'http://localhost:5173/',
              'https://docs.flutter.dev/testing',
            ],
            'on screen': 'http://localhost:5173/',
            'loads': 1,
          },
        );
      },
    );

    testWidgets(
      "when Ctrl+T is pressed in its page, localhost:5173 typed in the new page's field and Enter pressed, "
      'then its page stays on screen, with no second tab (L552).',
      (tester) async {
        await openApp(tester);

        web.shownSite.press(SiteKey.newPage);
        await letPageSettle(tester);
        await typeAndGo(tester, 'localhost:5173');

        expect(pagesNow(tester), {
          'tabs': ['http://localhost:5173/'],
          'on screen': 'http://localhost:5173/',
        });
      },
    );

    testWidgets(
      'when Ctrl+L is pressed in its page, http://localhost:5173 typed in its address and Enter pressed, '
      'then its page loads again where it is, as its own address does (L552).',
      (tester) async {
        await openApp(tester);

        web.shownSite.press(SiteKey.address);
        await letPageSettle(tester);
        await tester.enterText(addressField, 'http://localhost:5173');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await letPageSettle(tester);

        expect(
          {
            'reloads': web.shownSite.reloads,
            'loads': [for (final url in web.shownSite.loads) '$url'],
          },
          {
            'reloads': 1,
            'loads': ['http://localhost:5173'],
          },
        );
      },
    );

    testWidgets('when a link to http://localhost:5173?tab=2 opens, '
        'then it has a tab of its own, its query another page (L552).', (
      tester,
    ) async {
      await openApp(tester);

      await openLink(tester, Uri.parse('http://localhost:5173?tab=2'));

      expect(pagesNow(tester), {
        'tabs': ['http://localhost:5173/', 'http://localhost:5173?tab=2'],
        'on screen': 'http://localhost:5173?tab=2',
      });
    });

    testWidgets('when a link to http://localhost:5173/#/uploads opens, '
        'then it has a tab of its own, its fragment another page (L552).', (
      tester,
    ) async {
      await openApp(tester);

      await openLink(tester, Uri.parse('http://localhost:5173/#/uploads'));

      expect(pagesNow(tester), {
        'tabs': ['http://localhost:5173/', 'http://localhost:5173/#/uploads'],
        'on screen': 'http://localhost:5173/#/uploads',
      });
    });
  });

  testWidgets(
    'Given http://localhost:5173/a open from Design pages on the desktop, '
    'when http://localhost:5173/a/ opens, '
    'then it has a tab of its own, as a server may serve the two apart (L552).',
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), siteWeb());
      await openLink(tester, Uri.parse('http://localhost:5173/a'));

      await openLink(tester, Uri.parse('http://localhost:5173/a/'));

      expect(pagesNow(tester), {
        'tabs': ['http://localhost:5173/a', 'http://localhost:5173/a/'],
        'on screen': 'http://localhost:5173/a/',
      });
    },
  );

  testWidgets(
    'Given https://example.com?q=drift open from Design pages on the desktop, its view telling https://example.com/?q=drift, '
    'when https://example.com?q=drift opens again, '
    'then its page stays on screen, with no second tab, as on any host (L552).',
    (tester) async {
      final web = siteWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openLink(tester, Uri.parse('https://example.com?q=drift'));
      await viewTells(web, tester, 'https://example.com/?q=drift');

      await openLink(tester, Uri.parse('https://example.com?q=drift'));

      expect(pagesNow(tester), {
        'tabs': ['https://example.com/?q=drift'],
        'on screen': 'https://example.com/?q=drift',
      });
    },
  );
}
