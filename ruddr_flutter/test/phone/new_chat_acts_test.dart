import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// A new chat's first message on the phone is an act of yours, as on the
// desktop (A425): in the frame you send it, its thread holds it on its
// way, the server's start held a while.

/// Finds what [finder] finds on the chat pushed over Home.
Finder onChat(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

void main() {
  testWidgets(
    'Given a new chat opened from Home with + on the phone 360 wide, the server holding its start, '
    'when its first message is sent, '
    'then in the frame you send it its thread holds the message.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      holdLaunches(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await chooseNewChat(tester);
      await settle(tester);

      await tester.enterText(
        onChat(find.byType(EditableText)),
        'Next: the empty state for Search.',
      );
      await tester.tap(onChat(findGlyph(Glyphs.send)));
      await tester.pump();

      expect(
        onChat(
          find.text('Next: the empty state for Search.', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );
}
