import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import 'live_line_test.dart' show chatsWith, onLine;

// The … that ends a line under way, drawn by the piece whose face moves,
// never typed into its words (polish.md, *3*; L252).

void main() {
  testWidgets(
    'Given Design pages open, its agent working, hc saying "Drawing the Projects view…", '
    'when its chat opens, '
    'then the line ends in that one … alone.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              status: 'Drawing the Projects view…',
            ),
          ),
        ),
      );

      await showChat(tester, ChatState.designPages.id);

      expect(onLine('Drawing the Projects view…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages open, its agent working, hc saying "Drawing the Projects view...", '
    'when its chat opens, '
    'then the line ends in one … in place of the three dots.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              status: 'Drawing the Projects view...',
            ),
          ),
        ),
      );

      await showChat(tester, ChatState.designPages.id);

      expect(onLine('Drawing the Projects view…'), findsOneWidget);
    },
  );
}
