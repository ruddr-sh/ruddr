import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart' show openLivePage;
import 'package:ruddr_flutter/src/shell/news.dart' show selectedChatProvider;
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show PageKey, SiteKey, pageWebProvider;
import 'package:ruddr_flutter/src/shell/side_panel.dart'
    show sideWidthsProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing, setWindowSize;
import '../support/shortcuts.dart' show typeInComposer;
import 'new_page_test.dart' show drift, testing;
import 'window_keys_test.dart'
    show clickComposer, composerHasKeys, openDesignPages, withAllDoors;

// Ctrl+Tab goes back to the chat you had open before (navigation.md,
// *Ctrl+Tab goes back to the chat you had open before*; A370): held, each
// Tab one further back through the chats in the order you opened them, an
// order that holds still until Ctrl is let go, and Ctrl+Shift+Tab the
// other way, around past either end. Each opens as its row in the list
// does, its composer taking the keys. A window key: in the box, a terminal
// and a page's view too.

final search = ChatState.search.id;
final cadernos = ChatState.cadernos.id;
final designPages = PagesPage.chat.id;

/// Opens [chats] in turn, each as a chat opens, and lets each opening end.
Future<void> openInTurn(WidgetTester tester, List<ChatId> chats) async {
  for (final chat in chats) {
    await showChat(tester, chat);
  }
}

/// Presses Ctrl+Tab, Ctrl let go after it, and lets the chat it opens come
/// in.
Future<void> pressCtrlTab(WidgetTester tester, {bool shift = false}) async {
  await pressKey(tester, LogicalKeyboardKey.tab, ctrl: true, shift: shift);
  await letPageSettle(tester);
}

/// Holds Ctrl down.
Future<void> holdCtrl(WidgetTester tester) =>
    tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);

/// Presses Tab, with Shift when [shift], whatever else is held, and lets
/// the chat it opens come in.
Future<void> pressTab(WidgetTester tester, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await letPageSettle(tester);
}

