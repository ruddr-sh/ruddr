import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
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

/// A folder's name longer than the phone's row under New chat's name
/// holds, where its project chip stands alone.
const longerName =
    'command-integration-regression-test-fixtures-and-golden-captures';

/// Search, the latest chat, in [longerName]'s folder.
final inLongerFolder = Chat(
  id: const ChatId(99),
  name: 'Search',
  project: longerName,
  folder: '/scratch/$longerName',
  latestAt: ChatState.drawnAt,
);

/// The header chip that reads [label].
Finder chip(String label) => find.widgetWithText(HeaderChip, label);

/// Whether the text that reads [text] is cut short, ending in ….
bool cutShort(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines;

void main() {
  testWidgets(
    'Given the latest chat on the phone in a folder whose name is longer than the row under the app bar holds, '
    'when you tap + on Home, '
    "then the new chat's project chip ends its name in ….",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: [inLongerFolder]));

      await chooseNewChat(tester);
      await settle(tester);

      expect(cutShort(tester, longerName), isTrue);
    },
  );

  testWidgets(
    "Given the latest chat in a folder whose name is longer than a 700 px desktop window's header holds, "
    'when you tap +, '
    "then the new chat's project chip ends its name in ….",
    (tester) async {
      setWindowSize(tester, const Size(700, 800));
      await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

      await chooseNewChat(tester);
      await settle(tester);

      expect(cutShort(tester, longName), isTrue);
    },
  );

  testWidgets(
    'Given the latest chat in a folder of a long name, in a desktop window 880 px wide, '
    'when you tap +, '
    'then how the new chat will be named gives way before its project chip.',
    (tester) async {
      setWindowSize(tester, const Size(880, 800));
      await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));

      await chooseNewChat(tester);
      await settle(tester);

      expect(cutShort(tester, 'named after your first message'), isTrue);
      expect(cutShort(tester, longName), isFalse);
    },
  );
}
