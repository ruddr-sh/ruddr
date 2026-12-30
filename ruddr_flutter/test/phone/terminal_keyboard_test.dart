import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/keys_sheet.dart' show KeysSheet;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../shell/live_terminal_test.dart' show letItDraw;
import '../shell/screen_view_test.dart' show pressCtrlC;
import '../support/app.dart';
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show fakeClipboard, setClipboardText;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';
import '../shell/terminal_drop_test.dart'
    show bringScreen, dropUndrawn, searchWithBash;
import 'chat_terminals_test.dart' show sheetKey;
import 'emergency_test.dart'
    show
        emergency,
        keyboardField,
        keysNote,
        onScreen,
        pumpThrough,
        pushRetryFixScreen,
        tapTerminal;
import 'push_test.dart' show rowOf;

// A real keyboard in the phone's view of a terminal (A627; terminal.md, *On
// the phone*), a window as narrow as a phone's or a keyboard attached to one,
// and its row of keys: what a drop, an end and what you selected do to them.

/// Retry fix's agent stopped at Claude's dialog, ready on its terminal.
FakeBackend retryFixReady() => FakeBackend(
  chats: FailedState.atRest(FailedState.blocked),
  threads: {ChatState.retryFix.id: FailedState.thread},
)..screens[ChatState.retryFix.id] = 'ready';

/// What was typed into Retry fix's agent's terminal.
String typedIn(FakeBackend backend) => backend.typedIn(ChatState.retryFix.id);

/// Ctrl+C's question.
Finder get asks => onScreen(find.text('Send Ctrl+C to the agent?'));

/// How opaque the key reading [label] is drawn in the row over the box.
double keyShows(WidgetTester tester, String label) =>
    drawnOpacityOf(tester, onScreen(find.text(label)));

/// What the phone's keyboard gives the field as it composes [word] in it,
/// after the two spaces the field rests on.
TextEditingValue composing(String word) => TextEditingValue(
  text: '  $word',
  selection: TextSelection.collapsed(offset: 2 + word.length),
  composing: TextRange(start: 2, end: 2 + word.length),
);

/// What it gives the field once [text] is all in, nothing composed.
TextEditingValue committed(String text) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: text.length),
);

