import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/keys.dart';
import '../support/threads.dart' show restOn;

/// Finds [text] in the screen view.
Finder inScreenView(String text) =>
    find.descendant(of: find.byType(ScreenView), matching: find.text(text));

/// The agent's screen as the screen view shows it.
Finder get screenText => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        widget.text.toPlainText().startsWith('⏺ The retry fix'),
  ),
);

/// The field where you type to the agent.
Finder get typeField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Taps Open screen on Retry fix's card, and waits for its screen to show.
Future<void> openScreen(WidgetTester tester) async {
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks into the screen, so that keys go to the agent.
Future<void> clickIntoScreen(WidgetTester tester) async {
  await tester.tap(screenText);
  await tester.pump();
}

/// Presses Ctrl+C.
Future<void> pressCtrlC(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets('Given Retry fix\'s screen open, '
      'when it shows, '
      'then it holds the agent\'s screen as text.', (tester) async {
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

    expect(
      tester.widget<RichText>(screenText).text.toPlainText(),
      FailedState.screen,
    );
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when it shows, '
    'then its header names the chat, its project, the agent\'s word, and when its screen was read.',
    (tester) async {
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

      expect(
        inScreenView(
          'Retry fix · pebble_sync · blocked · screen text from 1 s ago',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when the agent\'s screen changes, '
      'then within a second it shows the new text.', (tester) async {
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

    backend.screens[ChatState.retryFix.id] = '⏺ The retry fix is pushed.';
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(ScreenView),
        matching: find.text('⏺ The retry fix is pushed.', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you go back to the chat, '
      'then its screen is read no more.', (tester) async {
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
    final reads = backend.screenReads;
    await tester.pump(const Duration(seconds: 3));

    expect(backend.screenReads, reads);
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

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into the screen and press Esc, '
      'then Esc goes to the agent.', (tester) async {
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

    await clickIntoScreen(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.pressed, [(ChatState.retryFix.id, 'esc')]);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into the screen and press the down arrow and 2, '
      'then each goes to the agent, in order.', (tester) async {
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

    await clickIntoScreen(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();

    expect(backend.pressed, [
      (ChatState.retryFix.id, 'down'),
      (ChatState.retryFix.id, '2'),
    ]);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Esc without clicking into the screen, '
      'then nothing goes to the agent.', (tester) async {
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

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you click into the screen and press Ctrl+C, '
      'then it asks first, and nothing goes yet.', (tester) async {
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

    await clickIntoScreen(tester);
    await pressCtrlC(tester);

    expect(inScreenView('Send Ctrl+C to the agent?'), findsOneWidget);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Ctrl+C in the screen and tap Send, '
      'then Ctrl+C goes to the agent.', (tester) async {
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
    await clickIntoScreen(tester);
    await pressCtrlC(tester);
    await tester.pump(motionLimit);

    await tester.tap(inScreenView('Send'));
    await tester.pump();

    expect(backend.pressed, [(ChatState.retryFix.id, 'ctrl+c')]);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you press Ctrl+C in the screen and then Esc, '
      'then nothing goes to the agent.', (tester) async {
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
    await clickIntoScreen(tester);
    await pressCtrlC(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given Retry fix\'s screen open, '
    'when you press Ctrl+C in the screen and tap Cancel, '
    'then within motion.md\'s limit the field is back, with what you had typed in it.',
    (tester) async {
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
      await tester.enterText(typeField, 'no');
      await clickIntoScreen(tester);
      await pressCtrlC(tester);
      await tester.pump(motionLimit);

      await tester.tap(inScreenView('Cancel'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(inScreenView('Send Ctrl+C to the agent?'), findsNothing);
      expect(tester.widget<EditableText>(typeField).controller.text, 'no');
    },
  );

  testWidgets('Given Retry fix\'s screen open, '
      'when you type yes and press Enter, '
      'then y, e, s and Enter go to the agent, in order.', (tester) async {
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

    await tester.enterText(typeField, 'yes');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(backend.pressed, [
      (ChatState.retryFix.id, 'y'),
      (ChatState.retryFix.id, 'e'),
      (ChatState.retryFix.id, 's'),
      (ChatState.retryFix.id, 'enter'),
    ]);
  });

  testWidgets('Given Retry fix\'s screen open, '
      'when you type a character the terminal can\'t press, '
      'then the field leaves it out.', (tester) async {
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

    await tester.enterText(typeField, 'yes!');
    await tester.pump();

    expect(tester.widget<EditableText>(typeField).controller.text, 'yes');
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
      'when you tap Open screen, '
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

    await tester.tap(find.text('Open screen'));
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
      'when you tap Open screen, '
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

    await tester.tap(find.text('Open screen'));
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