/// Lets Ctrl go.
Future<void> letGoCtrl(WidgetTester tester) async {
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Presses Ctrl+Tab, or Ctrl+Shift+Tab as [key] says, in [page]'s view,
/// Ctrl down anew in it, as its script hands both on, and lets what it
/// opens come in.
Future<void> pressCtrlTabInPage(
  WidgetTester tester,
  FakePageSurface page,
  SiteKey key,
) async {
  page
    ..tell(const PageKey(SiteKey.ctrlDown))
    ..tell(PageKey(key));
  await letPageSettle(tester);
}

/// Presses Ctrl+Tab, or Ctrl+Shift+Tab as [key] says, in [site]'s view,
/// Ctrl down anew in it, as its script hands both on, and lets what it
/// opens come in.
Future<void> pressCtrlTabInSite(
  WidgetTester tester,
  FakeSiteSurface site,
  SiteKey key,
) async {
  site
    ..press(SiteKey.ctrlDown)
    ..press(key);
  await letPageSettle(tester);
}

/// The chat the chat area shows, if any.
ChatId? shownChat(WidgetTester tester) =>
    containerOf(tester).read(selectedChatProvider);

void main() {
  group('Given Search, Cadernos and Design pages opened in turn on the desktop,', () {
    testWidgets('when Ctrl+Tab is pressed, '
        'then Cadernos opens.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await pressCtrlTab(tester);

      expect(shownChat(tester), cadernos);
    });

    testWidgets('when Ctrl+Tab is pressed, '
        "then Cadernos' composer holds the keys.", (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await pressCtrlTab(tester);

      expect(composerHasKeys(tester), isTrue);
    });

    testWidgets('when Ctrl is held and Tab pressed twice, '
        'then Search opens.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await holdCtrl(tester);
      await pressTab(tester);
      await pressTab(tester);

      expect(shownChat(tester), search);
    });

    testWidgets(
      'when Ctrl is held and Tab pressed three times, '
      'then Cadernos, Search and Design pages open in turn, past the oldest.',
      (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openInTurn(tester, [search, cadernos, designPages]);

        await holdCtrl(tester);
        await pressTab(tester);
        final first = shownChat(tester);
        await pressTab(tester);
        final second = shownChat(tester);
        await pressTab(tester);

        expect(
          [first, second, shownChat(tester)],
          [cadernos, search, designPages],
        );
      },
    );

    testWidgets('when Ctrl is held, Tab pressed twice and Shift+Tab once, '
        'then Cadernos opens.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await holdCtrl(tester);
      await pressTab(tester);
      await pressTab(tester);
      await pressTab(tester, shift: true);

      expect(shownChat(tester), cadernos);
    });

    testWidgets('when Ctrl+Shift+Tab is pressed, '
        'then Search opens, the oldest.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await pressCtrlTab(tester, shift: true);

      expect(shownChat(tester), search);
    });

    testWidgets('when Ctrl+Tab is pressed, and pressed again, '
        'then Cadernos opens, then Design pages again.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);

      await pressCtrlTab(tester);
      final first = shownChat(tester);
      await pressCtrlTab(tester);

      expect([first, shownChat(tester)], [cadernos, designPages]);
    });

    testWidgets(
      'when Ctrl is held, Tab pressed twice, Ctrl let go on Search and Ctrl+Tab pressed again, '
      'then Search opens, then Design pages.',
      (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openInTurn(tester, [search, cadernos, designPages]);

        await holdCtrl(tester);
        await pressTab(tester);
        await pressTab(tester);
        await letGoCtrl(tester);
        final letGoOn = shownChat(tester);
        await pressCtrlTab(tester);

        expect([letGoOn, shownChat(tester)], [search, designPages]);
      },
    );

    testWidgets('when Ctrl+Tab is pressed in its composer, '
        'then Cadernos opens.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);
      await clickComposer(tester);

      await pressCtrlTab(tester);

      expect(shownChat(tester), cadernos);
    });

    testWidgets(
      "when @ is written in its composer and Ctrl+Tab pressed with @'s list showing, "
      'then Cadernos opens.',
      (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openInTurn(tester, [search, cadernos, designPages]);
        await clickComposer(tester);
        await typeInComposer(tester, '@');

        await pressCtrlTab(tester);

        expect(shownChat(tester), cadernos);
      },
    );

    testWidgets(
      'when Ctrl+Shift+` starts a terminal of yours, which takes the keys, and Ctrl+Tab is pressed, '
      'then Cadernos opens, and nothing goes to the terminal.',
      (tester) async {
        final backend = withAllDoors()..startedName = 'zsh';
        await openDesignPages(tester, backend);
        await openInTurn(tester, [search, cadernos, designPages]);
        await pressKey(
          tester,
          LogicalKeyboardKey.backquote,
          ctrl: true,
          shift: true,
        );
        await deliver(tester);
        await letPageSettle(tester);

        await pressCtrlTab(tester);

        expect(
          (
            shown: shownChat(tester),
            typed: backend.typedInYours(backend.chatTerminals.last.address),
          ),
          (shown: cadernos, typed: ''),
        );
      },
    );

    testWidgets('when Cadernos is deleted and Ctrl+Tab pressed, '
        'then Search opens.', (tester) async {
      final backend = withAllDoors();
      await openDesignPages(tester, backend);
      await openInTurn(tester, [search, cadernos, designPages]);
      await backend.deleteChat(cadernos);
      await deliver(tester);

      await pressCtrlTab(tester);

      expect(shownChat(tester), search);
    });

    testWidgets('when Cadernos is archived and Ctrl+Tab pressed, '
        'then Search opens.', (tester) async {
      final backend = withAllDoors();
      await openDesignPages(tester, backend);
      await openInTurn(tester, [search, cadernos, designPages]);
      await backend.archive(cadernos);
      await deliver(tester);

      await pressCtrlTab(tester);

      expect(shownChat(tester), search);
    });

    testWidgets(
      'when Ctrl is held, Tab pressed, Cadernos archived before Ctrl is let go, then Design pages opened, Cadernos reopened without opening it, and Ctrl+Tab pressed, '
      'then Cadernos opens, then Search.',
      (tester) async {
        final backend = withAllDoors();
        await openDesignPages(tester, backend);
        await openInTurn(tester, [search, cadernos, designPages]);

        await holdCtrl(tester);
        await pressTab(tester);
        final reached = shownChat(tester);
        await backend.archive(cadernos);
        await deliver(tester);
        await letGoCtrl(tester);
        await showChat(tester, designPages);
        await backend.reopen(cadernos);
        await deliver(tester);
        await pressCtrlTab(tester);

        expect([reached, shownChat(tester)], [cadernos, search]);
      },
    );

    testWidgets(
      'when Cadernos is archived, then reopened without opening it, and Ctrl+Tab pressed, '
      'then Search opens.',
      (tester) async {
        final backend = withAllDoors();
        await openDesignPages(tester, backend);
        await openInTurn(tester, [search, cadernos, designPages]);
        await backend.archive(cadernos);
        await deliver(tester);
        await backend.reopen(cadernos);
        await deliver(tester);

        await pressCtrlTab(tester);

        expect(shownChat(tester), search);
      },
    );

    testWidgets("when kestrel's Overview opens and Ctrl+Tab is pressed, "
        'then Design pages opens, the newest.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);
      await showProject(tester, Projects.kestrel.id);

      await pressCtrlTab(tester);

      expect(shownChat(tester), designPages);
    });

    testWidgets("when kestrel's Overview opens and Ctrl+Shift+Tab is pressed, "
        'then Search opens, the oldest.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openInTurn(tester, [search, cadernos, designPages]);
      await showProject(tester, Projects.kestrel.id);

      await pressCtrlTab(tester, shift: true);

      expect(shownChat(tester), search);
    });
  });

  group(
    "Given Search, Cadernos and Design pages opened in turn on the desktop, Design pages' page in its panel,",
    () {
      testWidgets(
        'when Ctrl+Tab is pressed in the page, as its script hands it on, '
        'then Cadernos opens.',
        (tester) async {
          final web = await openDesignPages(tester, withAllDoors());
          await openInTurn(tester, [search, cadernos, designPages]);
          await openPageIn(tester);
          final page = web.shown;

          await pressCtrlTabInPage(tester, page, SiteKey.olderChat);

          expect(shownChat(tester), cadernos);
        },
      );

      testWidgets(
        'when Ctrl+Shift+Tab is pressed in the page, as its script hands it on, '
        'then Search opens.',
        (tester) async {
          final web = await openDesignPages(tester, withAllDoors());
          await openInTurn(tester, [search, cadernos, designPages]);
          await openPageIn(tester);
          final page = web.shown;

          await pressCtrlTabInPage(tester, page, SiteKey.newerChat);

          expect(shownChat(tester), search);
        },
      );

      testWidgets(
        "when Ctrl+Tab is pressed in the page, as its script hands it on, Ctrl's letting go unheard, and Ctrl+Tab pressed in Cadernos' composer, "
        'then Cadernos opens, then Design pages.',
        (tester) async {
          final web = await openDesignPages(tester, withAllDoors());
          await openInTurn(tester, [search, cadernos, designPages]);
          await openPageIn(tester);
          final page = web.shown;

          await pressCtrlTabInPage(tester, page, SiteKey.olderChat);
          final first = shownChat(tester);
          await pressCtrlTab(tester);

          expect([first, shownChat(tester)], [cadernos, designPages]);
        },
      );
    },
  );

  testWidgets(
    "Given Search, Cadernos and Design pages opened in turn on the desktop, drift's site in Design pages' panel, "
    'when Ctrl+Tab is pressed in the site, as its view hands it on, '
    'then Cadernos opens.',
    (tester) async {
      final web = siteWeb();
      await startWithPage(tester, withAllDoors(), web, frame: FakeFrame());
      await openInTurn(tester, [search, cadernos, designPages]);
      await openLink(tester, drift);
      final site = web.shownSite;

      await pressCtrlTabInSite(tester, site, SiteKey.olderChat);

      expect(shownChat(tester), cadernos);
    },
  );

  testWidgets(
    "Given Search and Cadernos opened in turn on the desktop, drift's site in Cadernos' panel, then Design pages opened, Flutter's testing docs in its panel, "
    "when Ctrl+Tab is pressed in Design pages' site, Ctrl's letting go unheard, and Ctrl+Tab pressed in Cadernos' site, each as its view hands it on, "
    'then Cadernos opens, then Design pages.',
    (tester) async {
      final web = siteWeb();
      await startWithPage(tester, withAllDoors(), web, frame: FakeFrame());
      await openInTurn(tester, [search, cadernos]);
      openLivePage(containerOf(tester).read, drift, from: cadernos);
      await letPageSettle(tester);
      final cadernosSite = web.shownSite;
      await showChat(tester, designPages);
      await openLink(tester, testing);
      final designPagesSite = web.shownSite;

      await pressCtrlTabInSite(tester, designPagesSite, SiteKey.olderChat);
      final first = shownChat(tester);
      await pressCtrlTabInSite(tester, cadernosSite, SiteKey.olderChat);

      expect([first, shownChat(tester)], [cadernos, designPages]);
    },
  );

  testWidgets(
    "Given Search and Design pages opened in turn in the phone's app, on a screen as big as a desktop's window, "
    'when Ctrl+Tab is pressed, '
    'then Design pages stays open, the key being the desktop\'s.',
    (tester) async {
      setWindowSize(tester, desktopDrawing);
      await pumpApp(
        tester,
        backend: PagesPage.backend(),
        onPhone: true,
        overrides: [
          sideWidthsProvider.overrideWithBuild(
            (_, _) => const SideWidths(rail: 320),
          ),
        ],
      );
      await openInTurn(tester, [search, designPages]);

      await pressCtrlTab(tester);

      expect(shownChat(tester), designPages);
    },
  );

  testWidgets(
    "Given Search and Design pages opened in turn in the phone's app, its screen then narrowed to the phone's, drift's site open over Design pages, "
    'when Ctrl+Tab is pressed in the site, as its view hands it on, '
    'then Design pages stays open, the key being the desktop\'s.',
    (tester) async {
      final web = siteWeb();
      setWindowSize(tester, desktopDrawing);
      await pumpApp(
        tester,
        backend: PagesPage.backend(),
        onPhone: true,
        overrides: [
          pageWebProvider.overrideWithValue(web),
          sideWidthsProvider.overrideWithBuild(
            (_, _) => const SideWidths(rail: 320),
          ),
        ],
      );
      await openInTurn(tester, [search, designPages]);
      setWindowSize(tester, phoneDrawing);
      await letPageSettle(tester);
      await openLink(tester, drift);
      final site = web.shownSite;

      await pressCtrlTabInSite(tester, site, SiteKey.olderChat);

      expect(shownChat(tester), designPages);
    },
  );

  testWidgets('Given Design pages alone opened on the desktop, '
      'when Ctrl+Tab is pressed, '
      'then Design pages stays open.', (tester) async {
    await openDesignPages(tester, withAllDoors());

    await pressCtrlTab(tester);

    expect(shownChat(tester), designPages);
  });
}
