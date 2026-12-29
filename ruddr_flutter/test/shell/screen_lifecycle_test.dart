import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/terminal.dart';

Finder screenWords(String text) => find.descendant(
  of: find.byType(ScreenView),
  matching: find.text(text, findRichText: true),
);

/// Where you write in the screen's box, once it slid up.
Finder get boxField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

Future<void> showScreen(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open its terminal'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks the screen's sliver, and waits for its box to slide up.
Future<void> raiseBox(WidgetTester tester) async {
  await tester.tap(find.byType(BoxSliver));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens [chat]'s screen, as [showScreen] does, and clicks into its
/// terminal, which takes the keys.
Future<void> showScreenWithKeys(WidgetTester tester, ChatId chat) async {
  await showScreen(tester, chat);
  await clickIntoTerminal(tester, find.byType(ScreenView));
}

void main() {
  testWidgets("Given Retry fix's agent's screen open, "
      'when the server tells it that a second agent was stopped and you return to the chat, '
      'then the thread shows that line, which no page holds.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);

    backend.write(ChatState.retryFix.id, [
      Notice(
        id: 'live:second:1',
        at: FailedState.drawnAt,
        text: LiveLines.secondStopped,
        live: true,
      ),
    ]);
    await deliver(tester);
    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text(LiveLines.secondStopped),
      ),
      findsOneWidget,
    );
  });

  testWidgets("Given Retry fix's screen open, its terminal holding your keys, "
      'when you press a, b and Enter, '
      'then each reaches the terminal in order, as its bytes.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), 'ab${keyBytes.enter}');
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Alt and Down together, '
      'then the agent gets CSI 1;3B, as a terminal sends it (A356).', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), '\x1b[1;3B');
  });

  testWidgets("Given Retry fix's agent's screen open, "
      'when you close the view and its agent prints on its terminal after, '
      'then nothing breaks, and its terminal is watched no more.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    backend.printOnTerminal(ChatState.retryFix.id, '\r\nThe tests pass.');
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(ScreenView), findsNothing);
    expect(backend.watchingTerminal[ChatState.retryFix.id], 0);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you go back to Chat and press Enter while the screen fades out, '
      'then no key goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you open another chat and press Enter while the screen fades out, '
      'then no key goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked, ChatState.search])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given you wrote in the screen\'s box, slid up, '
      'when you go back to Chat, '
      'then the box has no keyboard while the screen fades out.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await raiseBox(tester);
    await tester.enterText(boxField, 'yes');
    await tester.pump();

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(find.byType(ScreenView), findsOneWidget);
    expect(tester.widget<EditableText>(boxField).focusNode.hasFocus, isFalse);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when its chat disappears from the list and Enter is pressed during its fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    backend.chats = [];
    await deliver(tester);
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final typed = backend.typedIn(ChatState.retryFix.id);
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(typed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when a new chat opens and Enter is pressed during the screen fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tapPlus(tester);
    await tester.pump(midMotion);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final typed = backend.typedIn(ChatState.retryFix.id);
    await tester.pump(motionLimit);

    expect(typed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when Enter follows the Chat tap before the next frame, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    await tester.tap(screenWords('Chat'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when its chat\'s row changes in the list, '
      'then the key you press next goes to its agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);

    backend.chats = [
      FailedState.blocked.copyWith(
        latestAt: FailedState.drawnAt.add(const Duration(minutes: 1)),
      ),
    ];
    await deliver(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.typedIn(ChatState.retryFix.id), keyBytes.enter);
  });

  testWidgets(
    'Given the screen, its keys taken, fades out as its chat left the list, '
    'when its agent prints and you click its terminal and press Enter, '
    'then no key goes to its agent.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await showScreenWithKeys(tester, ChatState.retryFix.id);
      backend.chats = [];
      await deliver(tester);

      backend.printOnTerminal(ChatState.retryFix.id, '\r\nThe tests pass.');
      await tester.pump();
      final fading = find.byType(ScreenView).evaluate().length;
      await tester.tapAt(terminalShows(tester, find.byType(ScreenView)).center);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final typed = backend.typedIn(ChatState.retryFix.id);
      await tester.pump(motionLimit);

      expect(fading, 1);
      expect(typed, isEmpty);
    },
  );
}
