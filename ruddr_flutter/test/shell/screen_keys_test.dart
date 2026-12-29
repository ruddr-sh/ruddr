import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show setClipboardText, setSlowClipboardText;
import '../support/motion.dart';
import '../support/terminal.dart';
import 'chat_keyboard_races_test.dart' as races;
import 'leaving_chat_test.dart' as leaving;
import 'live_terminal_test.dart' show letItDraw;
import 'screen_view_test.dart' show openRetryFixScreen, pressAltGr, pressCtrlC;

/// Opens [chat], then its screen from its card, and clicks into its
/// terminal, which takes the keys.
Future<void> showScreenWithKeys(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open its terminal'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await clickIntoScreen(tester);
}

/// Clicks into the agent's screen, which takes the keys.
Future<void> clickIntoScreen(WidgetTester tester) =>
    clickIntoTerminal(tester, find.byType(ScreenView));

/// Retry fix's agent, its screen showing the failed state's.
FakeBackend retryFix() => FakeBackend(
  chats: FailedState.atRest(FailedState.blocked),
  threads: {ChatState.retryFix.id: FailedState.thread},
)..screens[ChatState.retryFix.id] = FailedState.screen;

/// Opens Retry fix's screen on [backend], its program printing [output]
/// once it shows, and clicks into its terminal, which takes the keys.
Future<void> openWithKeysAfter(
  WidgetTester tester,
  FakeBackend backend,
  List<String> output,
) async {
  await openRetryFixScreen(tester, backend);
  for (final printed in output) {
    backend.printOnTerminal(ChatState.retryFix.id, printed);
    await tester.pump();
  }
  await clickIntoScreen(tester);
}

