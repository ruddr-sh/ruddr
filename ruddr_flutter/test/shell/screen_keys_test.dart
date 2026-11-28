import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/terminal.dart';
import 'chat_keyboard_races_test.dart' as races;
import 'leaving_chat_test.dart' as leaving;

/// A backend whose first key waits on [first], as a terminal slow to take
/// it, while the agent's screen shows the failed state's text.
class PendingKey extends FakeBackend {
  PendingKey({super.chats}) {
    screens[ChatState.retryFix.id] = FailedState.screen;
  }

  final first = Completer<void>();

  @override
  Future<void> keys(ChatId chat, String key) async {
    pressed.add((chat, key));
    if (pressed.length == 1) await first.future;
  }
}

/// Opens [chat], then its screen from its card, and clicks into its
/// terminal, which takes the keys.
Future<void> showScreenWithKeys(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await clickIntoScreen(tester);
}

/// Goes back from the screen to its chat.
Future<void> backToChat(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(ScreenView), matching: find.text('Chat')),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens the screen again from the chat's card, and clicks into its
/// terminal again.
Future<void> openScreenAgainWithKeys(WidgetTester tester) async {
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await clickIntoScreen(tester);
}

/// Clicks into the agent's screen, which takes the keys.
Future<void> clickIntoScreen(WidgetTester tester) =>
    clickIntoTerminal(tester, find.byType(ScreenView));

/// Fails the first key, and takes the failure it reports.
Future<Object?> failFirstKey(WidgetTester tester, PendingKey backend) async {
  backend.first.completeError(StateError('terminal disconnected'));
  await tester.pump();
  return tester.takeException();
}

void main() {
  testWidgets('Given a pressed in the screen and still being sent, '
      'and b pressed after it, '
      'when the key a fails, '
      'then nothing more goes to the agent.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();

    await failFirstKey(tester, backend);

    expect(backend.pressed.map((press) => press.$2), ['a']);
  });

  testWidgets('Given the key a pressed in the screen failed, '
      'when you press b after it, '
      'then b goes to the agent.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    await failFirstKey(tester, backend);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();

    expect(backend.pressed.map((press) => press.$2), ['a', 'b']);
  });

  testWidgets('Given a pressed in the screen and still being sent, '
      'when you go back to the chat, open the screen again, click into it and press b, '
      'then b goes to the agent only once a has gone.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();

    await backToChat(tester);
    await openScreenAgainWithKeys(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    final whileAWaits = [for (final (_, key) in backend.pressed) key];
    backend.first.complete();
    await tester.pump();
    final once = [for (final (_, key) in backend.pressed) key];

    expect(
      [whileAWaits, once],
      [
        ['a'],
        ['a', 'b'],
      ],
    );
  });

  testWidgets('Given a pressed in the screen and still being sent, '
      'when you press Esc on the screen, '
      'then Esc goes to the agent only once a has gone.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    final whileAWaits = [for (final (_, key) in backend.pressed) key];
    backend.first.complete();
    await tester.pump();
    final once = [for (final (_, key) in backend.pressed) key];

    expect(
      [whileAWaits, once],
      [
        ['a'],
        ['a', 'esc'],
      ],
    );
  });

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

    expect(backend.pressed, isEmpty);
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
    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given the screen of a chat you started with +, its keys taken by a click, '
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
      final chats = races.containerOf(tester).read(chatsProvider).requireValue;
      final started = chats.last;
      backend
        ..chats = [
          ...chats.take(chats.length - 1),
          started.copyWith(state: AgentState.stopped, stop: AgentStop.error),
        ]
        ..screens[started.id] = 'The agent stopped.';
      await deliver(tester);
      await showScreenWithKeys(tester, started.id);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.pressed, [(started.id, 'enter')]);
    },
  );
}
