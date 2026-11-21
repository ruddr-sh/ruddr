import 'dart:async';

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

class PendingKey extends FakeBackend {
  PendingKey({super.chats});

  final first = Completer<void>();

  @override
  Future<void> keys(ChatId chat, String key) async {
    pressed.add((chat, key));
    if (pressed.length == 1) await first.future;
  }
}

Finder screenWords(String text) => find.descendant(
  of: find.byType(ScreenView),
  matching: find.text(text, findRichText: true),
);

Finder get typingField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

Future<void> showScreen(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens [chat]'s screen, as [showScreen] does, and takes its keys.
Future<void> showScreenWithKeys(WidgetTester tester, ChatId chat) async {
  await showScreen(tester, chat);
  await takeTheKeys(tester);
}

/// Clicks into the screen's live terminal.
Future<void> clickIntoScreen(WidgetTester tester) =>
    clickIntoTerminal(tester, find.byType(ScreenView));

Future<void> typeLine(WidgetTester tester, String text) async {
  await tester.enterText(typingField, text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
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

  testWidgets('Given the first key of ab is still being sent, '
      'when you submit cd before that key returns, '
      'then each line reaches the terminal intact and in order.', (
    tester,
  ) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'ab');

    await typeLine(tester, 'cd');
    backend.first.complete();
    await tester.pump();

    expect(backend.pressed.map((press) => press.$2), [
      'a',
      'b',
      'enter',
      'c',
      'd',
      'enter',
    ]);
  });

  testWidgets('Given the first key of no is still being sent, '
      'when that key fails, '
      'then the remainder and Enter are not sent as a different command.', (
    tester,
  ) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');

    backend.first.completeError(StateError('terminal disconnected'));
    await tester.pump();
    final error = tester.takeException();

    expect(error, isA<StateError>());
    expect(backend.pressed.map((press) => press.$2), ['n']);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Alt and Down together, '
      'then that unsupported combination sends nothing.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();

    expect(backend.pressed, isEmpty);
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
    await clickIntoScreen(tester);

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you open another chat and press Enter while the screen fades out, '
      'then no key goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked, ChatState.search])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given you typed in the screen\'s field, '
      'when you go back to Chat, '
      'then the field has no keyboard while the screen fades out.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.enterText(typingField, 'yes');
    await tester.pump();

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(find.byType(ScreenView), findsOneWidget);
    expect(
      tester.widget<EditableText>(typingField).focusNode.hasFocus,
      isFalse,
    );
  });

  testWidgets('Given the screen has keyboard focus, '
      'when its chat disappears from the list and Enter is pressed during its fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    backend.chats = [];
    await deliver(tester);
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final pressed = [...backend.pressed];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when a new chat opens and Enter is pressed during the screen fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    await tapPlus(tester);
    await tester.pump(midMotion);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final pressed = [...backend.pressed];
    await tester.pump(motionLimit);

    expect(pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when Enter follows the Chat tap before the next frame, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    await tester.tap(screenWords('Chat'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given the screen accepts only characters hc can press, '
    'when mixed supported characters, Unicode and unsupported punctuation are pasted and sent, '
    'then only supported characters go to the agent in their order followed by Enter.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await showScreenWithKeys(tester, ChatState.retryFix.id);
      const supported = "aZ09 -.,/';=[]`\\";

      await tester.enterText(typingField, '$supportedé🙂!_\n\t');
      final filtered = tester.widget<EditableText>(typingField).controller.text;
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(filtered, supported);
      expect(backend.pressed, [
        for (final character in supported.split(''))
          (ChatState.retryFix.id, character),
        (ChatState.retryFix.id, 'enter'),
      ]);
    },
  );

  testWidgets('Given the screen has keyboard focus, '
      'when its chat\'s row changes in the list, '
      'then the key you press next goes to its agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    backend.chats = [
      FailedState.blocked.copyWith(
        latestAt: FailedState.drawnAt.add(const Duration(minutes: 1)),
      ),
    ];
    await deliver(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.pressed, [(ChatState.retryFix.id, 'enter')]);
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
      await tester.tap(terminalIn(find.byType(ScreenView)));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final pressed = [...backend.pressed];
      await tester.pump(motionLimit);

      expect(fading, 1);
      expect(pressed, isEmpty);
    },
  );
}
