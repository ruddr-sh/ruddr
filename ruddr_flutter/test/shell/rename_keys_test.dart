import 'dart:ui' show ViewFocusState;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThread;
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show ThreadTitle, ThreadWhole;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageList, PageNoteShows, ThreadFocus;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageKey, SiteKey;

import '../support/app.dart';
import '../support/chat_menu.dart' show chooseInChatMenu, showAgentsPage;
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'new_chat_name_test.dart'
    show newChatName, newChatNameField, openNewChat;
import 'project_rename_test.dart' show nameField, sheetSays;
import 'quick_note_test.dart' show noteDialog, pressNewNote;
import 'web_view_focus_test.dart' show tellWindowFocus;
import 'window_keys_test.dart'
    show clickComposer, openDesignPages, withAllDoors;

// F2's rename takes the cursor in each of its places (A393; the owner's
// note n14 on design page 97): the thread the panel shows, a new chat not
// started yet, a project's Overview and the chat, from the window and from
// inside a page's view, which hands F2 on. With another box holding the
// keys, the field opened without them, so Escape went to that box and up a
// level, closing the thread in the panel, or the note dialog over an
// Overview. The menu's Rename still puts the cursor in the field.

/// Whether the field [field] finds holds the cursor.
bool holdsCursor(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).focusNode.hasFocus;

/// The field the open chat's name turns into.
Finder get chatNameField => find.descendant(
  of: find.byType(ChatName),
  matching: find.byType(EditableText),
);

/// The field [thread]'s title turns into, in its card's head.
Finder titleFieldOf(ChatThread thread) => find.descendant(
  of: headOfCard(thread),
  matching: find.byType(EditableText),
);

/// Clicks the box in [thread]'s card, which takes the keys.
Future<void> clickCardBox(WidgetTester tester, ChatThread thread) async {
  await tester.tap(
    find
        .descendant(of: cardOf(thread), matching: find.byType(EditableText))
        .last,
  );
  await tester.pump();
}

/// Types [words] where the cursor is, as the keyboard does, and presses
/// Enter there.
Future<void> typeAndEnter(WidgetTester tester, String words) async {
  tester.testTextInput.enterText(words);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
}

