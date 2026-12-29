import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';

/// Finds what [finder] finds on the agent's screen pushed over its chat.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

/// Where the phone's keyboard types into the terminal, which no one sees.
Finder get keyboardField => onScreen(
  find.descendant(
    of: find.byType(KeyboardKeys),
    matching: find.byType(EditableText),
  ),
);

/// Pushes Retry fix's chat and then its agent's screen, from Open its terminal on
/// its card, taps its terminal, which brings the keyboard up for it, and
/// taps ^C, whose question asks in the box's place.
Future<void> askWithKeyboardUp(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.tap(
    find.ancestor(
      of: find.text('Retry fix · pebble_sync'),
      matching: find.byType(ChatRow),
    ),
  );
  await settle(tester);
  await tester.tap(find.text('Open its terminal'));
  await settle(tester);
  await tester.tapAt(
    terminalShows(tester, find.byType(EmergencyScreen)).center,
  );
  await tester.pump(kDoubleTapTimeout);
  await tester.tap(onScreen(find.text('^C')));
  await settle(tester);
}

void main() {
  group('Given the keyboard up for the terminal, '
      'and Ctrl+C\'s question asking in the box\'s place,', () {
    testWidgets('when you press the keyboard\'s action key, '
        'then nothing goes to the agent while the question asks.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await askWithKeyboardUp(tester, backend);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      expect(onScreen(find.text('Send Ctrl+C to the agent?')), findsOneWidget);
    });

    testWidgets('when you press the keyboard\'s action key, '
        'then the keyboard stays up for the terminal.', (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await askWithKeyboardUp(tester, backend);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        tester.widget<EditableText>(keyboardField).focusNode.hasFocus,
        isTrue,
      );
    });

    testWidgets('when you type yes on the keyboard and then tap Cancel, '
        'then nothing typed while it asked goes to the agent.', (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await askWithKeyboardUp(tester, backend);

      tester.testTextInput.enterText('  yes');
      await tester.pump();
      await tester.tap(onScreen(find.text('Cancel')));
      await settle(tester);

      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
    });

    testWidgets(
      'when you tap Cancel, type y on the keyboard and press its action key, '
      'then the agent gets y, then Enter.',
      (tester) async {
        final backend = FakeBackend(chats: [FailedState.blocked])
          ..screens[ChatState.retryFix.id] = FailedState.screen;
        await askWithKeyboardUp(tester, backend);

        await tester.tap(onScreen(find.text('Cancel')));
        await settle(tester);
        tester.testTextInput.enterText('  y');
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(backend.typedIn(ChatState.retryFix.id), 'y${keyBytes.enter}');
      },
    );
  });
}
