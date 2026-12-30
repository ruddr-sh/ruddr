import 'dart:convert' show utf8;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_root.dart' show demoOpensNoWebWords;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NewNoteCard;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show CodeShows, codeShowsProvider;

import '../support/calls.dart' show containerOf;
import '../support/file_links.dart' show docOnScreen, linkedDocs;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'files_markdown_test.dart' show filesBackend;
import 'markdown_page_changes_test.dart'
    show markdownFile, markdownPage, pageOf;
import 'head_beside_page_test.dart'
    show clickPageTitle, headButtonPiece, pageTitle, siteOnScreen;
import 'new_page_test.dart' show drift, livePagesOf, testing, transactions;
import 'site_clicks_test.dart' show glanceBox, glanceButton, restOnGlanceEdge;
import 'up_one_level_test.dart' show pressEscape;
import 'warm_chat_test.dart' show panelOf, previewOf, searchOverDesignPages;

// A link on a page of Ruddr's (live.md, *A link on a page*; A727): it opens in
// a tab beside the page, as the same link in a message does, and the page
// stays where you left it, its title at the head's left bringing it back. A
// middle click opens it behind, Shift+click in a Glance over the page, and a
// window the page asks for in front. Another file of the page's opens in its
// place, and Escape and ‹ bring the page back first.

/// Starts on Design pages with the decisions page beside it, scrolled 640 down,
/// each site it opens titled as its site tells it.
Future<FakePageWeb> openPageScrolled(WidgetTester tester) async {
  final web = siteWeb()
    ..siteTitles.addAll({
      drift: 'drift',
      testing: 'Testing Flutter apps',
      transactions: 'Transactions',
    });
  await startWithPage(tester, PagesPage.backend(), web);
  await openPageIn(tester);
  web.shown
    ..y = 640
    ..tellPlaces();
  await letPageSettle(tester);
  return web;
}

/// threads.md as it links drift, in a paragraph of its own.
final _driftDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  '${CodeFiles.threadsDocText}\nIts messages are kept in [drift]($drift).\n',
);
const _inDrift = 'Its messages are kept in drift.';

/// A paragraph that links the plan of the berths beside its page, at a part of it.
const _toPlan = 'The [plan](plan.html?tide=low#north) has them all.';
const _planned = 'The plan has them all.';
final _berths = pageOf(markdownFile, topic: 'threads');

/// Shift+clicks that link on the page on screen, and waits out what that moves.
Future<void> glanceDrift(WidgetTester tester) =>
    clickRead(tester, _inDrift, 'drift', held: LogicalKeyboardKey.shiftLeft);

/// Starts on kestrel's Files with threads.md open in it, read as its page.
Future<FakePageWeb> startOnThreadsDoc(WidgetTester tester) async {
  final web = siteWeb();
  await showFilesOn(tester, filesBackend([_driftDoc]), web);
  await openFileInFiles(tester, CodeFiles.threadsDoc);
  return web;
}

/// The page the side panel shows, by its number; null while a site does.
PageId? pageOnScreen(WidgetTester tester) =>
    containerOf(tester).read(sidePanelProvider).pageShown;

/// How many toasts say [words].
int toastsSaying(String words) => find.text(words).evaluate().length;

