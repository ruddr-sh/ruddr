import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuButton;
import 'package:ruddr_flutter/src/shell/chat_terminals.dart'
    show TerminalsShows;
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show chatMenu, rightClick;
import '../support/chat_terminals.dart' show yourTerminal;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart' show ChatState, FailedState;
import '../support/images.dart' show imageOf, searchScreen;
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/machine.dart' show barFigure, machinePanel, openMachinePanel;
import '../support/motion.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/phone.dart';
import '../support/sign_in.dart' show accountMenu, inAccountMenu, theR;
import '../support/terminal.dart';
import 'keys_place_test.dart' show chatField, startTerminal;
import 'keys_sheet_test.dart' show keysSheet;
import 'projects_rail_test.dart' show showView;
import 'quick_note_test.dart'
    show inCorner, noteDialog, openNoteDialog, writeNote;
import 'window_keys_test.dart' show withAllDoors;

// What opens over the window only borrows the keys (A565; A394, round 4;
// terminal.md, *Giving the keys back*): a note, a menu, a sheet or an image
// opened whole gives them back, as it closes, to the terminal or the box
// that had them, the click that opened it included.

/// What your terminals were typed, and what stands in the chat's box.
({String terminal, String message}) _typed(
  WidgetTester tester,
  FakeBackend backend,
) => (
  terminal: backend.yourTyped.keys.map(backend.typedInYours).join(),
  message: tester.widget<EditableText>(chatField).controller.text,
);

/// Presses Escape, and lets what it moves come to rest.
Future<void> _pressEscape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// Clicks what [finder] finds with the mouse, and lets what that opens or
/// closes come to rest.
Future<void> _click(WidgetTester tester, Finder finder) async {
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await settle(tester);
}

/// Opens the menu of the list's first chat, as a right-click on it does.
Future<void> _openRowMenu(WidgetTester tester) async {
  await rightClick(tester, find.byType(ChatRow).first);
  await settle(tester);
}

/// The ground of the chat's thread, clear of its words.
Offset _threadGround(WidgetTester tester) =>
    tester.getRect(find.byType(ThreadView)).topLeft + const Offset(300, 12);

/// The note's Close, and its Keep.
final _noteClose = inCorner(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Close',
  ),
);
final _noteKeep = inCorner(find.widgetWithText(Button, 'Keep'));

