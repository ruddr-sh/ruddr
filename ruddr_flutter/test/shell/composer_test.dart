import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// The composer's field.
final field = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// What the composer's field holds.
String written(WidgetTester tester) =>
    tester.widget<EditableText>(field).controller.text;

/// How much of the composer's edge shows: its line's opacity.
double edgeOf(WidgetTester tester) {
  final box = tester.widget<Container>(
    find
        .descendant(of: find.byType(Composer), matching: find.byType(Container))
        .first,
  );
  return (box.foregroundDecoration! as BoxDecoration).border!.top.color.a;
}

/// Opens [chat] and waits for it to fade in.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Presses Enter with Shift held.
Future<void> shiftEnter(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

/// A backend whose sends fail, as a server that is down does.
class FailingSends extends FakeBackend {
  FailingSends({super.chats});

  @override
  Future<void> send(ChatId chat, String text) async =>
      throw StateError('The server is down.');
}

void main() {
  testWidgets('Given Search open, '
      'when the chat is on screen, '
      'then its composer offers to message Search.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await showChat(tester, ChatState.search.id);

    expect(find.text('Message Search…'), findsOneWidget);
  });

  group('Given Search open,', () {
    testWidgets('when you write a message and press Ctrl+Enter, '
        'then it goes to Search\'s agent.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
    });

    testWidgets('when you write a message and press Ctrl+Enter, '
        'then the field empties at once.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);

      expect(written(tester), isEmpty);
    });

    testWidgets(
      'when you write a message and press Ctrl with the keypad\'s Enter, '
      'then it goes to Search\'s agent.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        await tester.enterText(field, 'B it is.');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
      },
    );

    testWidgets(
      'when you write a message and press Enter, and the platform adds its new line, '
      'then nothing is sent and the field keeps the new line.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.enterText(field, 'B it is.');

        final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        // The platform's text entry comes as a message of its own, after the
        // key's, and only for a key the app left to it.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'B it is.\n',
            selection: TextSelection.collapsed(offset: 9),
          ),
        );
        await tester.pump();

        expect(handled, isFalse);
        expect(backend.sent, isEmpty);
        expect(written(tester), 'B it is.\n');
      },
    );

    testWidgets('when you write a message and tap Send, '
        'then it goes to Search\'s agent.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
    });

    testWidgets('when you write a message with spaces around it and send it, '
        'then it goes as you wrote it, spaces and all.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, '  B it is.\n');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, '  B it is.\n')]);
    });

    testWidgets('when you press Shift+Enter, '
        'then nothing is sent and what you wrote stays.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await shiftEnter(tester);
      await tester.pump();

      expect(backend.sent, isEmpty);
      expect(written(tester), 'B it is.');
    });

    testWidgets('when you press Ctrl+Enter with only spaces written, '
        'then nothing is sent.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, '   ');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.sent, isEmpty);
    });

    testWidgets(
      'when you press Ctrl+Enter while an input method composes a word, '
      'then nothing is sent.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.showKeyboard(field);

        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'にほ',
            composing: TextRange(start: 0, end: 2),
          ),
        );
        await tester.pump();
        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.sent, isEmpty);
      },
    );

    testWidgets('when you tap the field, '
        'then its edge starts showing.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(edgeOf(tester), inExclusiveRange(0, Palette.light.line2.a));
    });

    testWidgets('when you tap the field, '
        'then its edge shows in full within motion.md\'s limit.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(edgeOf(tester), Palette.light.line2.a);
    });
  });

  group('Given a server that fails to send and Search open,', () {
    testWidgets('when you send what you wrote, '
        'then it comes back to the field.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await tester.pump();
      final reported = tester.takeException();

      expect(reported, isA<StateError>());
      expect(written(tester), 'B it is.');
    });

    testWidgets('when you send what you wrote, '
        'then the failure is reported.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await tester.pump();
      final reported = tester.takeException();

      expect(reported, isA<StateError>());
    });
  });

  testWidgets('Given reduced motion and Search open, '
      'when you tap the field, '
      'then one frame shows its edge and nothing moves.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await tester.tap(field);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(edgeOf(tester), Palette.light.line2.a);
  });
}
