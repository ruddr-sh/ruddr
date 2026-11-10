import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'composer_regressions_test.dart' show HeldSend;
import 'composer_test.dart' as composer;
import 'new_chat_test.dart' as fresh;

void main() {
  testWidgets('Given Search open with a message and a server that holds sends, '
      'when Send is tapped twice before the next frame, '
      'then the message is sent once.', (tester) async {
    final backend = HeldSend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await composer.showChat(tester, ChatState.search.id);
    await tester.enterText(composer.field, 'B it is.');

    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    final sent = [...backend.sent];
    backend.result.complete();
    await tester.pump();

    expect(sent, [(ChatState.search.id, 'B it is.')]);
    expect(composer.written(tester), isEmpty);
  });

  testWidgets('Given Search open while an input method composes a word, '
      'when Ctrl and the keypad Enter are pressed, '
      'then nothing is sent.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await composer.showChat(tester, ChatState.search.id);
    await tester.showKeyboard(composer.field);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'にほ',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(backend.sent, isEmpty);
    expect(composer.written(tester), 'にほ');
  });

  testWidgets(
    "Given Search open in a desktop's window with a message and platform text input, "
    'when Shift+Enter is followed by the platform newline update, '
    'then the message keeps its new line without sending.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await composer.showChat(tester, ChatState.search.id);
      await tester.enterText(composer.field, 'B it is.');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      // Native text entry is a separate platform message from its key event.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'B it is.\n',
          selection: TextSelection.collapsed(offset: 9),
        ),
      );
      await tester.pump();

      expect(handled, isFalse);
      expect(backend.sent, isEmpty);
      expect(composer.written(tester), 'B it is.\n');
    },
  );

  testWidgets('Given a new chat whose agent is still starting, '
      'when two later messages are sent before the start completes, '
      'then there is one launch and the later messages wait in order.', (
    tester,
  ) async {
    final backend = fresh.SlowStarts(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend, seeds: () => 'as56');
    await composer.showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await fresh.sendFromComposer(tester, 'Next: the empty state for Search.');
    await tester.pump();

    await fresh.sendFromComposer(tester, 'Both widths, please.');
    await fresh.sendFromComposer(tester, 'And the same in dark theme.');
    await tester.pump();
    final beforeStart = [...backend.sent];
    backend.letThrough();
    await deliver(tester);

    expect(beforeStart, isEmpty);
    expect(backend.launched, [
      (
        AgentKind.claude,
        '~/code/Larch',
        'Next: the empty state for Search.',
        'as56',
        'coordinator',
      ),
    ]);
    expect(backend.sent, [
      (const ChatId(9), 'Both widths, please.'),
      (const ChatId(9), 'And the same in dark theme.'),
    ]);
  });

  testWidgets('Given reduced motion and a new chat with its project menu open, '
      'when Escape closes the menu, '
      'then one frame removes it without animation.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await composer.showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.tap(fresh.chip('Larch'));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(find.byType(MenuPanel), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and an empty new chat, '
      'when another chat opens, '
      'then one frame removes the new row without animation.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await composer.showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.pump();

    await tester.tap(fresh.rowOf('Search · Larch'));
    await tester.pump();

    expect(fresh.rowOf('New chat · Larch'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
