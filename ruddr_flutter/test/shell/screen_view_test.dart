import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/keys.dart';
import '../support/terminal.dart';
import '../support/threads.dart' show restOn;
import 'staged_test.dart' show pressCtrlS;

/// Finds [text] in the screen view.
Finder inScreenView(String text) =>
    find.descendant(of: find.byType(ScreenView), matching: find.text(text));

/// A field of the screen's own, where you typed to the agent before its
/// box was the chat's.
Finder get typeField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

/// The chat's box docked at the screen's foot.
Finder get sliver => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(BoxSliver),
);

/// The chat's box slid up over the screen's terminal.
Finder get box => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(MessageBox),
);

/// Where you write in the box slid up.
Finder get boxField =>
    find.descendant(of: box, matching: find.byType(EditableText));

/// Send on the box slid up.
Finder get boxSend =>
    find.descendant(of: box, matching: find.byType(SendButton));

/// The stack on what's staged's tab, which shows while something is.
Finder get stagedStack => find.descendant(
  of: find.byType(ScreenView),
  matching: findGlyph(Glyphs.stack),
);

/// What's staged, waiting in its tab on the box's top edge.
Finder get stagedTab =>
    find.ancestor(of: stagedStack, matching: find.byType(CustomPaint)).first;

/// The note on the screen's terminal while it has your keys.
Finder get keysNote => inScreenView(
  'Your keys go to the terminal as you type.\n'
  'Press Ctrl+` to give the input back.',
);

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Taps Open its terminal on Retry fix's card, and waits for its screen to show.
Future<void> openScreen(WidgetTester tester) async {
  await tester.tap(find.text('Open its terminal'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Pumps the app on [backend], its clock at the failed state's drawing, in
/// [frame], the desktop app's window, when given, with [overrides], and
/// opens Retry fix's screen from its card.
Future<void> openRetryFixScreen(
  WidgetTester tester,
  FakeBackend backend, {
  FakeFrame? frame,
  List<Override> overrides = const [],
}) async {
  final start = clock.now();
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: Clock(() => FailedState.drawnAt.add(clock.now().difference(start))),
    overrides: overrides,
  );
  await showChat(tester, ChatState.retryFix.id);
  await openScreen(tester);
}

/// Clicks into the screen's terminal, which takes the keys.
Future<void> clickIntoScreen(WidgetTester tester) =>
    clickIntoTerminal(tester, find.byType(ScreenView));

/// Clicks the box's sliver and waits for the box to slide up.
Future<void> clickSliver(WidgetTester tester) async {
  await tester.tap(sliver);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Presses Ctrl+C.
Future<void> pressCtrlC(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Presses Ctrl+`.
Future<void> pressCtrlBackquote(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Presses AltGr with [key], as Windows reports it, Ctrl and Alt held,
/// [character] what the layout types with it.
Future<void> pressAltGr(
  WidgetTester tester,
  LogicalKeyboardKey key,
  String character,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altRight);
  await tester.sendKeyDownEvent(key, character: character);
  await tester.sendKeyUpEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altRight);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  readsSemantics();

  testWidgets('Given Retry fix\'s screen open, '
      'when it shows, '
      'then its live terminal holds the agent\'s screen.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);

    await openScreen(tester);

    expect(terminalText(tester, find.byType(ScreenView)), FailedState.screen);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when it shows, '
      'then its header names the chat, its project and the agent\'s word.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);

    await openScreen(tester);

    expect(inScreenView('Retry fix · pebble_sync · blocked'), findsOneWidget);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you go back to the chat, '
      'then its terminal is watched no more.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);

    await tester.tap(inScreenView('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(backend.watchingTerminal[ChatState.retryFix.id], 0);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you go back to the chat, '
      'then the chat shows again.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);

    await tester.tap(inScreenView('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(ScreenView), findsNothing);
    expect(find.byType(ThreadView), findsOneWidget);
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when it shows, '
    'then its box waits docked as a sliver, with no field of the screen\'s own.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;

      await openRetryFixScreen(tester, backend);

      expect(sliver, findsOneWidget);
      expect(typeField, findsNothing);
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when it shows, '
      'then its terminal ends above the sliver, which covers none of it.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;

    await openRetryFixScreen(tester, backend);

    expect(
      terminalShows(tester, find.byType(ScreenView)).bottom,
      lessThan(tester.getRect(sliver).top),
    );
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press Esc, '
      'then Esc goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press the down arrow and 2, '
      'then each goes to the agent, in order.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), '${keyBytes.down}2');
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press on its terminal, hold past a tap, drag across it and press the down arrow, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    final drag = await tester.startGesture(
      terminalShows(tester, find.byType(ScreenView)).center,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(kPressTimeout * 2);
    await drag.moveBy(const Offset(120, 0));
    await drag.up();
    await tester.pump(kDoubleTapTimeout);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press on its terminal, drag across it and back to where you pressed, let go and press the down arrow, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    final drag = await tester.startGesture(
      terminalShows(tester, find.byType(ScreenView)).center,
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(120, 0));
    await tester.pump();
    await drag.moveBy(const Offset(-120, 0));
    await drag.up();
    await tester.pump(kDoubleTapTimeout);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Esc before clicking into its terminal, '
      'then the chat shows again.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(ScreenView), findsNothing);
    expect(find.byType(ThreadView), findsOneWidget);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Esc before clicking into its terminal, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when it shows, '
      'then no keys note stands on its terminal.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;

    await openRetryFixScreen(tester, backend);

    expect(keysNote, findsNothing);
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when you click into its terminal, '
    'then the keys note says how to give them back, at the terminal\'s top right.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);

      await clickIntoScreen(tester);
      await settle(tester);

      final note = tester.getRect(keysNote);
      final terminal = terminalShows(tester, find.byType(ScreenView));
      expect(drawnOpacityOf(tester, keysNote), 1);
      expect(terminal.contains(note.topLeft), isTrue);
      expect(terminal.contains(note.bottomRight), isTrue);
      expect(terminal.right - note.right, lessThan(note.left - terminal.left));
      expect(note.bottom, lessThan(terminal.center.dy));
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal, press Ctrl+` and the down arrow, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await pressCtrlBackquote(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press Ctrl+`, '
      'then within motion.md\'s limit the keys note is gone.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);
    await settle(tester);

    await pressCtrlBackquote(tester);
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(keysNote, findsNothing);
  });

  testWidgets("Given Retry fix's screen open, its terminal holding your keys, "
      'when you press Ctrl+`, '
      'then its terminal stays in place of its thread (L366).', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);

    await pressCtrlBackquote(tester);
    await settle(tester);

    expect(find.byType(ScreenView), findsOneWidget);
    expect(find.byType(ThreadView), findsNothing);
  });

  testWidgets(
    "Given Retry fix's screen open, its terminal having given your keys back on Ctrl+`, "
    'when you press Ctrl+` again, '
    'then its thread shows in place of its terminal (L366).',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      await clickIntoScreen(tester);
      await pressCtrlBackquote(tester);
      await settle(tester);

      await pressCtrlBackquote(tester);
      await settle(tester);

      expect(find.byType(ThreadView), findsOneWidget);
      expect(find.byType(ScreenView), findsNothing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its box slid up with the cursor in it, "
    'when you press Ctrl+`, '
    'then its thread shows in place of its terminal (L366).',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      await clickSliver(tester);
      await tester.tap(boxField);
      await tester.pump();

      await pressCtrlBackquote(tester);
      await settle(tester);

      expect(find.byType(ThreadView), findsOneWidget);
      expect(find.byType(ScreenView), findsNothing);
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal, click its sliver and press the down arrow, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await clickSliver(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal, click above it and press the down arrow, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await tester.tapAt(
      terminalShows(tester, find.byType(ScreenView)).topCenter -
          const Offset(0, 8),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press AltGr+Q, which Windows reports as Ctrl+Alt+Q typing /, '
      'then / goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await pressAltGr(tester, LogicalKeyboardKey.keyQ, '/');

    expect(backend.typedIn(ChatState.retryFix.id), '/');
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press AltGr+W, which Windows reports as Ctrl+Alt+W typing ?, '
      'then ? goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await pressAltGr(tester, LogicalKeyboardKey.keyW, '?');

    expect(backend.typedIn(ChatState.retryFix.id), '?');
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press Ctrl+C, '
      'then it asks first in the box\'s place, and nothing goes yet.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await clickIntoScreen(tester);
    await pressCtrlC(tester);
    await settle(tester);

    expect(
      find.descendant(
        of: find.byType(AskCtrlCBox),
        matching: find.text('Send Ctrl+C to the agent?'),
      ),
      findsOneWidget,
    );
    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into its terminal and press Ctrl+C, '
      'then its question starts rising from the sliver.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);

    await pressCtrlC(tester);
    await tester.pump(midMotion);

    expect(
      drawnShareOf(tester, find.byType(AskCtrlCBox)),
      inExclusiveRange(0, 1),
    );
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Ctrl+C in its terminal and tap Send, '
      'then Ctrl+C goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);
    await pressCtrlC(tester);
    await tester.pump(motionLimit);

    await tester.tap(inScreenView('Send'));
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), keyBytes.ctrlC);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Ctrl+C in its terminal and then Enter, '
      'then Ctrl+C goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);
    await pressCtrlC(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), keyBytes.ctrlC);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Ctrl+C in its terminal and then Esc, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);
    await clickIntoScreen(tester);
    await pressCtrlC(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when you press Ctrl+C in its terminal and tap Cancel, '
    'then within motion.md\'s limit the question is gone, the sliver back in its place.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      await clickIntoScreen(tester);
      await pressCtrlC(tester);
      await tester.pump(motionLimit);

      await tester.tap(inScreenView('Cancel'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(find.byType(AskCtrlCBox), findsNothing);
      expect(drawnOpacityOf(tester, sliver), 1);
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when you click its sliver, '
      'then the box starts sliding up from it.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await tester.tap(sliver);
    await tester.pump();
    await tester.pump(midMotion);

    expect(drawnShareOf(tester, box), inExclusiveRange(0, 1));
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when you click its sliver, '
    'then within motion.md\'s limit the box stands whole over the terminal\'s foot, its field taking your keys.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);

      await tester.tap(sliver);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(drawnShareOf(tester, box), 1);
      expect(
        tester.getRect(box).top,
        lessThan(terminalShows(tester, find.byType(ScreenView)).bottom),
      );
      expect(tester.widget<EditableText>(boxField).focusNode.hasFocus, isTrue);
    },
  );

  testWidgets('Given reduced motion and Retry fix\'s screen open, '
      'when you click its sliver, '
      'then one frame puts the box up, and nothing moves.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    await tester.tap(sliver);
    await tester.pump();
    await tester.pump();

    expect(drawnShareOf(tester, box), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given Run the tests. in Retry fix\'s draft, and its screen open in the desktop app\'s window, '
    'when you click its sliver and press Enter in the frame the box starts rising, '
    'then Run the tests. goes to the chat.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
        drafts: {
          ChatState.retryFix.id: const ChatDraft(
            text: 'Run the tests.',
            version: 1,
          ),
        },
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend, frame: FakeFrame());

      await tester.tap(sliver);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [(ChatState.retryFix.id, 'Run the tests.')]);
    },
  );

  testWidgets('Given Run the tests. written in Retry fix\'s composer, '
      'when you open its screen and click its sliver, '
      'then the box holds Run the tests., the chat\'s one composer.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await tester.enterText(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
      'Run the tests.',
    );
    await tester.pump();

    await openScreen(tester);
    await clickSliver(tester);

    expect(
      tester.widget<EditableText>(boxField).controller.text,
      'Run the tests.',
    );
  });

  group(
    'Given Retry fix\'s screen open, its box slid up with Run the tests. written in it,',
    () {
      testWidgets('when you tap Send, '
          'then the message goes to the chat.', (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await openRetryFixScreen(tester, backend);
        await clickSliver(tester);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await tester.tap(boxSend);
        await tester.pump();

        expect(backend.sent, [(ChatState.retryFix.id, 'Run the tests.')]);
        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      });

      testWidgets('when you tap Send, '
          'then the box starts sliding back down.', (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await openRetryFixScreen(tester, backend);
        await clickSliver(tester);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await tester.tap(boxSend);
        await tester.pump();
        await tester.pump(midMotion);

        expect(drawnShareOf(tester, box), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when you tap Send, '
        'then within motion.md\'s limit the box is docked again, its sliver back.',
        (tester) async {
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          await openRetryFixScreen(tester, backend);
          await clickSliver(tester);
          await tester.enterText(boxField, 'Run the tests.');
          await tester.pump();

          await tester.tap(boxSend);
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(box, findsNothing);
          expect(drawnOpacityOf(tester, sliver), 1);
        },
      );

      testWidgets(
        'when you press Esc, '
        'then within motion.md\'s limit the box is docked again, the screen still open.',
        (tester) async {
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          await openRetryFixScreen(tester, backend);
          await clickSliver(tester);
          await tester.enterText(boxField, 'Run the tests.');
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(box, findsNothing);
          expect(find.byType(ScreenView), findsOneWidget);
        },
      );

      testWidgets('when you press Ctrl+S, '
          'then the box empties, and its words wait in the staged tab.', (
        tester,
      ) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await openRetryFixScreen(tester, backend);
        await clickSliver(tester);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await pressCtrlS(tester);
        await settle(tester);

        expect(tester.widget<EditableText>(boxField).controller.text, '');
        expect(stagedStack, findsOneWidget);
      });

      testWidgets('when you press Ctrl+S, '
          'then the staged tab stands on the box\'s top edge, at its right.', (
        tester,
      ) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await openRetryFixScreen(tester, backend);
        await clickSliver(tester);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await pressCtrlS(tester);
        await settle(tester);

        final edge = tester.getRect(box);
        final tab = tester.getRect(stagedTab);
        expect(edge.top, inExclusiveRange(tab.top, tab.bottom));
        expect(tab.right, inExclusiveRange(edge.center.dx, edge.right));
      });

      testWidgets('when you press Ctrl+S and click the staged tab, '
          'then the box holds Run the tests. again.', (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await openRetryFixScreen(tester, backend);
        await clickSliver(tester);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await pressCtrlS(tester);
        await settle(tester);
        await tester.tap(stagedTab);
        await settle(tester);

        expect(
          tester.widget<EditableText>(boxField).controller.text,
          'Run the tests.',
        );
      });

      testWidgets(
        'when you click into the terminal and press the down arrow, '
        'then the box is docked again and the down arrow goes to the agent.',
        (tester) async {
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          await openRetryFixScreen(tester, backend);
          await clickSliver(tester);
          await tester.enterText(boxField, 'Run the tests.');
          await tester.pump();

          await tester.tapAt(
            terminalShows(tester, find.byType(ScreenView)).topLeft +
                const Offset(40, 40),
          );
          await tester.pump(kDoubleTapTimeout);
          await settle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();

          expect(box, findsNothing);
          expect(backend.typedIn(ChatState.retryFix.id), keyBytes.down);
        },
      );
    },
  );

  group('Given Check the logs. staged in Retry fix from another device,', () {
    testWidgets('when its screen opens, '
        'then its box waits docked as the sliver alone, no staged tab on it.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      backend.stageElsewhere(ChatState.retryFix.id, 'Check the logs.');

      await openRetryFixScreen(tester, backend);

      expect(sliver, findsOneWidget);
      expect(stagedStack, findsNothing);
    });

    testWidgets('when its screen opens and you click its sliver, '
        'then the staged tab stands on the box\'s top edge.', (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      backend.stageElsewhere(ChatState.retryFix.id, 'Check the logs.');

      await openRetryFixScreen(tester, backend);
      await clickSliver(tester);

      final tab = tester.getRect(stagedTab);
      expect(tester.getRect(box).top, inExclusiveRange(tab.top, tab.bottom));
    });
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you tap its copy icon, '
      'then the command to attach to its agent is copied.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(ScreenView),
        matching: find.bySemanticsLabel('Copy hc attach'),
      ),
    );
    await tester.pump();

    expect(copied, 'hc attach t7');
  });

  testWidgets('Given Retry fix\'s screen open on the desktop, '
      'when the pointer rests on its copy icon, '
      'then its tip says Copy hc attach.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);
    final copy = find.descendant(
      of: find.byType(ScreenView),
      matching: find.bySemanticsLabel('Copy hc attach'),
    );

    await restOn(tester, copy);

    expect(tipSays(copy, 'Copy hc attach'), findsOneWidget);
  });

  testWidgets('Given Retry fix open at its card, '
      'when you tap Open its terminal, '
      'then the screen starts fading in from below.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await tester.pump();

    await tester.tap(find.text('Open its terminal'));
    await tester.pump();
    await tester.pump(midMotion);
    final view = tester.widget<SlideTransition>(
      find
          .ancestor(
            of: find.byType(ScreenView),
            matching: find.byType(SlideTransition),
          )
          .first,
    );
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byType(ScreenView),
            matching: find.byType(FadeTransition),
          )
          .first,
    );

    expect(view.position.value.dy, greaterThan(0));
    expect(fade.opacity.value, inExclusiveRange(0, 1));
  });

  testWidgets('Given Retry fix open at its card, '
      'when you tap Open its terminal, '
      'then within motion.md\'s limit the screen is in place.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(find.text('Open its terminal'));
    await tester.pump();
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(find.byType(ThreadView), findsNothing);
    expect(
      tester.getRect(find.byType(ScreenView)),
      tester.getRect(find.byType(ChatArea)),
    );
    expect(opacityOf(tester, find.byType(ScreenView)), 1);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you go back to the chat, '
      'then the chat starts fading in from above.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);

    await tester.tap(inScreenView('Chat'));
    await tester.pump();
    await tester.pump(midMotion);
    final view = tester.widget<SlideTransition>(
      find
          .ancestor(
            of: find.byType(ThreadView),
            matching: find.byType(SlideTransition),
          )
          .first,
    );

    expect(view.position.value.dy, lessThan(0));
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you open Search, '
      'then Search\'s chat shows.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(ScreenView), findsNothing);
    expect(find.text('Message Search…'), findsOneWidget);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you open Search and then Retry fix again, '
      'then Retry fix\'s chat shows, not its screen.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    final start = clock.now();
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await openScreen(tester);
    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(motionLimit);

    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(ScreenView), findsNothing);
    expect(find.text('Message Retry fix…'), findsOneWidget);
  });
}