void main() {
  group(
    'Given a message begun in a chat, and the keys in a terminal of yours beside it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> begin(WidgetTester tester) async {
        await startTerminal(tester, backend);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
        await clickIntoTerminal(
          tester,
          yourTerminal,
          kind: PointerDeviceKind.mouse,
        );
      }

      testWidgets(
        'when a quick note is opened, closed by Escape, and ls is typed, '
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when a quick note is written, kept with Ctrl+Enter, and ls is typed, '
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await writeNote(tester, 'Buy milk');
          await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when a quick note is written, its Keep clicked, and ls is typed, '
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await writeNote(tester, 'Buy milk');
          await _click(tester, _noteKeep);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when a quick note is written, left by its Close, and ls is typed, '
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await writeNote(tester, 'Buy milk');
          await _click(tester, _noteClose);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when a quick note is opened, the message box clicked, the note closed by Escape, and ls is typed, '
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await _click(tester, chatField);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(noteDialog, findsNothing);
          expect(_typed(tester, backend).terminal, isEmpty);
          expect(_typed(tester, backend).message, contains('ls'));
        },
      );

      testWidgets(
        'when a quick note is opened, the terminal ends, the note is closed by Escape, and ls is typed, '
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await backend.endChatTerminal(backend.chatTerminals.last.address);
          await settle(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(find.byType(TerminalsShows), findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );

      testWidgets(
        "when its project's view is shown over it, then Chats again, and ls is typed, "
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await showView(tester, 'Projects');
          await showView(tester, 'Chats');
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        "when its project's view is shown over it, the chat opened from its row there, and ls is typed, "
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await showView(tester, 'Projects');
          await _click(
            tester,
            find.byWidgetPredicate(
              (widget) =>
                  widget is ChatRow &&
                  widget.chat.id == DecisionsPage.designPages.id,
            ),
          );
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend).terminal, isEmpty);
          expect(_typed(tester, backend).message, contains('ls'));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, closed by Escape, and ls is typed, "
        'then the terminal gets ls alone, no Escape.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(floatingMenus, findsNothing);
          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, closed by a click on the thread, and ls is typed, "
        'then the terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await tester.tapAt(
            _threadGround(tester),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(floatingMenus, findsNothing);
          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, closed by a drag over the thread's words, and ls is typed, "
        'then the terminal gets nothing, the words having the keys to be copied.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await tester.dragFrom(
            _threadGround(tester),
            const Offset(120, 60),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(floatingMenus, findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, the terminal ends, the menu is closed by Escape, and ls is typed, "
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await backend.endChatTerminal(backend.chatTerminals.last.address);
          await settle(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(find.byType(TerminalsShows), findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );

      testWidgets(
        "when This PC is clicked open, then the R's menu in its place, that one is closed by Escape, and ls is typed, "
        'then the terminal gets ls alone, no Escape.',
        (tester) async {
          await begin(tester);

          await openMachinePanel(tester, barFigure(Glyphs.cpu));
          final panels = machinePanel.evaluate().length;
          await _click(tester, theR);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(panels, 1);
          expect(accountMenu, findsNothing);
          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        "when Keys is opened from the R's menu, closed by Escape, and ls is typed, "
        'then the terminal gets ls alone, no Escape.',
        (tester) async {
          await begin(tester);

          await _click(tester, theR);
          await _click(tester, inAccountMenu(find.text('Keys')));
          final sheets = keysSheet.evaluate().length;
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(sheets, 1);
          expect(_typed(tester, backend), (
            terminal: 'ls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when the thread is clicked, which opens nothing, and ls is typed, '
        'then neither the terminal nor the message gets it.',
        (tester) async {
          await begin(tester);

          await tester.tapAt(
            _threadGround(tester),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when the thread is clicked, a quick note opened and closed by Escape, and ls is typed, '
        'then neither the terminal nor the message gets it.',
        (tester) async {
          await begin(tester);

          await tester.tapAt(
            _threadGround(tester),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await openNoteDialog(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(noteDialog, findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Draw the rail',
          ));
        },
      );
    },
  );

  testWidgets(
    'Given Search, a message in it with a screenshot, and the keys in a terminal of yours beside it, '
    'when the screenshot is clicked open, closed by Escape, and ls is typed, '
    'then the terminal gets ls alone, no Escape.',
    (tester) async {
      final screen = searchScreen();
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThreadWithShot},
        images: {(ChatState.search.id, ChatState.searchShotId): screen},
      )..startedName = 'zsh';
      setWindowSize(tester, besideWindow);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);
      await pressKey(
        tester,
        LogicalKeyboardKey.backquote,
        ctrl: true,
        shift: true,
      );
      await settle(tester);

      await _click(tester, imageOf(screen, within: find.byType(ThreadView)));
      final whole = find.byType(WholeImage).evaluate().length;
      await _pressEscape(tester);
      await typeWord(tester, 'ls');

      expect(whole, 1);
      expect(_typed(tester, backend), (terminal: 'ls', message: ''));
    },
  );

  group(
    "Given a message begun in a chat, and the keys in its agent's terminal,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = DecisionsPage.backend()
              ..screens[DecisionsPage.designPages.id] = FailedState.screen,
      );

      Future<void> begin(WidgetTester tester) async {
        setWindowSize(tester, besideWindow);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, DecisionsPage.designPages.id);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
        containerOf(
          tester,
        ).read(openScreenProvider.notifier).open(DecisionsPage.designPages.id);
        await settle(tester);
        await clickIntoTerminal(
          tester,
          find.byType(ScreenView),
          kind: PointerDeviceKind.mouse,
        );
      }

      testWidgets(
        "when its project's view is shown over it, then Chats again, and ls is typed, "
        "then the agent's terminal gets ls alone.",
        (tester) async {
          await begin(tester);

          await showView(tester, 'Projects');
          await showView(tester, 'Chats');
          await typeWord(tester, 'ls');

          expect(backend.typedIn(DecisionsPage.designPages.id), 'ls');
        },
      );

      testWidgets(
        'when a quick note is opened, closed by Escape, and ls is typed, '
        'then the agent\'s terminal gets ls alone.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(backend.typedIn(DecisionsPage.designPages.id), 'ls');
        },
      );

      testWidgets(
        'when This PC is clicked open, closed by Escape, and ls is typed, '
        'then the agent\'s terminal gets ls alone, no Escape.',
        (tester) async {
          await begin(tester);

          await openMachinePanel(tester, barFigure(Glyphs.cpu));
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(machinePanel, findsNothing);
          expect(backend.typedIn(DecisionsPage.designPages.id), 'ls');
        },
      );
    },
  );

  group(
    "Given a message begun in a chat's box, your cursor after its first word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> begin(WidgetTester tester) async {
        await startTerminal(tester, backend);
        await tester.tap(chatField, kind: PointerDeviceKind.mouse);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
      }

      testWidgets(
        'when a quick note is written, its Keep clicked, and ls is typed, '
        'then the message gets ls at your cursor.',
        (tester) async {
          await begin(tester);

          await openNoteDialog(tester);
          await writeNote(tester, 'Buy milk');
          await _click(tester, _noteKeep);
          await typeWord(tester, 'ls');

          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, closed by Escape, and ls is typed, "
        'then the message gets ls at your cursor.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(floatingMenus, findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );

      testWidgets(
        "when a chat's menu is opened by a right-click, closed by a click on the thread, and ls is typed, "
        'then the message gets ls at your cursor.',
        (tester) async {
          await begin(tester);

          await _openRowMenu(tester);
          await tester.tapAt(
            _threadGround(tester),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(floatingMenus, findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );

      testWidgets(
        "when Keys is opened from the R's menu, closed by Escape, and ls is typed, "
        'then the message gets ls at your cursor.',
        (tester) async {
          await begin(tester);

          await _click(tester, theR);
          await _click(tester, inAccountMenu(find.text('Keys')));
          await _pressEscape(tester);
          await typeWord(tester, 'ls');

          expect(keysSheet, findsNothing);
          expect(_typed(tester, backend), (
            terminal: '',
            message: 'Drawls the rail',
          ));
        },
      );
    },
  );

  testWidgets(
    "Given the phone, a message begun in a chat's box and its keyboard put down, "
    "when the chat's menu is opened by a tap, and closed by a tap over it, "
    'then the keyboard stays down.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await pumpApp(tester, backend: withAllDoors(), onPhone: true);
      await showChat(tester, PagesPage.chat.id);
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
      FocusManager.instance.primaryFocus!.unfocus();
      await settle(tester);

      await tester.tap(find.byType(ChatMenuButton));
      await settle(tester);
      final menus = chatMenu.evaluate().length;
      await tester.tapAt(const Offset(200, 60));
      await settle(tester);

      expect(menus, 1);
      expect(chatMenu, findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );
}
