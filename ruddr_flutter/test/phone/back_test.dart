import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/phone/chat_screen.dart';
import 'package:command_flutter/src/shell/chat_list.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Finds what [finder] finds on the chat pushed over Home.
Finder onChat(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

void main() {
  testWidgets('Given Search\'s chat pushed over Home, '
      'with the keyboard up for its composer, '
      'when you tap ←, '
      'then the chat goes at once, and the keyboard with it.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(
      find.ancestor(
        of: find.text('Search · Larch'),
        matching: find.byType(ChatRow),
      ),
    );
    await settle(tester);
    await tester.showKeyboard(onChat(find.byType(EditableText)));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    await tester.tap(onChat(findGlyph(Glyphs.back)));
    await settle(tester);

    expect(find.byType(ChatScreen), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
