import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/key_layout_reader.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/key_layouts.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/threads.dart' show restOn;
import 'keyboard_layouts_test.dart' show letItOpen, linux, retryFix, windows;
import 'keys_sheet_test.dart' show keysOf, keysSheet, pressShowKeys;
import 'live_terminal_test.dart' show screenView;
import 'mac_keys_test.dart' show mac;

// A shortcut of a sign is named by the key that does it on the keyboard you
// type on now (L637): beside a menu's item, in a tip, on Keys' sheet and in
// a line that names it. The names follow as you turn to another layout, and
// are a US keyboard's where the layout can't be read.

/// Opens Retry fix, its agent in a terminal, typing on [keyboard].
Future<void> openTypingOn(
  WidgetTester tester,
  FakeBackend backend,
  TypedOn keyboard,
) async {
  setWindowSize(tester, desktopDrawing);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [keyLayoutReaderProvider.overrideWithValue(keyboard)],
  );
  openChat(tester, ChatState.retryFix.id);
  await tester.pump();
  await settle(tester);
}

/// Opens the open chat's ⋯.
Future<void> openItsMenu(WidgetTester tester) async {
  await tester.tap(headerMenu);
  await settle(tester);
}

/// The key beside the menu's item [label].
String? keyBeside(WidgetTester tester, String label) => tester
    .widgetList<Text>(
      find.descendant(of: menuItem(label), matching: find.byType(Text)),
    )
    .last
    .data;

/// The signs' shortcuts, as Keys' sheet names them.
({String? terminal, String? newTerminal, String? keys}) onSheet(
  WidgetTester tester,
) => (
  terminal: keysOf(tester, 'Open its terminal'),
  newTerminal: keysOf(tester, 'New terminal'),
  keys: keysOf(tester, 'Show the keys'),
);