void main() {
  group(
    "Given Retry fix's screen open in a desktop window narrowed to a phone's size, "
    'and its terminal holding your keys,',
    () {
      late FakeBackend backend;

      setUp(() => backend = retryFixReady());

      Future<void> narrowed(WidgetTester tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await tester.tap(rowOf('Retry fix · pebble_sync'));
        await settle(tester);
        await tester.tap(find.text('Open its terminal'));
        await settle(tester);
        tester.view.physicalSize = phoneDrawing;
        await tester.pump();
        await settle(tester);
        await tapTerminal(tester);
        await settle(tester);
      }

      testWidgets('when you press Up, Tab, Esc and Shift+Tab in turn, '
          'then the agent gets each, and the keys stay yours.', (tester) async {
        await narrowed(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester);

        expect(
          typedIn(backend),
          '${keyBytes.up}${keyBytes.tab}${keyBytes.esc}\x1b[Z',
        );
        expect(drawnOpacityOf(tester, keysNote), 1);
      });

      testWidgets('when you press Ctrl+C and then Enter, '
          'then it asks first, and the agent gets Ctrl+C.', (tester) async {
        await narrowed(tester);

        await pressCtrlC(tester);
        await settle(tester);
        final asked = (asks.evaluate().length, typedIn(backend));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);

        expect(asked, (1, ''));
        expect(typedIn(backend), keyBytes.ctrlC);
      });

      testWidgets('when you press Ctrl+C and then Esc, '
          'then its question goes, and the agent gets nothing.', (
        tester,
      ) async {
        await narrowed(tester);

        await pressCtrlC(tester);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(asks, findsNothing);
        expect(typedIn(backend), isEmpty);
      });

      testWidgets('when you press Ctrl+V, git push on the clipboard, '
          'then the agent gets git push.', (tester) async {
        setClipboardText(tester, 'git push');
        await narrowed(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(typedIn(backend), 'git push');
      });

      testWidgets('when you press Ctrl+`, '
          'then the terminal gives your keys back, its screen staying.', (
        tester,
      ) async {
        await narrowed(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(
          tester.widget<EditableText>(keyboardField).focusNode.hasFocus,
          isFalse,
        );
        expect(emergency, findsOneWidget);
        expect(typedIn(backend), isEmpty);
      });
    },
  );

  group(
    "Given Retry fix's screen pushed on the phone, a keyboard attached to it, "
    'and its terminal holding your keys,',
    () {
      late FakeBackend backend;

      setUp(() => backend = retryFixReady());

      testWidgets('when you press Esc, '
          'then the agent gets Esc, and its screen stays.', (tester) async {
        await pushRetryFixScreen(tester, backend);
        await tapTerminal(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpThrough(tester);

        expect(typedIn(backend), keyBytes.esc);
        expect(emergency, findsOneWidget);
      });

      testWidgets('when you press Ctrl+/, '
          "then Ruddr's Keys opens, and the agent gets nothing (A660).", (
        tester,
      ) async {
        await pushRetryFixScreen(tester, backend);
        await tapTerminal(tester);

        await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
        await pumpThrough(tester);

        expect(find.byType(KeysSheet), findsOneWidget);
        expect(typedIn(backend), isEmpty);
      });

      testWidgets(
        'when you press a, which its field then types as the keyboard says it, '
        'then the agent gets a once.',
        (tester) async {
          await pushRetryFixScreen(tester, backend);
          await tapTerminal(tester);

          final taken = await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
          // The phone gives the field what a key types once no one took it.
          if (!taken) tester.testTextInput.enterText('  a');
          await tester.pump();

          expect(typedIn(backend), 'a');
        },
      );
    },
  );

  group(
    "Given Retry fix's screen pushed on the phone, and its terminal holding your keys,",
    () {
      late FakeBackend backend;

      setUp(() => backend = retryFixReady());

      testWidgets(
        'when you compose é during a drop, and the keyboard ends it once the new screen is there, '
        'then the agent gets none of it, and gets the a you type next.',
        (tester) async {
          await pushRetryFixScreen(tester, backend);
          await tapTerminal(tester);

          await dropUndrawn(tester, backend);
          tester.testTextInput.updateEditingValue(composing('é'));
          await tester.pump();
          await bringScreen(tester, backend, 'Delete the branch?');
          final after = tester
              .widget<EditableText>(keyboardField)
              .controller
              .text;
          tester.testTextInput.updateEditingValue(committed('${after}a'));
          await letItDraw(tester);

          expect(typedIn(backend), 'a');
        },
      );

      testWidgets(
        'when its watch drops as you compose é, and its new screen comes, '
        'then nothing of é is left for the keyboard to end.',
        (tester) async {
          await pushRetryFixScreen(tester, backend);
          await tapTerminal(tester);
          final rests = tester
              .widget<EditableText>(keyboardField)
              .controller
              .value;

          tester.testTextInput.updateEditingValue(composing('é'));
          await tester.pump();
          await dropUndrawn(tester, backend);
          await bringScreen(tester, backend, 'Delete the branch?');

          expect(
            tester.widget<EditableText>(keyboardField).controller.value,
            rests,
          );
          expect(typedIn(backend), isEmpty);
        },
      );
    },
  );

  group("Given Retry fix's screen pushed on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = retryFixReady());

    testWidgets(
      'when its watch drops, its screen on its way as long as a view says it is, and you tap ⏎, '
      'then its keys have dimmed, and the agent gets nothing.',
      (tester) async {
        await pushRetryFixScreen(tester, backend);
        final before = keyShows(tester, '⏎');

        backend.screens.remove(ChatState.retryFix.id);
        backend.dropTerminal(ChatState.retryFix.id);
        await letItDraw(tester);
        await tester.pump(onItsWayAfter);
        await settle(tester);
        await tester.tap(onScreen(find.text('⏎')));
        backend.printOnTerminal(ChatState.retryFix.id, 'Delete the branch?');
        final dimmed = keyShows(tester, '⏎');
        await letItDraw(tester);
        await settle(tester);

        expect(dimmed, lessThan(before));
        expect(keyShows(tester, '⏎'), before);
        expect(typedIn(backend), isEmpty);
      },
    );

    testWidgets("when its agent's program ends and you hold ready and tap ^C, "
        'then ^C alone is lit, and copies ready.', (tester) async {
      await pushRetryFixScreen(tester, backend);
      final clipboard = fakeClipboard(tester);

      backend.endTerminal(ChatState.retryFix.id);
      await letItDraw(tester);
      await tester.longPressAt(
        terminalCellOf(tester, emergency, 'ready', at: 2),
      );
      await settle(tester);
      final lit = (
        copies: keyShows(tester, '^C'),
        esc: keyShows(tester, 'Esc') < 1,
      );
      await tester.tap(onScreen(find.text('^C')));
      await settle(tester);

      expect(lit, (copies: 1.0, esc: true));
      expect(clipboard.text, 'ready');
      expect(asks, findsNothing);
    });
  });

  testWidgets(
    'Given bash, a terminal of yours of Search, open on the phone, taken held in port 3000 is taken, '
    'when you tap ^C twice, '
    'then the first copies taken, and the second goes to its shell.',
    (tester) async {
      final backend = searchWithBash();
      await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);
      await openTerminals(tester);
      await letItDraw(tester);
      final clipboard = fakeClipboard(tester);
      await tester.longPressAt(
        terminalCellOf(tester, terminalsSheet, 'taken', at: 2),
      );
      await settle(tester);

      await tester.tap(sheetKey('^C'));
      await tester.pump();
      final typedFirst = backend.typedInYours('t-bash');
      await tester.tap(sheetKey('^C'));
      await tester.pump();

      expect(clipboard.text, 'taken');
      expect(typedFirst, isEmpty);
      expect(backend.typedInYours('t-bash'), keyBytes.ctrlC);
    },
  );

  testWidgets(
    'Given bash, a terminal of yours of Search, on the phone, ended at 14:20, '
    "when you open the chat's terminals, "
    'then it says that it ended at 14:20.',
    (tester) async {
      final backend = searchWithBash()
        ..exitChatTerminal('t-bash', at: DateTime(2026, 11, 6, 14, 20));
      await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);

      await openTerminals(tester);
      await letItDraw(tester);
      await settle(tester);

      final note = find.descendant(
        of: find.descendant(
          of: terminalsSheet,
          matching: find.byType(PhoneTerminal),
        ),
        matching: find.text('Ended at 14:20'),
      );
      expect(drawnOpacityOf(tester, note), 1);
    },
  );

  group("Given Retry fix's screen pushed over its chat on an iPhone,", () {
    late FakeBackend backend;

    setUp(() => backend = retryFixReady());

    testWidgets(
      "when a finger goes from the screen's left edge to its middle, 30 degrees down, over its terminal, "
      'then its chat is back.',
      (tester) async {
        await pushRetryFixScreen(tester, backend);

        final finger = await tester.startGesture(
          Offset(6, terminalShows(tester, emergency).top + 40),
        );
        for (var step = 0; step < 60; step++) {
          await finger.moveBy(const Offset(4, 2.3));
          await tester.pump(const Duration(milliseconds: 8));
        }
        await finger.up();
        await pumpThrough(tester);
        await settle(tester);

        expect(emergency, findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}
