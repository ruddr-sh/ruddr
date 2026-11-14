import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/new_chat_test.dart' show item, pathField;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'sideways_room_test.dart'
    show setShortSideways, shortBars, shortSideways;
import 'sideways_test.dart' show setKeyboard, setSideways, sideways;

/// The open menu's panel.
final menu = find.byType(MenuPanel);

/// Where the open menu's items show, inside its edge.
final menuItems = find
    .descendant(of: menu, matching: find.byType(Scrollable))
    .first;

/// The new chat's project chip, first in its app bar.
final projectChip = find
    .descendant(of: find.byType(ChatScreen), matching: find.byType(HeaderChip))
    .first;

void main() {
  testWidgets(
    'Given a new chat on a phone turned sideways, above a 200 px keyboard, '
    'when you open its project chip\'s menu, '
    'then the menu stands above the keyboard, nothing overflowing.',
    (tester) async {
      setSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await tapPlus(tester);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();

      await tester.tap(projectChip);
      await tester.pump();
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(menu).bottom,
        lessThanOrEqualTo(sideways.height - 200),
      );
    },
  );

  testWidgets(
    'Given a new chat\'s project menu open on a phone turned sideways, above a 200 px keyboard, '
    'when you scroll to Another folder… and tap it, '
    'then the path\'s field shows whole in the menu, above the keyboard.',
    (tester) async {
      setSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await tapPlus(tester);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();
      await tester.tap(projectChip);
      await tester.pump();
      await settle(tester);

      await tester.ensureVisible(item('Another folder…'));
      await settle(tester);
      await tester.tap(item('Another folder…'));
      await tester.pump();
      await settle(tester);

      final field = tester.getRect(pathField);
      expect(field.bottom, lessThanOrEqualTo(sideways.height - 200));
      final shown = tester.getRect(menuItems);
      expect(field.top, greaterThanOrEqualTo(shown.top));
      expect(field.bottom, lessThanOrEqualTo(shown.bottom));
    },
  );

  testWidgets(
    'Given a new chat on a phone 360 px tall turned sideways, with no keyboard up, after chats in nine folders, '
    'when you open its project chip\'s menu, '
    'then its items stand above the gesture bar, nothing overflowing.',
    (tester) async {
      setShortSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final (index, folder) in const [
              'atlas',
              'beacon',
              'cobalt',
              'delta',
              'ember',
              'fjord',
              'garnet',
              'harbor',
              'indigo',
            ].indexed)
              Chat(
                id: ChatId(index + 1),
                name: 'Notes',
                project: folder,
                folder: '~/code/$folder',
              ),
          ],
        ),
        seeds: () => 'as56',
      );
      await tapPlus(tester);
      await settle(tester);

      await tester.tap(projectChip);
      await tester.pump();
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(menuItems).bottom,
        lessThanOrEqualTo(shortSideways.height - shortBars.bottom),
      );
    },
  );
}
