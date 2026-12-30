import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/phone/page_screen.dart' show DecisionsScreen;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show NewChatProjectChip;
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageKey, SiteKey;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;
import 'package:ruddr_flutter/src/shell/screen_view.dart' show ScreenView;

import '../support/app.dart';
import '../support/chat_find.dart' show chatFindCursor, openChatFind;
import '../support/chat_terminals.dart' show tabsRead;
import '../support/decision_fixtures.dart';
import '../support/keys.dart';
import '../support/list_find.dart' as list_find show findHasKeys;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneStack, setWindowSize;
import '../support/routines.dart' show panelButton;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'new_page_test.dart' show drift, livePagesOf, testing;
import 'quick_note_test.dart' show noteDialog, pressNewNote;

// The window's keys (navigation.md, *Doors, menus and keys*, rule 5, and
// *Keys for what's used most*; doors/p1 A): Ctrl+N, Ctrl+F, F2 and Ctrl+1
// to 3 wherever the focus is in a chat, its composer and its panel's boxes
// included; a live page's keys while it shows in the panel; and Escape and
// Ctrl+Shift+N from inside a page's view, which hands them on.

/// Design pages with its page, its decisions and its threads, so that its
/// header has all three doors.
FakeBackend withAllDoors() => PagesPage.backend(
  lines: Threaded.items,
  chatThreads: {PagesPage.chat.id: Threaded.threads},
  threadItems: Threaded.threadItems,
);

/// Starts on Design pages, on [backend], in the desktop's window, its
/// panel closed.
Future<FakePageWeb> openDesignPages(
  WidgetTester tester,
  FakeBackend backend,
) async {
  final web = FakePageWeb();
  await startWithPage(tester, backend, web, frame: FakeFrame());
  return web;
}

/// Starts on Design pages in the desktop's window, drift's page live in
/// its panel.
Future<FakePageWeb> openDrift(WidgetTester tester) async {
  final web = siteWeb();
  await startWithPage(tester, withAllDoors(), web, frame: FakeFrame());
  await openLink(tester, drift);
  return web;
}

/// Clicks the open chat's composer, which takes the keys.
Future<void> clickComposer(WidgetTester tester) async {
  await tester.tap(composerField);
  await tester.pump();
}

/// Opens Design pages' Threads and clicks the panel's own box, which takes
/// the keys.
Future<void> clickThreadsBox(WidgetTester tester) async {
  await goThrough(tester, PanelKind.threads);
  await tester.tap(
    find.descendant(of: newThreadBox, matching: find.byType(EditableText)).last,
  );
  await tester.pump();
}

/// Opens the note dialog with Ctrl+Shift+N, its box taking the keys.
Future<void> openNoteBox(WidgetTester tester) async {
  await pressNewNote(tester);
  await letPageSettle(tester);
}

/// Narrows the desktop's window to 500 points, the phone's frame's width.
Future<void> narrowTo500(WidgetTester tester) async {
  setWindowSize(tester, const Size(500, 800));
  await letPageSettle(tester);
}

/// Whether the Find of the list showing holds the keys.
bool findHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(FindField),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

/// Whether the box of the panel's Threads holds the keys.
bool threadsBoxHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find
          .descendant(of: newThreadBox, matching: find.byType(EditableText))
          .last,
    )
    .focusNode
    .hasFocus;

/// Whether the open chat's composer holds the keys.
bool composerHasKeys(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).focusNode.hasFocus;

/// What the side panel shows, and whether it is open.
({bool open, PanelKind shows}) panelShows(WidgetTester tester) {
  final panel = panelOf(tester);
  return (open: panel.open, shows: panel.shows);
}

