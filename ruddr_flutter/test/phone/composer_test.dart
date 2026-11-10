import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/composer_test.dart' show field, written;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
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

  testWidgets('Given the chats on the phone, '
      "when Search's row is tapped, "
      'then Search opens with its field not taking the keys.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
  });
}
