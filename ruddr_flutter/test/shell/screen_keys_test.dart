import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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

/// A backend whose keys fail while [down] holds, as when the terminal is
/// gone.
class DroppingKeys extends FakeBackend {
  DroppingKeys({super.chats}) {
    screens[ChatState.retryFix.id] = FailedState.screen;
  }

  var down = false;

  @override
  Future<void> keys(ChatId chat, String key) async {
    if (down) throw StateError('terminal disconnected');
    pressed.add((chat, key));
  }
}

/// The field where you type to the agent.
Finder get typingField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

/// What the field where you type to the agent holds.
String typed(WidgetTester tester) =>
    tester.widget<EditableText>(typingField).controller.text;

/// Opens [chat], then its screen from its card, and takes its keys.
Future<void> showScreenWithKeys(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await takeTheKeys(tester);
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

/// Opens the screen again from the chat's card, and takes its keys again.
Future<void> openScreenAgainWithKeys(WidgetTester tester) async {
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await takeTheKeys(tester);
  await tester.pump();
}

/// Types [line] in the field and sends it with Enter.
Future<void> typeLine(WidgetTester tester, String line) async {
  await tester.enterText(typingField, line);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

/// Clicks into the agent's screen, so that keys go to the agent once you
/// took them.
Future<void> clickIntoScreen(WidgetTester tester) =>
    clickIntoTerminal(tester, find.byType(ScreenView));

/// Fails the first key, and takes the failure it reports.
Future<Object?> failFirstKey(WidgetTester tester, PendingKey backend) async {
  backend.first.completeError(StateError('terminal disconnected'));
  await tester.pump();
  return tester.takeException();
}

void main() {
  testWidgets('Given the first key of no is still being sent, '
      'when that key fails, '
      'then no is back in the field to send again.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');

    await failFirstKey(tester, backend);

    expect(typed(tester), 'no');
  });

  testWidgets('Given the first key of no is still being sent, '
      'and ok typed in the field since, '
      'when that key fails, '
      'then the field holds no ahead of ok.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');
    await tester.enterText(typingField, 'ok');

    await failFirstKey(tester, backend);

    expect(typed(tester), 'no ok');
  });

  group('Given the first key of ab is still being sent, '
      'and cd sent after it,', () {
    testWidgets('when that key fails, '
        'then nothing more goes to the agent.', (tester) async {
      final backend = PendingKey(chats: [FailedState.blocked]);
      await pumpApp(tester, backend: backend);
      await showScreenWithKeys(tester, ChatState.retryFix.id);
      await typeLine(tester, 'ab');
      await typeLine(tester, 'cd');

      await failFirstKey(tester, backend);

      expect(backend.pressed.map((press) => press.$2), ['a']);
    });

    testWidgets('when that key fails, '
        'then ab and cd are back in the field, in their order.', (
      tester,
    ) async {
      final backend = PendingKey(chats: [FailedState.blocked]);
      await pumpApp(tester, backend: backend);
      await showScreenWithKeys(tester, ChatState.retryFix.id);
      await typeLine(tester, 'ab');
      await typeLine(tester, 'cd');

      await failFirstKey(tester, backend);

      expect(typed(tester), 'ab cd');
    });
  });

  testWidgets('Given ab went to the agent, '
      'when the first key of no fails, '
      'then only no is back in the field.', (tester) async {
    final backend = DroppingKeys(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'ab');

    backend.down = true;
    await typeLine(tester, 'no');
    tester.takeException();

    expect(typed(tester), 'no');
  });

  testWidgets('Given no failed and came back to the field, '
      'when you send ok in its place and that fails too, '
      'then only ok is back in the field.', (tester) async {
    final backend = DroppingKeys(chats: [FailedState.blocked])..down = true;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');
    tester.takeException();

    await typeLine(tester, 'ok');
    tester.takeException();

    expect(typed(tester), 'ok');
  });

  testWidgets('Given the first key of no failed, '
      'when you send ok after it, '
      'then ok and its Enter go to the agent.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');
    await failFirstKey(tester, backend);

    await typeLine(tester, 'ok');

    expect(backend.pressed.map((press) => press.$2), ['n', 'o', 'k', 'enter']);
  });

  testWidgets('Given the first key of ab is still being sent, '
      'when you go back to the chat, open the screen again and send cd, '
      'then each line reaches the agent intact and in order.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'ab');

    await backToChat(tester);
    await openScreenAgainWithKeys(tester);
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

  testWidgets('Given ok typed in the screen\'s field, '
      'when you go back to the chat and open the screen again, '
      'then ok is still in the field.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await tester.enterText(typingField, 'ok');
    await tester.pump();

    await backToChat(tester);
    await openScreenAgainWithKeys(tester);

    expect(typed(tester), 'ok');
  });

  testWidgets('Given the first key of no is still being sent, '
      'when you go back to the chat and that key fails, '
      'then no is in the field as you open the screen again.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');

    await backToChat(tester);
    await failFirstKey(tester, backend);
    await openScreenAgainWithKeys(tester);

    expect(typed(tester), 'no');
  });

  testWidgets('Given the first key of ab is still being sent, '
      'when you press Esc on the screen, '
      'then Esc goes after ab and its Enter.', (tester) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await typeLine(tester, 'ab');
    await clickIntoScreen(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    backend.first.complete();
    await tester.pump();

    expect(backend.pressed.map((press) => press.$2), [
      'a',
      'b',
      'enter',
      'esc',
    ]);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Meta and Down together, '
      'then nothing goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();

    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Ctrl, Alt and C together, '
      'then Ctrl+C is neither asked about nor sent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreenWithKeys(tester, ChatState.retryFix.id);
    await clickIntoScreen(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.text('Send Ctrl+C to the agent?'), findsNothing);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given the screen of a chat you started with +, its keys taken, '
      'when you click into it and press Enter, '
      'then its agent gets Enter.', (tester) async {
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
    await clickIntoScreen(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.pressed, [(started.id, 'enter')]);
  });
}