void main() {
  readsSemantics();

  group('Given the decisions page docked beside Design pages, scrolled 640 down,', () {
    testWidgets(
      'when its link to drift is clicked, '
      "then drift opens in a tab in front, the page's title at the head's left, and the page's own view loads nothing more.",
      (tester) async {
        final web = await openPageScrolled(tester);
        final loads = web.shown.loads.length;

        web.shown.asks(SiteLink(drift, LinkWay.front));
        await letPageSettle(tester);

        expect(
          {
            'tabs': livePagesOf(tester),
            'on screen': siteOnScreen(tester),
            'page': pageTitle.hitTestable().evaluate().length,
            'loads': web.shown.loads.length - loads,
          },
          {
            'tabs': [drift],
            'on screen': drift,
            'page': 1,
            'loads': 0,
          },
        );
      },
    );

    testWidgets(
      "when its link to drift is clicked and the page's title is clicked, "
      'then the page is back in the view it was in, 640 down, never loaded again.',
      (tester) async {
        final web = await openPageScrolled(tester);
        final loads = web.shown.loads.length;

        web.shown.asks(SiteLink(drift, LinkWay.front));
        await letPageSettle(tester);
        await clickPageTitle(tester);

        expect(
          {
            'page': pageOnScreen(tester),
            'views': web.surfaces.length,
            'loads': web.shown.loads.length - loads,
            'down': web.shown.y,
          },
          {'page': PagesPage.id, 'views': 1, 'loads': 0, 'down': 640.0},
        );
      },
    );

    testWidgets(
      'when its link to drift is clicked, the page is brought back and the link is clicked again, '
      'then the one tab at drift is in front.',
      (tester) async {
        final web = await openPageScrolled(tester);

        web.shown.asks(SiteLink(drift, LinkWay.front));
        await letPageSettle(tester);
        await clickPageTitle(tester);
        web.shown.asks(SiteLink(drift, LinkWay.front));
        await letPageSettle(tester);

        expect(
          {'tabs': livePagesOf(tester), 'on screen': siteOnScreen(tester)},
          {
            'tabs': [drift],
            'on screen': drift,
          },
        );
      },
    );

    testWidgets('when its link to drift is clicked and Escape pressed, '
        'then the page is on screen again.', (tester) async {
      final web = await openPageScrolled(tester);

      web.shown.asks(SiteLink(drift, LinkWay.front));
      await letPageSettle(tester);
      await pressEscape(tester);

      expect(pageOnScreen(tester), PagesPage.id);
    });

    testWidgets('when its link to drift is middle-clicked, '
        "then drift's tab stands beside the page, the page still on screen.", (
      tester,
    ) async {
      final web = await openPageScrolled(tester);

      web.shown.asks(SiteLink(drift, LinkWay.behind));
      await letPageSettle(tester);

      expect(
        {'tabs': livePagesOf(tester), 'page': pageOnScreen(tester)},
        {
          'tabs': [drift],
          'page': PagesPage.id,
        },
      );
    });

    testWidgets(
      'when it asks for a window at drift, as its link to _blank does, '
      'then a tab in front takes that window, which loads drift itself.',
      (tester) async {
        final web = await openPageScrolled(tester);

        web.shown.asks(SiteLink(drift, LinkWay.front, window: 7));
        await letPageSettle(tester);

        expect(
          {
            'on screen': siteOnScreen(tester),
            'window': web.shownSite.window,
            'loads': web.shownSite.loads,
          },
          {'on screen': drift, 'window': 7, 'loads': <Uri>[]},
        );
      },
    );

    testWidgets(
      'when its link to drift is clicked with Shift, '
      'then a Glance stands over the panel with drift loaded in it, no tab added, the page still on screen under it.',
      (tester) async {
        final web = await openPageScrolled(tester);

        web.shown.asks(SiteLink(drift, LinkWay.glance));
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.hitTestable().evaluate().length,
            'loads': web.shownSite.loads,
            'tabs': livePagesOf(tester),
            'page': pageOnScreen(tester),
          },
          {
            'glance': 1,
            'loads': [drift],
            'tabs': <Uri>[],
            'page': PagesPage.id,
          },
        );
      },
    );

    testWidgets(
      'when it would go to other.html, a file its version lacks, '
      'then the toast says it isn\'t part of this page, and the page stays.',
      (tester) async {
        final web = await openPageScrolled(tester);

        web.shown.tell(const PageLacks('other.html'));
        await tester.pump();
        await tester.pump();

        expect(
          {
            'toast': toastsSaying("other.html isn't part of this page"),
            'page': pageOnScreen(tester),
            'tabs': livePagesOf(tester),
          },
          {'toast': 1, 'page': PagesPage.id, 'tabs': <Uri>[]},
        );
        await letPageSettle(tester);
      },
    );
  });

  group(
    'Given the decisions page docked beside Design pages, a Glance of its link to drift open over it,',
    () {
      testWidgets(
        'when Escape is pressed, '
        'then the Glance closes, its view let go, the page still on screen.',
        (tester) async {
          final web = await openPageScrolled(tester);
          web.shown.asks(SiteLink(drift, LinkWay.glance));
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(
            {
              'glance': glanceBox.evaluate().length,
              'gone': web.shownSite.disposed,
              'page': pageOnScreen(tester),
            },
            {'glance': 0, 'gone': true, 'page': PagesPage.id},
          );
        },
      );

      testWidgets("when Escape is pressed in the Glance's own view, "
          'then the Glance closes, the page still on screen.', (tester) async {
        final web = await openPageScrolled(tester);
        web.shown.asks(SiteLink(drift, LinkWay.glance));
        await letPageSettle(tester);

        web.shownSite.press(SiteKey.escape);
        await letPageSettle(tester);

        expect(
          {'glance': glanceBox.evaluate().length, 'page': pageOnScreen(tester)},
          {'glance': 0, 'page': PagesPage.id},
        );
      });

      testWidgets(
        'when Open as a tab is clicked, '
        "then drift is a tab in front in the Glance's own view, never loaded again.",
        (tester) async {
          final web = await openPageScrolled(tester);
          web.shown.asks(SiteLink(drift, LinkWay.glance));
          await letPageSettle(tester);
          await restOnGlanceEdge(tester);

          await tester.tap(glanceButton('Open as a tab'));
          await letPageSettle(tester);

          expect(
            {
              'glance': glanceBox.evaluate().length,
              'tabs': livePagesOf(tester),
              'on screen': siteOnScreen(tester),
              'loads': [for (final site in web.sites) site.loads],
            },
            {
              'glance': 0,
              'tabs': [drift],
              'on screen': drift,
              'loads': [
                [drift],
              ],
            },
          );
        },
      );

      testWidgets("when the chat's decisions are listed in the page's place, "
          'then the Glance goes with the page.', (tester) async {
        final web = await openPageScrolled(tester);
        web.shown.asks(SiteLink(drift, LinkWay.glance));
        await letPageSettle(tester);

        containerOf(
          tester,
        ).read(sidePanelProvider.notifier).listDecisions(PagesPage.chat.id);
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.evaluate().length,
            'gone': web.shownSite.disposed,
          },
          {'glance': 0, 'gone': true},
        );
      });
    },
  );

  testWidgets(
    'Given the decisions page given the window beside Design pages, '
    'when its link to drift is clicked, '
    "then drift opens in a tab in front, the panel keeping the window, the page's title at the head's left.",
    (tester) async {
      final web = siteWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageExpanded(tester);

      web.shown.asks(SiteLink(drift, LinkWay.front));
      await letPageSettle(tester);

      expect(
        {
          'on screen': siteOnScreen(tester),
          'window': containerOf(tester).read(sidePanelProvider).expanded,
          'page': pageTitle.hitTestable().evaluate().length,
        },
        {'on screen': drift, 'window': true, 'page': 1},
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on threads.md, read as its page, "
    'when its link to drift is clicked, '
    'then drift opens in a tab in front, threads.md still on screen beside it.',
    (tester) async {
      await startOnThreadsDoc(tester);

      await clickRead(tester, _inDrift, 'drift');

      expect(
        {'on screen': siteOnScreen(tester), 'doc': docOnScreen(tester)},
        {'on screen': drift, 'doc': 'threads.md'},
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on threads.md, read as its page, "
    'when its link to drift is clicked with Shift, '
    'then a Glance stands over Files with drift loaded in it, no tab added, the page still under it (A731).',
    (tester) async {
      final web = await startOnThreadsDoc(tester);

      await glanceDrift(tester);

      expect(
        {
          'glance': glanceBox.hitTestable().evaluate().length,
          'loads': web.shownSite.loads,
          'tabs': livePagesOf(tester),
          'page': readBlock(_inDrift).evaluate().length,
        },
        {
          'glance': 1,
          'loads': [drift],
          'tabs': <Uri>[],
          'page': 1,
        },
      );
    },
  );

  group(
    "Given kestrel's Files on threads.md, read as its page, a Glance of its link to drift open over them,",
    () {
      testWidgets(
        'when Escape is pressed, '
        'then the Glance closes, its view let go, threads.md still on screen.',
        (tester) async {
          final web = await startOnThreadsDoc(tester);
          await glanceDrift(tester);

          await pressEscape(tester);

          expect(
            {
              'glance': glanceBox.evaluate().length,
              'gone': web.shownSite.disposed,
              'doc': docOnScreen(tester),
            },
            {'glance': 0, 'gone': true, 'doc': 'threads.md'},
          );
        },
      );

      testWidgets(
        'when Open as a tab is clicked, '
        "then drift is a tab in front in the Glance's own view, never loaded again, threads.md still on screen beside it.",
        (tester) async {
          final web = await startOnThreadsDoc(tester);
          await glanceDrift(tester);
          await restOnGlanceEdge(tester);

          await tester.tap(glanceButton('Open as a tab'));
          await letPageSettle(tester);

          expect(
            {
              'glance': glanceBox.evaluate().length,
              'on screen': siteOnScreen(tester),
              'loads': [for (final site in web.sites) site.loads],
              'doc': docOnScreen(tester),
            },
            {
              'glance': 0,
              'on screen': drift,
              'loads': [
                [drift],
              ],
              'doc': 'threads.md',
            },
          );
        },
      );

      testWidgets("when Code's Work is shown in Files' place, "
          'then the Glance goes with them, its view let go.', (tester) async {
        final web = await startOnThreadsDoc(tester);
        await glanceDrift(tester);

        containerOf(tester)
            .read(codeShowsProvider(Projects.kestrel.id).notifier)
            .show(CodeShows.work);
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.evaluate().length,
            'gone': web.shownSite.disposed,
          },
          {'glance': 0, 'gone': true},
        );
      });
    },
  );

  group(
    "Given threads.md read as its page in Brief's Code door, a Glance of its link to drift open over it,",
    () {
      Future<FakePageWeb> glanceInDoor(WidgetTester tester) async {
        final web = siteWeb();
        await startOnKestrel(tester, linkedDocs(files: [_driftDoc]), web: web);
        await openCodeDoor(tester, CodeWork.brief.id);
        await showDoorsFiles(tester);
        await openInTree(tester, ['docs', 'features', 'threads.md']);
        await glanceDrift(tester);
        return web;
      }

      testWidgets('when Escape is pressed, '
          'then the Glance closes, threads.md still on screen in the door.', (
        tester,
      ) async {
        final web = await glanceInDoor(tester);
        final stood = glanceBox.hitTestable().evaluate().length;

        await pressEscape(tester);

        expect(
          {
            'stood': stood,
            'glance': glanceBox.evaluate().length,
            'gone': web.shownSite.disposed,
            'doc': docOnScreen(tester),
          },
          {'stood': 1, 'glance': 0, 'gone': true, 'doc': 'threads.md'},
        );
      });

      testWidgets(
        'when Open as a tab is clicked, '
        "then drift is a tab in front in the Glance's own view, never loaded again.",
        (tester) async {
          final web = await glanceInDoor(tester);
          await restOnGlanceEdge(tester);

          await tester.tap(glanceButton('Open as a tab'));
          await letPageSettle(tester);

          expect(
            {
              'glance': glanceBox.evaluate().length,
              'on screen': siteOnScreen(tester),
              'loads': [for (final site in web.sites) site.loads],
            },
            {
              'glance': 0,
              'on screen': drift,
              'loads': [
                [drift],
              ],
            },
          );
        },
      );

      testWidgets("when Brief's decisions are listed in the door's place, "
          'then the Glance goes with it, its view let go.', (tester) async {
        final web = await glanceInDoor(tester);

        containerOf(
          tester,
        ).read(sidePanelProvider.notifier).listDecisions(CodeWork.brief.id);
        await letPageSettle(tester);

        expect(
          {
            'glance': glanceBox.evaluate().length,
            'gone': web.shownSite.disposed,
          },
          {'glance': 0, 'gone': true},
        );
      });
    },
  );

  group(
    'Given the demo, which opens no web pages, a page docked beside its chat,',
    () {
      Future<FakePageWeb> openInDemo(WidgetTester tester) async {
        final web = siteWeb();
        await startWithPage(
          tester,
          PagesPage.backend(),
          web,
          overrides: [webShutProvider.overrideWithValue(demoOpensNoWebWords)],
        );
        await openPageIn(tester);
        return web;
      }

      testWidgets(
        'when a link on the page is clicked, '
        'then the toast says the demo opens no web pages, and the page stays.',
        (tester) async {
          final web = await openInDemo(tester);

          web.shown.asks(SiteLink(drift, LinkWay.front));
          await tester.pump();
          await tester.pump();

          expect(
            {
              'toast': toastsSaying(demoOpensNoWebWords),
              'tabs': livePagesOf(tester),
              'page': pageOnScreen(tester),
            },
            {'toast': 1, 'tabs': <Uri>[], 'page': PagesPage.id},
          );
          await letPageSettle(tester);
        },
      );

      testWidgets(
        'when a link on the page is middle-clicked, '
        'then the toast says the demo opens no web pages, and no tab comes.',
        (tester) async {
          final web = await openInDemo(tester);

          web.shown.asks(SiteLink(drift, LinkWay.behind));
          await tester.pump();
          await tester.pump();

          expect(
            {
              'toast': toastsSaying(demoOpensNoWebWords),
              'tabs': livePagesOf(tester),
            },
            {'toast': 1, 'tabs': <Uri>[]},
          );
          await letPageSettle(tester);
        },
      );
    },
  );

  group(
    'Given the decisions page docked beside Design pages, at #d-card and 640 down, a link in it having taken its view to another file its version keeps,',
    () {
      Future<FakePageWeb> openAside(WidgetTester tester) async {
        final web = await openPageScrolled(tester);
        web.shown.tell(const PageAt(address: '#d-card'));
        await letPageSettle(tester);
        web.shown.goesToFileBeside();
        await letPageSettle(tester);
        return web;
      }

      testWidgets('when Escape is pressed, '
          'then the page is back at #d-card, 640 down, still on screen.', (
        tester,
      ) async {
        final web = await openAside(tester);

        await pressEscape(tester);

        expect(
          {
            'at': web.shown.loads.single.fragment,
            'down': web.shown.scrolledTo,
            'page': pageOnScreen(tester),
          },
          {
            'at': 'd-card',
            'down': [640.0],
            'page': PagesPage.id,
          },
        );
      });

      testWidgets(
        "when the head's ‹ is clicked, which says it goes back to the page, "
        'then the page is back at #d-card, still on screen.',
        (tester) async {
          final web = await openAside(tester);

          await tester.tap(
            headButtonPiece('Back to ${PagesPage.page.titleLabel}'),
          );
          await letPageSettle(tester);

          expect(
            {
              'at': web.shown.loads.single.fragment,
              'page': pageOnScreen(tester),
            },
            {'at': 'd-card', 'page': PagesPage.id},
          );
        },
      );

      testWidgets('when a note is clicked on the other file, '
          "then no note begins, since its element isn't the page's.", (
        tester,
      ) async {
        final web = await openAside(tester);

        web.shown.tell(
          const PageNoteClick(
            path: '#other',
            tag: 'p',
            text: 'Another file',
            rect: Rect.fromLTWH(20, 20, 100, 20),
            viewport: Size(472, 800),
            address: '',
          ),
        );
        await letPageSettle(tester);

        expect(find.byType(NewNoteCard), findsNothing);
      });
    },
  );

  group(
    'Given a Markdown page of berths docked beside Design pages, read down to berth 30, whose link leads to the plan its version keeps beside it,',
    () {
      Future<FakePageWeb> openBerths(WidgetTester tester) async {
        final web = siteWeb();
        final backend =
            markdownPage(v1: '${berthsTo(30)}\n\n$_toPlan\n\n${berthsTo(30)}\n')
              ..setPageFile(
                PagesPage.id,
                1,
                'docs/features/plan.html',
                utf8.encode('<!doctype html><title>The plan</title>'),
              );
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await readDownTo(tester, endOfRead(tester) / 2);
        return web;
      }

      testWidgets(
        'when the link is clicked, '
        'then the plan stands in the page\'s place, at the part the link names.',
        (tester) async {
          final web = await openBerths(tester);

          await clickRead(tester, _planned, 'plan');

          expect(
            {
              'at': web.shown.loads.map((url) => '$url'.split('/v1/').last),
              'back': headButtonPiece(
                'Back to ${_berths.titleLabel}',
              ).evaluate().length,
              'page': drawnPage.evaluate().length,
            },
            {
              'at': ['docs/features/plan.html?tide=low#north'],
              'back': 1,
              'page': 0,
            },
          );
        },
      );

      testWidgets('when the link is clicked and Escape is pressed, '
          'then the page is back, as far down as it was.', (tester) async {
        await openBerths(tester);
        final stood = depthOfRead(tester);

        await clickRead(tester, _planned, 'plan');
        await pressEscape(tester);
        await letPageSettle(tester);

        expect(
          (page: drawnPage.evaluate().length, down: depthOfRead(tester)),
          (page: 1, down: stood),
        );
      });
    },
  );

  group(
    'Given the decisions page docked beside Design pages, at #d-card and 640 down, a link in it having taken its view to another file its version keeps, whose load failed,',
    () {
      Future<FakePageWeb> openFailed(WidgetTester tester) async {
        final web = await openPageScrolled(tester);
        web.shown.tell(const PageAt(address: '#d-card'));
        await letPageSettle(tester);
        web.shown.failsToFileBeside(
          Uri.parse(
            'http://127.0.0.1:41234/p1/v1/design/decisions/drawing.html',
          ),
        );
        await letPageSettle(tester);
        return web;
      }

      testWidgets('when Escape is pressed, '
          'then the page is back at #d-card, 640 down, still on screen.', (
        tester,
      ) async {
        final web = await openFailed(tester);

        await pressEscape(tester);

        expect(
          {
            'at': web.shown.loads.single.fragment,
            'down': web.shown.scrolledTo,
            'page': pageOnScreen(tester),
          },
          {
            'at': 'd-card',
            'down': [640.0],
            'page': PagesPage.id,
          },
        );
      });

      testWidgets(
        "when the head's ‹ is clicked, which says it goes back to the page, "
        'then the page is back at #d-card, still on screen.',
        (tester) async {
          final web = await openFailed(tester);

          await tester.tap(
            headButtonPiece('Back to ${PagesPage.page.titleLabel}'),
          );
          await letPageSettle(tester);

          expect(
            {
              'at': web.shown.loads.single.fragment,
              'page': pageOnScreen(tester),
            },
            {'at': 'd-card', 'page': PagesPage.id},
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search open, and Design pages' decisions page in the preview its row shows as the pointer rests on it with Ctrl held, "
    'when the pointer goes to the page in the preview and clicks there, '
    'then the preview is gone, and nothing opened.',
    (tester) async {
      final web = siteWeb();
      final mouse = await searchOverDesignPages(
        tester,
        PagesPage.backend(),
        web,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
      await previewOf(tester, mouse, PagesPage.chat.id);
      final page = tester.getCenter(panelOf(PagesPage.chat.id));

      await mouse.moveTo(page);
      await settle(tester);
      await mouse.down(page);
      await mouse.up();
      await letPageSettle(tester);

      expect(
        {
          'preview': find.text('Preview').evaluate().length,
          'pages': livePagesOf(tester),
        },
        {'preview': 0, 'pages': <Uri>[]},
      );
    },
  );
}