/// Presses Ctrl+V.
Future<void> pressCtrlV(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets("Given Retry fix's screen open, its terminal holding your keys, "
      'when you type a, AltGr+W, b, AltGr+Q and c, '
      'then the agent gets a?b/c, in the order typed.', (tester) async {
    final backend = retryFix();
    await openWithKeysAfter(tester, backend, []);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await pressAltGr(tester, LogicalKeyboardKey.keyW, '?');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await pressAltGr(tester, LogicalKeyboardKey.keyQ, '/');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), 'a?b/c');
  });

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having turned on the cursor keys' application mode, "
    'when you press the up arrow, '
    'then the agent gets the up arrow as that mode sends it.',
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[?1h']);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1bOA');
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having turned the cursor keys' application mode on and off again, "
    'when you press the up arrow, '
    'then the agent gets the up arrow as the normal mode sends it.',
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[?1h', '\x1b[?1l']);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.up);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program asking for bracketed paste, git push on the clipboard, "
    'when you press Ctrl+V, '
    "then the agent gets git push between the paste's brackets.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[?2004h']);
      setClipboardText(tester, 'git push');

      await pressCtrlV(tester);

      expect(
        backend.typedIn(ChatState.retryFix.id),
        '\x1b[200~git push\x1b[201~',
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program not asking for bracketed paste, git push on the clipboard, "
    'when you press Ctrl+V, '
    'then the agent gets git push as typed.',
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, []);
      setClipboardText(tester, 'git push');

      await pressCtrlV(tester);

      expect(backend.typedIn(ChatState.retryFix.id), 'git push');
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program asking for bracketed paste, git push on a clipboard slow to answer, "
    'when you press Ctrl+V and then Enter, the clipboard answering after both, '
    "then the agent gets git push between the paste's brackets, and Enter after it.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[?2004h']);
      final clipboard = setSlowClipboardText(tester, 'git push');

      await pressCtrlV(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      clipboard.complete();
      await tester.pump();

      expect(
        backend.typedIn(ChatState.retryFix.id),
        '\x1b[200~git push\x1b[201~${keyBytes.enter}',
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, git push on a clipboard slow to answer, "
    'when you press Ctrl+V and go back to the chat, the clipboard answering once the screen closed, '
    'then nothing goes to the agent.',
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, []);
      final clipboard = setSlowClipboardText(tester, 'git push');

      await pressCtrlV(tester);
      await tester.tap(find.text('Chat'));
      await settle(tester);
      clipboard.complete();
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's screen opening on a program that pushed kitty's keyboard flags before it, as hc paints it, its terminal holding your keys, "
    'when you press Esc, '
    "then the agent gets Esc as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix()
        ..screens[ChatState.retryFix.id] = hcPaintKittyPushed;
      await openWithKeysAfter(tester, backend, []);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[27u');
    },
  );

  testWidgets(
    "Given Retry fix's screen opening on a program that pushed kitty's keyboard flags before it, as hc paints it, its terminal holding your keys, the program popping them once it opened, "
    'when you press Esc, '
    "then the agent gets Esc's own byte.",
    (tester) async {
      final backend = retryFix()
        ..screens[ChatState.retryFix.id] = hcPaintKittyPushed;
      await openWithKeysAfter(tester, backend, ['\x1b[<u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen opening on a program on the alternate screen that pushed kitty's keyboard flags there, as hc paints it, its terminal holding your keys, "
    'when you press Esc, '
    "then the agent gets Esc as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix()
        ..screens[ChatState.retryFix.id] = hcPaintKittyPushedOnAlternate;
      await openWithKeysAfter(tester, backend, []);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[27u');
    },
  );

  testWidgets(
    "Given Retry fix's screen open on a program that pushed kitty's keyboard flags, as hc painted it, and pushed them again once it opened, its terminal holding your keys, "
    'when its watch drops while the program pops its second push, hc paints it again, and the program pops its first push before you press Esc, '
    "then the agent gets Esc's own byte, the new paint's flags all popped.",
    (tester) async {
      final backend = retryFix()
        ..screens[ChatState.retryFix.id] = hcPaintKittyPushed;
      await openWithKeysAfter(tester, backend, ['\x1b[>1u']);

      backend.dropTerminal(ChatState.retryFix.id);
      await letItDraw(tester);
      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[<u');
      await letItDraw(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags on its main screen, "
    'when the program goes to the alternate screen and you press Esc, '
    "then the agent gets Esc's own byte, the alternate screen's flags being its own.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>1u']);

      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[?1049h');
      await letItDraw(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program on the alternate screen having pushed kitty's keyboard flags there, "
    'when the program goes back to the main screen and you press Esc, '
    "then the agent gets Esc's own byte, the main screen's flags being its own.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[?1049h\x1b[>1u']);

      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[?1049l');
      await letItDraw(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags and then turned their first off, CSI = 1 ; 3 u, "
    'when you press Esc, '
    "then the agent gets Esc's own byte.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>1u', '\x1b[=1;3u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags with none on, CSI > 0 u, and then turned their first on, CSI = 1 ; 2 u, "
    'when you press Esc, '
    "then the agent gets Esc as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>0u', '\x1b[=1;2u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[27u');
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags, "
    'when you press Esc, '
    "then the agent gets Esc as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>1u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[27u');
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags in two outputs, split inside the push, "
    'when you press Esc, '
    "then the agent gets Esc as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>', '1u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[27u');
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags and popped them, "
    'when you press Esc, '
    "then the agent gets Esc's own byte.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>1u', '\x1b[<u']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, its program having pushed kitty's keyboard flags, "
    'when you press Ctrl+C and then Enter, '
    "then the agent gets Ctrl+C as kitty's protocol encodes it.",
    (tester) async {
      final backend = retryFix();
      await openWithKeysAfter(tester, backend, ['\x1b[>1u']);

      await pressCtrlC(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), '\x1b[99;5u');
    },
  );

  testWidgets('Given the screen has keyboard focus, '
      'when you press Meta and Down together, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Ctrl, Alt and C together, which type no character on its layout, '
      'then Ctrl+C is neither asked about nor sent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC, character: '');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.text('Send Ctrl+C to the agent?'), findsNothing);
    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets(
    'Given the screen of a chat you started with +, its agent stopped on an error at its terminal, its keys taken by a click, '
    'when you press Enter, '
    'then its agent gets Enter.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      await tester.enterText(
        leaving.composerOf('What should this chat work on?'),
        'Draw the Projects view.',
      );
      await ctrlEnter(tester);
      await deliver(tester);
      final started = races
          .containerOf(tester)
          .read(chatsProvider)
          .requireValue
          .last
          .id;
      // Its terminal joins its row at hc's first report, then it stops.
      backend.ready(started);
      backend
        ..chats = [
          for (final chat in backend.chats)
            chat.id == started
                ? chat.copyWith(
                    state: AgentState.stopped,
                    stop: AgentStop.error,
                  )
                : chat,
        ]
        ..screens[started] = 'The agent stopped.';
      await deliver(tester);
      await showScreenWithKeys(tester, started);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.typedIn(started), keyBytes.enter);
    },
  );
}
