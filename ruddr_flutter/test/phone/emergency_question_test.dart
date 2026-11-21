import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Finds what [finder] finds on the agent's screen pushed over its chat.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

/// The field where you type to the agent.
Finder get typeField => onScreen(find.byType(EditableText));

/// Pushes Retry fix's chat and then its agent's screen, from Open screen on
/// its card, takes its keys, types [line] where you type, with the keyboard
/// up, and taps Ctrl+C, whose question asks in that place.
Future<void> askOverLine(
  WidgetTester tester,
  FakeBackend backend, {
  required String line,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.tap(
    find.ancestor(
      of: find.text('Retry fix · pebble_sync'),
      matching: find.byType(ChatRow),
    ),
  );
  await settle(tester);
  await tester.tap(find.text('Open screen'));
  await settle(tester);
  await tester.tap(onScreen(find.text('Take the keys')));
  await settle(tester);
  await tester.showKeyboard(typeField);
  await tester.enterText(typeField, line);
  await tester.tap(onScreen(find.text('Ctrl+C')));
  await settle(tester);
}

void main() {
  group(
    'Given the keys taken, y typed where you type, and Ctrl+C\'s question asking over it,',
    () {
      testWidgets('when you press the keyboard\'s action key, '
          'then nothing goes to the agent while the question asks.', (
        tester,
      ) async {
        final backend = FakeBackend(chats: [FailedState.blocked])
          ..screens[ChatState.retryFix.id] = FailedState.screen;
        await askOverLine(tester, backend, line: 'y');

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(backend.pressed, isEmpty);
        expect(
          onScreen(find.text('Send Ctrl+C to the agent?')),
          findsOneWidget,
        );
      });

      testWidgets('when you press the keyboard\'s action key, '
          'then the keyboard stays up for where you type.', (tester) async {
        final backend = FakeBackend(chats: [FailedState.blocked])
          ..screens[ChatState.retryFix.id] = FailedState.screen;
        await askOverLine(tester, backend, line: 'y');

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(tester.testTextInput.isVisible, isTrue);
      });

      testWidgets('when you type yes on the keyboard and then tap Cancel, '
          'then where you type is back holding only y.', (tester) async {
        final backend = FakeBackend(chats: [FailedState.blocked])
          ..screens[ChatState.retryFix.id] = FailedState.screen;
        await askOverLine(tester, backend, line: 'y');

        tester.testTextInput.enterText('yes');
        await tester.pump();
        await tester.tap(onScreen(find.text('Cancel')));
        await settle(tester);

        expect(tester.widget<EditableText>(typeField).controller.text, 'y');
      });

      testWidgets(
        'when you tap Cancel and then press the keyboard\'s action key, '
        'then the agent gets y, then Enter.',
        (tester) async {
          final backend = FakeBackend(chats: [FailedState.blocked])
            ..screens[ChatState.retryFix.id] = FailedState.screen;
          await askOverLine(tester, backend, line: 'y');

          await tester.tap(onScreen(find.text('Cancel')));
          await settle(tester);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();

          expect(backend.pressed, [
            (ChatState.retryFix.id, 'y'),
            (ChatState.retryFix.id, 'enter'),
          ]);
        },
      );
    },
  );
}