void main() {
  readsSemantics();

  group('Given Retry fix open on Windows, typing on a US keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+`.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+`');
    }, variant: windows);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+`.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+`'),
        findsOneWidget,
      );
    }, variant: windows);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+`, Ctrl+Shift+` and Ctrl+/.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+`',
        newTerminal: 'Ctrl+Shift+`',
        keys: 'Ctrl+/',
      ));
    }, variant: windows);
  });

  group('Given Retry fix open on Windows, typing on a Brazilian keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), "Ctrl+'");
    }, variant: windows);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        "then its tip names Ctrl+Shift+'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: "Ctrl+Shift+'"),
        findsOneWidget,
      );
    }, variant: windows);

    testWidgets("when Keys' sheet opens, "
        "then it names Ctrl+', Ctrl+Shift+' and Ctrl+/.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: "Ctrl+'",
        newTerminal: "Ctrl+Shift+'",
        keys: 'Ctrl+/',
      ));
    }, variant: windows);
  });

  group('Given Retry fix open on Windows, typing on a German keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+^.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+^');
    }, variant: windows);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+^.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+^'),
        findsOneWidget,
      );
    }, variant: windows);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+^, Ctrl+Shift+^ and Ctrl+Shift+7.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+^',
        newTerminal: 'Ctrl+Shift+^',
        keys: 'Ctrl+Shift+7',
      ));
    }, variant: windows);
  });

  group('Given Retry fix open on Windows, typing on a French keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+².", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+²');
    }, variant: windows);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+².', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+²'),
        findsOneWidget,
      );
    }, variant: windows);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+², Ctrl+Shift+² and Ctrl+Shift+:.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+²',
        newTerminal: 'Ctrl+Shift+²',
        keys: 'Ctrl+Shift+:',
      ));
    }, variant: windows);
  });

  group('Given Retry fix open on Linux, typing on a US keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+`.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+`');
    }, variant: linux);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+`.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+`'),
        findsOneWidget,
      );
    }, variant: linux);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+`, Ctrl+Shift+` and Ctrl+/.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+`',
        newTerminal: 'Ctrl+Shift+`',
        keys: 'Ctrl+/',
      ));
    }, variant: linux);
  });

  group('Given Retry fix open on Linux, typing on a Brazilian keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), "Ctrl+'");
    }, variant: linux);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        "then its tip names Ctrl+Shift+'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: "Ctrl+Shift+'"),
        findsOneWidget,
      );
    }, variant: linux);

    testWidgets("when Keys' sheet opens, "
        "then it names Ctrl+', Ctrl+Shift+' and Ctrl+/.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: "Ctrl+'",
        newTerminal: "Ctrl+Shift+'",
        keys: 'Ctrl+/',
      ));
    }, variant: linux);
  });

  group('Given Retry fix open on Linux, typing on a German keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+^.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+^');
    }, variant: linux);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+^.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+^'),
        findsOneWidget,
      );
    }, variant: linux);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+^, Ctrl+Shift+^ and Ctrl+Shift+7.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+^',
        newTerminal: 'Ctrl+Shift+^',
        keys: 'Ctrl+Shift+7',
      ));
    }, variant: linux);
  });

  group('Given Retry fix open on Linux, typing on a French keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names Ctrl+².", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+²');
    }, variant: linux);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names Ctrl+Shift+².', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: 'Ctrl+Shift+²'),
        findsOneWidget,
      );
    }, variant: linux);

    testWidgets("when Keys' sheet opens, "
        'then it names Ctrl+², Ctrl+Shift+² and Ctrl+Shift+:.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchKeyboard));

      await pressShowKeys(tester);

      expect(onSheet(tester), (
        terminal: 'Ctrl+²',
        newTerminal: 'Ctrl+Shift+²',
        keys: 'Ctrl+Shift+:',
      ));
    }, variant: linux);
  });

  group('Given Retry fix open on a Mac, typing on a US keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names ⌃`.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), '⌃`');
    }, variant: mac);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names ⌃⇧`.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: '⌃⇧`'),
        findsOneWidget,
      );
    }, variant: mac);

    testWidgets("when Keys' sheet opens, "
        'then it names ⌃`, ⌃⇧` and ⌘/.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(usKeyboard));

      await pressShowKeys(tester, command: true);

      expect(onSheet(tester), (terminal: '⌃`', newTerminal: '⌃⇧`', keys: '⌘/'));
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac, typing on a Brazilian keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names ⌃'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianMac));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), "⌃'");
    }, variant: mac);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        "then its tip names ⌃⇧'.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianMac));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: "⌃⇧'"),
        findsOneWidget,
      );
    }, variant: mac);

    testWidgets("when Keys' sheet opens, "
        "then it names ⌃', ⌃⇧' and ⌘/.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(brazilianMac));

      await pressShowKeys(tester, command: true);

      expect(onSheet(tester), (terminal: "⌃'", newTerminal: "⌃⇧'", keys: '⌘/'));
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac, typing on a German keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names ⌃^.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanMac));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), '⌃^');
    }, variant: mac);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names ⌃⇧^.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanMac));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: '⌃⇧^'),
        findsOneWidget,
      );
    }, variant: mac);

    testWidgets("when Keys' sheet opens, "
        'then it names ⌃^, ⌃⇧^ and ⇧⌘7.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(germanMac));

      await pressShowKeys(tester, command: true);

      expect(onSheet(tester), (
        terminal: '⌃^',
        newTerminal: '⌃⇧^',
        keys: '⇧⌘7',
      ));
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac, typing on a French keyboard,', () {
    testWidgets('when its ⋯ opens, '
        "then Agent's terminal names ⌃`.", (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchMac));

      await openItsMenu(tester);

      expect(keyBeside(tester, "Agent's terminal"), '⌃`');
    }, variant: mac);

    testWidgets("when the pointer rests on New terminal in its ⋯, "
        'then its tip names ⌃⇧`.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchMac));
      await openItsMenu(tester);

      await restOn(tester, menuItem('New terminal'));

      expect(
        tipSays(menuItem('New terminal'), 'New terminal', keys: '⌃⇧`'),
        findsOneWidget,
      );
    }, variant: mac);

    testWidgets("when Keys' sheet opens, "
        'then it names ⌃`, ⌃⇧` and ⇧⌘:.', (tester) async {
      await openTypingOn(tester, retryFix(), TypedOn(frenchMac));

      await pressShowKeys(tester, command: true);

      expect(onSheet(tester), (
        terminal: '⌃`',
        newTerminal: '⌃⇧`',
        keys: '⇧⌘:',
      ));
    }, variant: mac);
  });

  group(
    "Given Retry fix open on Windows, typing on a keyboard whose layout can't be read,",
    () {
      testWidgets('when its ⋯ opens, '
          "then Agent's terminal names Ctrl+`.", (tester) async {
        await openTypingOn(tester, retryFix(), TypedOn(null));

        await openItsMenu(tester);

        expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+`');
      }, variant: windows);

      testWidgets("when the pointer rests on New terminal in its ⋯, "
          'then its tip names Ctrl+Shift+`.', (tester) async {
        await openTypingOn(tester, retryFix(), TypedOn(null));
        await openItsMenu(tester);

        await restOn(tester, menuItem('New terminal'));

        expect(
          tipSays(
            menuItem('New terminal'),
            'New terminal',
            keys: 'Ctrl+Shift+`',
          ),
          findsOneWidget,
        );
      }, variant: windows);

      testWidgets("when Keys' sheet opens, "
          'then it names Ctrl+`, Ctrl+Shift+` and Ctrl+/.', (tester) async {
        await openTypingOn(tester, retryFix(), TypedOn(null));

        await pressShowKeys(tester);

        expect(onSheet(tester), (
          terminal: 'Ctrl+`',
          newTerminal: 'Ctrl+Shift+`',
          keys: 'Ctrl+/',
        ));
      }, variant: windows);
    },
  );

  group('Given Retry fix open on Windows, typing on a German keyboard,', () {
    late TypedOn keyboard;

    setUp(() => keyboard = TypedOn(germanKeyboard));

    testWidgets(
      'when you turn to a French one with its ⋯ open and move the pointer, '
      "then Agent's terminal names Ctrl+².",
      (tester) async {
        await openTypingOn(tester, retryFix(), keyboard);
        await openItsMenu(tester);

        keyboard.layout = frenchKeyboard;
        await mouseIn(tester);
        await tester.pump();

        expect(keyBeside(tester, "Agent's terminal"), 'Ctrl+²');
      },
      variant: windows,
    );

    testWidgets(
      "when you turn to a French one with New terminal's tip up and press a key, "
      'then the tip names Ctrl+Shift+².',
      (tester) async {
        await openTypingOn(tester, retryFix(), keyboard);
        await openItsMenu(tester);
        await restOn(tester, menuItem('New terminal'));

        keyboard.layout = frenchKeyboard;
        await pressKey(tester, LogicalKeyboardKey.shiftLeft);
        await tester.pump();

        expect(
          tipSays(
            menuItem('New terminal'),
            'New terminal',
            keys: 'Ctrl+Shift+²',
          ),
          findsOneWidget,
        );
      },
      variant: windows,
    );

    testWidgets(
      "when you turn to a French one in another window, Keys' sheet open here, and come back, "
      'then the sheet names Ctrl+², Ctrl+Shift+² and Ctrl+Shift+:.',
      (tester) async {
        await openTypingOn(tester, retryFix(), keyboard);
        await pressShowKeys(tester);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );

        keyboard.layout = frenchKeyboard;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        expect(onSheet(tester), (
          terminal: 'Ctrl+²',
          newTerminal: 'Ctrl+Shift+²',
          keys: 'Ctrl+Shift+:',
        ));
      },
      variant: windows,
    );

    testWidgets('when Ctrl+Shift+7 is pressed, '
        "then Keys' sheet shows.", (tester) async {
      await openTypingOn(tester, retryFix(), keyboard);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.digit7,
        logical: 0x37,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+7 is pressed, '
        "then no Keys' sheet shows.", (tester) async {
      await openTypingOn(tester, retryFix(), keyboard);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.digit7,
        logical: 0x37,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsNothing);
    }, variant: windows);

    testWidgets("when its agent's terminal opens and you click in it, "
        'then its note says to press Ctrl+^ to give the input back.', (
      tester,
    ) async {
      await openTypingOn(tester, retryFix(), keyboard);

      await chooseInChatMenu(tester, "Agent's terminal");
      await letItOpen(tester);
      await tester.tap(screenView);
      await letItOpen(tester);

      expect(
        find.textContaining('Press Ctrl+^ to give the input back.'),
        findsOneWidget,
      );
    }, variant: windows);
  });

  testWidgets('Given Retry fix open on a Mac, typing on a French keyboard, '
      'when ⌃⇧`, whose key types £ with Shift, is pressed, '
      'then a terminal of yours starts.', (tester) async {
    final backend = retryFix();
    await openTypingOn(tester, backend, TypedOn(frenchMac));

    await pressTold(
      tester,
      at: PhysicalKeyboardKey.backslash,
      logical: 0xa3,
      types: '£',
      ctrl: true,
      shift: true,
    );
    await letItOpen(tester);

    expect(backend.chatTerminals, hasLength(1));
  }, variant: mac);
}
