import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/composer_test.dart' show field, written;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'push_test.dart' show rowOf;

void main() {
  testWidgets('Given Search open on the phone, '
      'when you write a message and press Enter, and the platform adds its new line, '
      'then nothing is sent and the field keeps the new line.', (tester) async {
    setPhoneDrawingSize(tester);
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
  });

  testWidgets('Given Search open on the phone, the keyboard up for its field, '
      'when you write a message and tap Send, '
      'then the message goes and the keyboard goes away.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await tester.showKeyboard(field);
    await tester.enterText(field, 'B it is.');

    await tester.tap(find.byType(SendButton));
    await tester.pump();

    expect(
      (sent: backend.sent.length, keyboard: tester.testTextInput.isVisible),
      (sent: 1, keyboard: false),
    );
  });

  testWidgets('Given the chats on the phone, '
      "when Search's row is tapped, "
      'then Search opens with its field not taking the keys.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
  });

  group('Given Search open on the phone, the keyboard up for its field, '
      'a message written,', () {
    // Sent as page 21's sent state draws it, light or dark, over a bar.
    Future<void> sent(WidgetTester tester, Brightness theme) async {
      setSystemBrightness(tester, theme);
      const bars = FakeViewPadding(top: 30, bottom: 24);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      addTearDown(tester.view.reset);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.showKeyboard(field);
      await tester.enterText(field, "Let's land it once the review passes.");
      await tester.tap(find.byType(SendButton));
      await settle(tester);
    }

    testWidgets('when Send is tapped and captured in the light theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await sent(tester, Brightness.light);

      expect(await captureWindow(tester, 'l129/sent.light'), phoneDrawing);
    });

    testWidgets('when Send is tapped and captured in the dark theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await sent(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l129/sent.dark'), phoneDrawing);
    });
  });
}
