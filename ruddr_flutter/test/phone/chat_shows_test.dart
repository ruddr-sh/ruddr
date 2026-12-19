import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// What the phone tells the server of the chat it shows (S520): the
/// server reads and builds the chat that shows first.
void main() {
  group('Given the phone at Home, Search listed,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.atRest));

    Future<void> openSearch(WidgetTester tester) async {
      await tester.tap(
        find.ancestor(
          of: find.text('Search · Larch'),
          matching: find.byType(ChatRow),
        ),
      );
      await settle(tester);
    }

    testWidgets('when you open Search from Home, '
        'then the server hears Search shows.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await openSearch(tester);
      await deliver(tester);

      expect(backend.seens, [(chat: ChatState.search.id, shows: true)]);
    });

    testWidgets('when you open Search from Home, and then tap ← back to Home, '
        'then the server hears Search shows, then that it stopped showing.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await openSearch(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(ChatScreen),
          matching: findGlyph(Glyphs.back),
        ),
      );
      await settle(tester);
      await deliver(tester);

      expect(backend.seens, [
        (chat: ChatState.search.id, shows: true),
        (chat: ChatState.search.id, shows: false),
      ]);
    });
  });
}
