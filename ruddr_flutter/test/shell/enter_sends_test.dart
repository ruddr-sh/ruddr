import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import 'composer_test.dart' show field, shiftEnter, written;
import 'ctrl_enter_test.dart' show yours;

void main() {
  group("Given Search open in a desktop's window,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.atRest));

    testWidgets('when you write a message and press Enter, '
        "then it goes to Search's agent.", (tester) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
    });

    testWidgets(
      'when you write a message and press Enter, '
      "then the field empties at once, the key kept from the platform's new line.",
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.search.id);

        await tester.enterText(field, 'B it is.');
        // The platform's text entry comes only for a key the app left to it.
        final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);

        expect((handled, written(tester)), (true, ''));
      },
    );

    testWidgets("when you write a message and press the keypad's Enter, "
        "then it goes to Search's agent.", (tester) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
    });

    testWidgets('when you press Enter with nothing written, '
        "then nothing is sent, the key kept from the platform's new line.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);

      await tester.showKeyboard(field);
      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(handled, isTrue);
      expect(backend.sent, isEmpty);
    });

    testWidgets('when you write a message and press Shift+Enter, '
        'then nothing is sent and what you wrote stays.', (tester) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await shiftEnter(tester);
      await tester.pump();

      expect(backend.sent, isEmpty);
      expect(written(tester), 'B it is.');
    });

    testWidgets('when you press Enter while an input method composes a word, '
        "then nothing is sent and the key is the input method's.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);
      await tester.showKeyboard(field);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'にほ',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pump();

      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(handled, isFalse);
      expect(backend.sent, isEmpty);
    });
  });

  group(
    "Given Design pages open in a desktop's window while its agent works,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.chats));

      testWidgets('when you write a message and press Enter, '
          'then it goes to the agent and its stop key stays unpressed.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await tester.enterText(field, 'And the same in dark theme.');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(backend.sent, [
          (ChatState.designPages.id, 'And the same in dark theme.'),
        ]);
        expect(backend.interrupted, isEmpty);
      });

      testWidgets(
        'when a message of yours is queued and you press Enter with nothing written, '
        'then its stop key stays unpressed.',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            yours('q', 'And the same in dark theme.'),
          ]);
          await deliver(tester);
          await tester.showKeyboard(field);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          expect(backend.interrupted, isEmpty);
        },
      );
    },
  );
}
