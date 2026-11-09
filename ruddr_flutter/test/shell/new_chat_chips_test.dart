import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// A folder whose name is longer than a phone's app bar holds.
const longName = 'command-integration-regression-test-fixtures';

/// Search, the latest chat, in [longName]'s folder, which a new chat starts
/// in.
final inLongFolder = Chat(
  id: const ChatId(99),
  name: 'Search',
  project: longName,
  folder: '/scratch/$longName',
  latestAt: ChatState.drawnAt,
);

/// The header chip that reads [label].
Finder chip(String label) => find.widgetWithText(HeaderChip, label);

/// Whether the text that reads [text] is cut short, ending in ….
bool cutShort(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines;

void main() {
  group(
    'Given the latest chat on the phone in a folder whose name is longer than the app bar holds,',
    () {
      testWidgets('when you tap + on Home, '
          'then the new chat\'s role chip stands whole on the screen.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

        await tester.tap(findGlyph(Glyphs.plus));
        await settle(tester);

        expect(
          tester.getRect(chip('Coordinator')).right,
          lessThanOrEqualTo(phoneDrawing.width),
        );
        expect(cutShort(tester, 'Coordinator'), isFalse);
      });

      testWidgets('when you tap + on Home, '
          'then the new chat\'s project chip ends its name in ….', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

        await tester.tap(findGlyph(Glyphs.plus));
        await settle(tester);

        expect(cutShort(tester, longName), isTrue);
      });

      testWidgets('when you tap + on Home and then the role chip, '
          'then its menu opens.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));
        await tester.tap(findGlyph(Glyphs.plus));
        await settle(tester);

        await tester.tap(chip('Coordinator'));
        await settle(tester);

        expect(find.byType(MenuPanel), findsOneWidget);
      });
    },
  );

  group(
    'Given the latest chat in a folder whose name is longer than a 700 px desktop window\'s header holds,',
    () {
      testWidgets('when you tap +, '
          'then the new chat\'s role chip stands whole in its header.', (
        tester,
      ) async {
        setWindowSize(tester, const Size(700, 800));
        await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

        await tester.tap(findGlyph(Glyphs.plus));
        await settle(tester);

        expect(
          tester.getRect(chip('Coordinator')).right,
          lessThanOrEqualTo(700),
        );
        expect(cutShort(tester, 'Coordinator'), isFalse);
      });

      testWidgets('when you tap +, '
          'then the new chat\'s project chip ends its name in ….', (
        tester,
      ) async {
        setWindowSize(tester, const Size(700, 800));
        await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

        await tester.tap(findGlyph(Glyphs.plus));
        await settle(tester);

        expect(cutShort(tester, longName), isTrue);
      });
    },
  );

  testWidgets(
    'Given the latest chat in a folder of a long name, '
    'in a desktop window 900 px wide, '
    'when you tap +, '
    'then how the new chat will be named gives way before its project chip.',
    (tester) async {
      setWindowSize(tester, const Size(900, 800));
      await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);

      expect(cutShort(tester, 'named after your first message'), isTrue);
      expect(cutShort(tester, longName), isFalse);
    },
  );
}