/// Presses F2 in the window, types [words] where the cursor is, as the
/// keyboard does, then presses Escape, and lets each move end.
Future<void> f2TypeThenEscape(WidgetTester tester, String words) async {
  await pressKey(tester, LogicalKeyboardKey.f2);
  await settle(tester);
  tester.testTextInput.enterText(words);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// What the window asked of Windows' focus for its view since the test
/// last forgot it, in turn.
List<ViewFocusState> focusAsked(WidgetTester tester) => [
  for (final asked in tester.binding.platformDispatcher.testFocusEvents)
    if (asked.viewId == tester.view.viewId) asked.state,
];

void main() {
  group(
    'Given Design pages open on the desktop, its page open in the panel and its composer holding the cursor,',
    () {
      testWidgets('when F2 is pressed, '
          "then the chat's name's field holds the cursor.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await openPageIn(tester);
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);

        expect(holdsCursor(tester, chatNameField), isTrue);
      });

      testWidgets(
        'when F2 is pressed, Plan the release typed and Enter pressed, '
        'then the server renames Design pages Plan the release.',
        (tester) async {
          final backend = withAllDoors();
          await openDesignPages(tester, backend);
          await openPageIn(tester);
          await clickComposer(tester);

          await pressKey(tester, LogicalKeyboardKey.f2);
          await settle(tester);
          await typeAndEnter(tester, 'Plan the release');

          expect(backend.renamed, [(PagesPage.chat.id, 'Plan the release')]);
        },
      );

      testWidgets(
        'when F2 is pressed, Plan the release typed and Escape pressed, '
        'then the chat keeps its name, renamed nothing.',
        (tester) async {
          final backend = withAllDoors();
          await openDesignPages(tester, backend);
          await openPageIn(tester);
          await clickComposer(tester);

          await f2TypeThenEscape(tester, 'Plan the release');

          expect(
            (
              renamed: backend.renamed.length,
              field: chatNameField.evaluate().length,
            ),
            (renamed: 0, field: 0),
          );
        },
      );

      testWidgets(
        'when F2 is pressed, Plan the release typed and Escape pressed, '
        'then the panel still shows its page.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await openPageIn(tester);
          await clickComposer(tester);

          await f2TypeThenEscape(tester, 'Plan the release');

          expect(
            (open: panelOf(tester).open, page: panelOf(tester).pageShown),
            (open: true, page: PagesPage.id),
          );
        },
      );
    },
  );

  group(
    'Given Design pages open on the desktop, A context with no window open in the panel and its card\'s box holding the cursor,',
    () {
      testWidgets('when F2 is pressed, '
          "then the thread's title's field holds the cursor.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await tapThenSettle(tester, lineOf(Threaded.context));
        await clickCardBox(tester, Threaded.context);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);

        expect(holdsCursor(tester, titleFieldOf(Threaded.context)), isTrue);
      });

      testWidgets(
        'when F2 is pressed, Context for the release typed and Enter pressed, '
        'then the server retitles the thread Context for the release.',
        (tester) async {
          final backend = withAllDoors();
          await openDesignPages(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await clickCardBox(tester, Threaded.context);

          await pressKey(tester, LogicalKeyboardKey.f2);
          await settle(tester);
          await typeAndEnter(tester, 'Context for the release');

          expect(backend.threadsRetitled, [
            (Threaded.context.id, 'Context for the release'),
          ]);
        },
      );

      testWidgets(
        'when F2 is pressed, Context for the release typed and Escape pressed, '
        'then the thread keeps its title, retitled nothing.',
        (tester) async {
          final backend = withAllDoors();
          await openDesignPages(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await clickCardBox(tester, Threaded.context);

          await f2TypeThenEscape(tester, 'Context for the release');

          expect(
            (
              retitled: backend.threadsRetitled.length,
              field: titleFieldOf(Threaded.context).evaluate().length,
            ),
            (retitled: 0, field: 0),
          );
        },
      );

      testWidgets(
        'when F2 is pressed, Context for the release typed and Escape pressed, '
        'then the panel still shows the thread.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await tapThenSettle(tester, lineOf(Threaded.context));
          await clickCardBox(tester, Threaded.context);

          await f2TypeThenEscape(tester, 'Context for the release');

          expect(
            (open: panelOf(tester).open, thread: panelOf(tester).threadShows),
            (open: true, thread: ThreadFocus(Threaded.context.id)),
          );
        },
      );
    },
  );

  group(
    'Given a new chat opened from Search, its composer holding the cursor,',
    () {
      testWidgets('when F2 is pressed, '
          "then its name's field holds the cursor.", (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);

        expect(holdsCursor(tester, newChatNameField), isTrue);
      });

      testWidgets(
        'when F2 is pressed, Plan the release typed and Enter pressed, '
        'then its header reads Plan the release.',
        (tester) async {
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await clickComposer(tester);

          await pressKey(tester, LogicalKeyboardKey.f2);
          await settle(tester);
          await typeAndEnter(tester, 'Plan the release');

          expect(newChatName('Plan the release'), findsOneWidget);
        },
      );

      testWidgets(
        'when F2 is pressed, Plan the release typed and Escape pressed, '
        'then its header reads New chat, its field closed.',
        (tester) async {
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await clickComposer(tester);

          await f2TypeThenEscape(tester, 'Plan the release');

          expect(
            (
              named: newChatName('New chat').evaluate().length,
              field: newChatNameField.evaluate().length,
            ),
            (named: 1, field: 0),
          );
        },
      );
    },
  );

  group(
    "Given pebble_sync's Overview open, the note dialog's box holding the cursor,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      /// Shows pebble_sync's Overview and opens the note dialog over it
      /// with Ctrl+Shift+N, its box taking the keys.
      Future<void> writeNoteOverOverview(WidgetTester tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        await pressNewNote(tester);
        await settle(tester);
      }

      testWidgets('when F2 is pressed, '
          "then its name's field holds the cursor.", (tester) async {
        await writeNoteOverOverview(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);

        expect(holdsCursor(tester, nameField), isTrue);
      });

      testWidgets('when F2 is pressed, sync_engine typed and Enter pressed, '
          'then the sheet asks to rename pebble_sync to sync_engine.', (
        tester,
      ) async {
        await writeNoteOverOverview(tester);

        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);
        await typeAndEnter(tester, 'sync_engine');

        expect(
          sheetSays(tester).firstOrNull,
          'Rename pebble_sync to sync_engine',
        );
      });

      testWidgets('when F2 is pressed, sync_engine typed and Escape pressed, '
          "then its name's field closes, no sheet asking.", (tester) async {
        await writeNoteOverOverview(tester);

        await f2TypeThenEscape(tester, 'sync_engine');

        expect(
          (field: nameField.evaluate().length, sheet: sheetSays(tester).length),
          (field: 0, sheet: 0),
        );
      });

      testWidgets('when F2 is pressed, sync_engine typed and Escape pressed, '
          'then the note dialog still shows.', (tester) async {
        await writeNoteOverOverview(tester);

        await f2TypeThenEscape(tester, 'sync_engine');

        expect(noteDialog, findsOneWidget);
      });
    },
  );

  group(
    "Given Design pages open on the desktop, its page open in the panel, its view holding Windows' focus,",
    () {
      /// Opens Design pages on [backend], its page in the panel, and gives
      /// the page's view Windows' focus, as a click in it does, after its
      /// composer had the keys; then forgets what the window asked of the
      /// focus so far.
      Future<FakePageWeb> givePageViewTheFocus(
        WidgetTester tester,
        FakeBackend backend,
      ) async {
        final web = await openDesignPages(tester, backend);
        await openPageIn(tester);
        await clickComposer(tester);
        tellWindowFocus(tester, focused: false);
        await tester.pump();
        tester.binding.platformDispatcher.resetFocusedViewTestValues();
        return web;
      }

      /// The page's view in [web] hands F2 on, Windows gives the window its
      /// focus back, as it does once the window asks for it, [words] are
      /// typed where the cursor is and Escape pressed, each move ending.
      Future<void> handF2TypeThenEscape(
        WidgetTester tester,
        FakePageWeb web,
        String words,
      ) async {
        web.shown.tell(const PageKey(SiteKey.rename));
        await settle(tester);
        tellWindowFocus(tester, focused: true);
        await tester.pump();
        tester.testTextInput.enterText(words);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      }

      testWidgets('when its view hands F2 on, '
          "then the chat's name's field holds the cursor.", (tester) async {
        final web = await givePageViewTheFocus(tester, withAllDoors());

        web.shown.tell(const PageKey(SiteKey.rename));
        await settle(tester);

        expect(holdsCursor(tester, chatNameField), isTrue);
      });

      testWidgets('when its view hands F2 on, '
          "then the window asks Windows for its focus.", (tester) async {
        final web = await givePageViewTheFocus(tester, withAllDoors());

        web.shown.tell(const PageKey(SiteKey.rename));
        await settle(tester);

        expect(focusAsked(tester), [ViewFocusState.focused]);
      });

      testWidgets(
        'when its view hands F2 on, Windows gives the window its focus, Plan the release is typed and Enter pressed, '
        'then the server renames Design pages Plan the release.',
        (tester) async {
          final backend = withAllDoors();
          final web = await givePageViewTheFocus(tester, backend);

          web.shown.tell(const PageKey(SiteKey.rename));
          await settle(tester);
          tellWindowFocus(tester, focused: true);
          await tester.pump();
          await typeAndEnter(tester, 'Plan the release');

          expect(backend.renamed, [(PagesPage.chat.id, 'Plan the release')]);
        },
      );

      testWidgets(
        'when its view hands F2 on, Windows gives the window its focus, Plan the release is typed and Escape pressed, '
        'then the chat keeps its name, renamed nothing.',
        (tester) async {
          final backend = withAllDoors();
          final web = await givePageViewTheFocus(tester, backend);

          await handF2TypeThenEscape(tester, web, 'Plan the release');

          expect(
            (
              renamed: backend.renamed.length,
              field: chatNameField.evaluate().length,
            ),
            (renamed: 0, field: 0),
          );
        },
      );

      testWidgets(
        'when its view hands F2 on, Windows gives the window its focus, Plan the release is typed and Escape pressed, '
        'then the panel still shows its page.',
        (tester) async {
          final web = await givePageViewTheFocus(tester, withAllDoors());

          await handF2TypeThenEscape(tester, web, 'Plan the release');

          expect(
            (open: panelOf(tester).open, page: panelOf(tester).pageShown),
            (open: true, page: PagesPage.id),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open on the desktop, its page given the window with its note n1's thread open, its view holding Windows' focus,",
    () {
      /// Opens Design pages on [backend], its page given the window with
      /// note n1's thread open, which covers the chat and its name, and
      /// gives the page's view Windows' focus, as a click in it does.
      Future<FakePageWeb> givePageTheWindow(
        WidgetTester tester,
        FakeBackend backend,
      ) async {
        final web = await openDesignPages(tester, backend);
        await openPageExpanded(tester, shows: const PageNoteShows('n1'));
        tellWindowFocus(tester, focused: false);
        await tester.pump();
        return web;
      }

      testWidgets('when its view hands F2 on and Collapse is then clicked, '
          "then the chat's name shows beside the page, no field open for it.", (
        tester,
      ) async {
        final web = await givePageTheWindow(
          tester,
          PagesPage.backend(view: PagesPage.v1),
        );

        web.shown.tell(const PageKey(SiteKey.rename));
        await settle(tester);
        await tapThenSettle(tester, iconNamed('Collapse'));

        expect(
          (
            expanded: panelOf(tester).expanded,
            names: find.byType(ChatName).evaluate().length,
            fields: chatNameField.evaluate().length,
          ),
          (expanded: false, names: 1, fields: 0),
        );
      });

      testWidgets('when its view hands F2 on and then Escape, '
          'then the page, still given the window, folds the note thread.', (
        tester,
      ) async {
        final web = await givePageTheWindow(
          tester,
          PagesPage.backend(view: PagesPage.v1),
        );

        web.shown.tell(const PageKey(SiteKey.rename));
        await settle(tester);
        web.shown.tell(const PageKey(SiteKey.escape));
        await settle(tester);

        expect(
          (
            expanded: panelOf(tester).expanded,
            shows: panelOf(tester).pageShows,
          ),
          (expanded: true, shows: const PageList()),
        );
      });
    },
  );

  testWidgets(
    'Given Design pages in a desktop window snapped to half the screen, its page open in the panel over the chat, its view holding Windows\' focus, '
    'when its view hands F2 on and Close the panel is then clicked, '
    "then the chat's name shows again, no field open for it.",
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(
        tester,
        PagesPage.backend(view: PagesPage.v1),
        web,
        frame: FakeFrame(),
        size: halfScreenWindow,
      );
      await openPageIn(tester);
      tellWindowFocus(tester, focused: false);
      await tester.pump();

      web.shown.tell(const PageKey(SiteKey.rename));
      await settle(tester);
      tellWindowFocus(tester, focused: true);
      await tester.pump();
      await tapThenSettle(tester, iconNamed('Close the panel'));

      expect(
        (
          open: panelOf(tester).open,
          names: find.byType(ChatName).hitTestable().evaluate().length,
          fields: chatNameField.evaluate().length,
        ),
        (open: false, names: 1, fields: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, A context given the whole panel and its reply box holding the cursor, '
    'when F2 is pressed, '
    "then the thread's title's field holds the cursor.",
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await tapThenSettle(tester, lineOf(Threaded.context));
      await tapThenSettle(tester, iconNamed('Open in the panel'));
      final box = find.descendant(
        of: find.byType(ThreadWhole),
        matching: find.byType(EditableText),
      );
      await tester.tap(box.last);
      await tester.pump();

      await pressKey(tester, LogicalKeyboardKey.f2);
      await settle(tester);

      expect(
        holdsCursor(
          tester,
          find.descendant(
            of: find.descendant(
              of: find.byType(ThreadWhole),
              matching: find.byType(ThreadTitle),
            ),
            matching: find.byType(EditableText),
          ),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its composer holding the cursor, '
    "when Rename is chosen in its chat's menu, "
    "then the chat's name's field holds the cursor.",
    (tester) async {
      // The menu's items are found by what a screen reader reads.
      final semantics = tester.ensureSemantics();
      await openDesignPages(tester, withAllDoors());
      await clickComposer(tester);

      await chooseInChatMenu(tester, 'Rename');
      semantics.dispose();

      expect(holdsCursor(tester, chatNameField), isTrue);
    },
  );
}
