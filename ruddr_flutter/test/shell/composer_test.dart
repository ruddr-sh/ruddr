import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show openedOf;
import '../support/system.dart';

/// The composer's field.
final field = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// What the composer's field holds.
String written(WidgetTester tester) =>
    tester.widget<EditableText>(field).controller.text;

/// What the composer says under its box of why what came back to it
/// didn't go, [why] in the server's words (A228).
Finder notSentUnderBox(String why) => find.descendant(
  of: find.byType(Composer),
  matching: find.text('Not sent · $why'),
);

/// How much of the composer's edge shows: its line's opacity, over its
/// box or on it, 0 when it draws none.
double edgeOf(WidgetTester tester) {
  final box = tester.widget<Container>(
    find
        .descendant(of: find.byType(Composer), matching: find.byType(Container))
        .first,
  );
  final edge =
      (box.foregroundDecoration as BoxDecoration?)?.border ??
      (box.decoration as BoxDecoration?)?.border;
  return edge?.top.color.a ?? 0;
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

/// A backend whose server refuses each send.
class FailingSends extends FakeBackend {
  FailingSends({super.chats});

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async => throw const Refused('The server is down.');
}

void main() {
  readsSemantics();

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
        'then its box draws no edge.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await settle(tester);

      expect(edgeOf(tester), 0);
    });

    testWidgets('when you write in the field, '
        'then its box draws no edge.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await tester.enterText(field, 'B it is.');
      await settle(tester);

      expect(edgeOf(tester), 0);
    });
  });

  group('Given Search pushed on the phone,', () {
    testWidgets('when you tap the field, '
        'then its box draws no edge.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await settle(tester);

      expect(edgeOf(tester), 0);
    });

    testWidgets('when you write in the field, '
        'then its box draws no edge.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(field);
      await tester.enterText(field, 'B it is.');
      await settle(tester);

      expect(edgeOf(tester), 0);
    });
  });

  group('Given a server that refuses each send and Search open,', () {
    testWidgets('when you send what you wrote, '
        'then it comes back to the field.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await tester.pump();

      expect(written(tester), 'B it is.');
    });

    testWidgets(
      'when you send what you wrote, '
      "then why shows under the box, in the server's words, and nothing is reported.",
      (tester) async {
        await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
        await showChat(tester, ChatState.search.id);

        await tester.enterText(field, 'B it is.');
        await ctrlEnter(tester);
        await tester.pump();
        await tester.pump(motionLimit);
        final reported = tester.takeException();

        expect(
          (
            why: notSentUnderBox('The server is down.').evaluate().length,
            reported: reported,
          ),
          (why: 1, reported: null),
        );
      },
    );

    testWidgets('when you send what you wrote, '
        'then midway why is opening in under the box.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        openedOf(tester, notSentUnderBox('The server is down.')),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when you send what you wrote, then clear it, '
        'then nothing stands under the box.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await settle(tester);

      await tester.enterText(field, '');
      await settle(tester);

      expect(notSentUnderBox('The server is down.'), findsNothing);
    });

    testWidgets('when you send what you wrote, then write more, '
        'then why still stands under the box.', (tester) async {
      await pumpApp(tester, backend: FailingSends(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.enterText(field, 'B it is.');
      await ctrlEnter(tester);
      await settle(tester);

      await tester.enterText(field, 'B it is, as drawn.');
      await settle(tester);

      expect(notSentUnderBox('The server is down.'), findsOneWidget);
    });
  });

  group('Given Search open, its field taking what you write,', () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.tap(field);
      await tester.enterText(field, 'B it is.');
      await settle(tester);

      expect(await captureWindow(tester, 'l134/desktop.light'), desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.tap(field);
      await tester.enterText(field, 'B it is.');
      await settle(tester);

      expect(await captureWindow(tester, 'l134/desktop.dark'), desktopDrawing);
    });
  });

  group(
    'Given Search pushed on the phone, its field taking what you write,',
    () {
      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setPhoneDrawingSize(tester);
        setSystemBrightness(tester, Brightness.light);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showChat(tester, ChatState.search.id);
        await tester.tap(field);
        await tester.enterText(field, 'B it is.');
        await settle(tester);

        expect(await captureWindow(tester, 'l134/phone.light'), phoneDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setPhoneDrawingSize(tester);
        setSystemBrightness(tester, Brightness.dark);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showChat(tester, ChatState.search.id);
        await tester.tap(field);
        await tester.enterText(field, 'B it is.');
        await settle(tester);

        expect(await captureWindow(tester, 'l134/phone.dark'), phoneDrawing);
      });
    },
  );
}