void main() {
  group(
    'Given Design pages open on the desktop, with its page, decisions and threads,',
    () {
      testWidgets('when Ctrl+N is pressed in its composer, '
          'then a new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsOneWidget);
      });

      testWidgets("when Ctrl+N is pressed in its Threads' box, "
          'then a new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickThreadsBox(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsOneWidget);
      });

      testWidgets(
        'when its Pages are opened and Ctrl+F pressed in its composer, '
        'then the Find of its pages holds the keys.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await clickComposer(tester);
          await goThrough(tester, PanelKind.pages);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await tester.pump();

          expect(findHasKeys(tester), isTrue);
        },
      );

      testWidgets(
        "when All is clicked in the rail, its Pages opened by Ctrl+1 and Ctrl+F pressed, "
        'then the Find of its pages holds the keys.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await tester.tap(find.text('All'), kind: PointerDeviceKind.mouse);
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.digit1, ctrl: true);
          await letPageSettle(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await tester.pump();

          expect(findHasKeys(tester), isTrue);
        },
      );

      testWidgets("when Ctrl+F is pressed in its Threads' box, "
          'then the Find of its threads holds the keys.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickThreadsBox(tester);

        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await tester.pump();

        expect(findHasKeys(tester), isTrue);
      });

      testWidgets(
        'when its Decisions are opened and Ctrl+F pressed in its composer, '
        'then the Find of its decisions holds the keys.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await clickComposer(tester);
          await goThrough(tester, PanelKind.decisions);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await tester.pump();

          expect(findHasKeys(tester), isTrue);
        },
      );

      testWidgets('when Ctrl+F is pressed in its composer, its panel closed, '
          "then the chat's own Find holds the keys (small-r7/p2 A).", (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await openChatFind(tester);

        expect(chatFindCursor(tester).keys, isTrue);
      });

      testWidgets('when F2 is pressed in its composer, '
          "then the chat's name turns into its field.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await tester.pump();
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(ChatName),
            matching: find.byType(NameField),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when F2 is pressed in its Threads' box, "
          "then the chat's name turns into its field.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickThreadsBox(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await tester.pump();
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(ChatName),
            matching: find.byType(NameField),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when A context with no window's line is clicked and F2 pressed in its card's box, "
        'then its title turns into its field, and the chat\'s name stays.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tester.tap(
            find
                .descendant(
                  of: cardOf(Threaded.context),
                  matching: find.byType(EditableText),
                )
                .last,
          );
          await tester.pump();

          await pressKey(tester, LogicalKeyboardKey.f2);
          await tester.pump();
          await tester.pump();

          expect(
            (
              title: find
                  .descendant(
                    of: cardOf(Threaded.context),
                    matching: find.byType(NameField),
                  )
                  .evaluate()
                  .length,
              name: find
                  .descendant(
                    of: find.byType(ChatName),
                    matching: find.byType(NameField),
                  )
                  .evaluate()
                  .length,
            ),
            (title: 1, name: 0),
          );
        },
      );

      testWidgets('when Ctrl+1 is pressed in its composer, '
          'then the panel opens on its Pages.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit1, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.pages));
      });

      testWidgets('when Ctrl+2 is pressed in its composer, '
          'then the panel opens on its Decisions.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.decisions));
      });

      testWidgets('when Ctrl+2 is pressed twice in its composer, '
          'then the panel closes (A793).', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);

        expect(panelOf(tester).open, isFalse);
      });

      testWidgets(
        'when its Decisions is given the window and Ctrl+2 is pressed, '
        'then its Decisions keeps the window.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(panelButton('Expand'));
          await letPageSettle(tester);

          await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
          await letPageSettle(tester);

          expect(panelShows(tester), (open: true, shows: PanelKind.decisions));
          expect(panelOf(tester).fillsWindow, isTrue);
        },
      );

      testWidgets('when Ctrl+3 is pressed in its composer, '
          'then the panel opens on its Threads.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.threads));
      });

      testWidgets("when Ctrl+2 is pressed in its Threads' box, "
          'then the panel shows its Decisions.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickThreadsBox(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.decisions));
      });

      testWidgets('when its Pages are open and Ctrl+3 pressed in their Find, '
          'then the panel shows its Threads.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.pages);
        await tester.tap(
          find.descendant(
            of: find.byType(FindField),
            matching: find.byType(EditableText),
          ),
        );
        await tester.pump();

        await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.threads));
      });

      testWidgets("when Ctrl+1 is pressed in its Threads' box, "
          'then the panel shows its Pages.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickThreadsBox(tester);

        await pressKey(tester, LogicalKeyboardKey.digit1, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.pages));
      });
    },
  );

  testWidgets(
    'Given Brief open on the desktop, a chat with no thread, its panel closed, '
    'when Ctrl+3 is pressed in its composer, '
    'then the panel stays closed.',
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await showChat(tester, DecisionsPage.brief.id);
      await clickComposer(tester);

      await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
      await letPageSettle(tester);

      expect(panelOf(tester).open, isFalse);
    },
  );

  group(
    'Given Design pages open on the desktop, the note dialog open over it, its box holding the keys,',
    () {
      testWidgets('when Ctrl+N is pressed, '
          'then a new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openNoteBox(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsOneWidget);
      });

      testWidgets('when Ctrl+2 is pressed, '
          'then the panel shows its decisions.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openNoteBox(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.decisions));
      });
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its Pages showing, the note dialog open over them, its box holding the keys, '
    'when Ctrl+F is pressed, '
    'then the Find of its pages holds the keys.',
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await goThrough(tester, PanelKind.pages);
      await openNoteBox(tester);

      await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
      await tester.pump();

      expect(findHasKeys(tester), isTrue);
    },
  );

  group(
    'Given Design pages open in a desktop window narrowed to 500 points,',
    () {
      testWidgets('when Ctrl+N is pressed in its composer, '
          'then a new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await narrowTo500(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(find.byType(NewChatProjectChip), findsOneWidget);
      });

      testWidgets('when Ctrl+2 is pressed in its composer, '
          'then its decisions show.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await narrowTo500(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);

        expect(find.byType(DecisionsScreen), findsOneWidget);
      });

      testWidgets('when Ctrl+K is pressed in its composer, '
          'then Home shows, the cursor in its Find (A660).', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await narrowTo500(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await letPageSettle(tester);

        expect(
          (
            screens: phoneStack(tester).join(', '),
            keys: list_find.findHasKeys(tester, find.byType(Home)),
          ),
          (screens: 'Home', keys: true),
        );
      });

      testWidgets('when Alt+← is pressed in its composer, '
          'then Home shows (A660).', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await narrowTo500(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.arrowLeft, alt: true);
        await letPageSettle(tester);

        expect(phoneStack(tester), ['Home']);
      });
    },
  );

  testWidgets(
    "Given Design pages' page open, the window then narrowed to 500 points, "
    'when Ctrl+Shift+N is pressed in the page, as its script hands it on, '
    'then the note dialog opens.',
    (tester) async {
      final web = await openDesignPages(tester, withAllDoors());
      await openPageIn(tester);
      await narrowTo500(tester);

      web.shown.tell(const PageKey(SiteKey.newNote));
      await letPageSettle(tester);

      expect(noteDialog, findsOneWidget);
    },
  );

  group("Given drift's page live in Design pages' panel,", () {
    testWidgets('when Ctrl+W is pressed in its composer, '
        'then the page closes.', (tester) async {
      await openDrift(tester);
      await clickComposer(tester);

      await pressKey(tester, LogicalKeyboardKey.keyW, ctrl: true);
      await letPageSettle(tester);

      expect(livePagesOf(tester), isEmpty);
    });

    testWidgets(
      "when its site goes on to Flutter's testing docs and Alt+← is pressed in its composer, "
      "then the page goes back to drift's.",
      (tester) async {
        final web = await openDrift(tester);
        web.shownSite.go(testing);
        await letPageSettle(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.arrowLeft, alt: true);
        await letPageSettle(tester);

        expect(livePagesOf(tester), [drift]);
      },
    );

    testWidgets('when Escape is pressed in the page, as its view hands it on, '
        'then the panel closes, back on the chat it was opened from.', (
      tester,
    ) async {
      final web = await openDrift(tester);

      web.shownSite.press(SiteKey.escape);
      await letPageSettle(tester);

      expect(panelOf(tester).open, isFalse);
    });

    testWidgets(
      'when Ctrl+Shift+N is pressed in the page, as its view hands it on, '
      'then the note dialog opens.',
      (tester) async {
        final web = await openDrift(tester);

        web.shownSite.press(SiteKey.newNote);
        await letPageSettle(tester);

        expect(noteDialog, findsOneWidget);
      },
    );
  });

  group("Given Design pages' page in its panel,", () {
    testWidgets(
      'when Ctrl+Shift+` is pressed in the page, as its script hands it on, and ls typed, '
      'then a terminal of yours starts in Design pages, the panel shows it, and ls goes to it (terminal/p5 D).',
      (tester) async {
        final backend = withAllDoors()..startedName = 'zsh';
        final web = await openDesignPages(tester, backend);
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.newTerminal));
        await deliver(tester);
        await letPageSettle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.pump();

        expect(backend.startedTerminals, [PagesPage.chat.id]);
        expect(tabsRead(tester), ['zsh']);
        expect(backend.typedInYours(backend.chatTerminals.last.address), 'ls');
      },
    );

    testWidgets(
      "when Ctrl+` is pressed in the page, as its script hands it on, "
      "then Design pages' agent's terminal opens (terminal/p5 D).",
      (tester) async {
        final backend = PagesPage.backend(
          chats: [
            for (final chat in DecisionsPage.chats)
              chat.id == PagesPage.chat.id
                  ? chat.copyWith(agentId: 't3')
                  : chat,
          ],
        );
        final web = await openDesignPages(tester, backend);
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.terminal));
        await deliver(tester);
        await letPageSettle(tester);

        expect(find.byType(ScreenView), findsOneWidget);
      },
    );

    testWidgets(
      'when Ctrl+N is pressed in the page, as its script hands it on, '
      'then a new chat opens.',
      (tester) async {
        final web = await openDesignPages(tester, withAllDoors());
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.newChat));
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsOneWidget);
      },
    );

    testWidgets(
      'when Ctrl+K is pressed in the page, as its script hands it on, '
      "then the rail's Find opens with the keys (small-r7/p2 A).",
      (tester) async {
        final web = await openDesignPages(tester, withAllDoors());
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.findChat));
        await letPageSettle(tester);

        expect(list_find.findHasKeys(tester, find.byType(Rail)), isTrue);
      },
    );

    testWidgets(
      'when Escape is pressed in the page, as its script hands it on, '
      'then the panel closes, back on the chat it was opened from.',
      (tester) async {
        final web = await openDesignPages(tester, withAllDoors());
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.escape));
        await letPageSettle(tester);

        expect(panelOf(tester).open, isFalse);
      },
    );

    testWidgets(
      'when Ctrl+Shift+N is pressed in the page, as its script hands it on, '
      'then the note dialog opens.',
      (tester) async {
        final web = await openDesignPages(tester, withAllDoors());
        await openPageIn(tester);

        web.shown.tell(const PageKey(SiteKey.newNote));
        await letPageSettle(tester);

        expect(noteDialog, findsOneWidget);
      },
    );
  });
}
