import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/widgets/popover.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/new_chat_test.dart' show chip, item, pathField;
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

void main() {
  testWidgets(
    'Given a new chat on a phone turned sideways, above a 200 px keyboard, '
    'when you open its folder chip\'s menu, '
    'then the menu opens under the chip and stands as far above the keyboard as under the chip, nothing overflowing.',
    (tester) async {
      setSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);
      await tapPlus(tester);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();
      await settle(tester);

      expect(tester.takeException(), isNull);
      final panel = tester.getRect(menu);
      final under = panel.top - tester.getRect(chip('Larch')).bottom;
      expect(under, greaterThanOrEqualTo(0));
      expect(sideways.height - 200 - panel.bottom, under);
    },
  );

  group(
    'Given a new chat\'s folder menu open on a phone turned sideways, above a 200 px keyboard,',
    () {
      testWidgets(
        'when you scroll to Another folder… and tap it, '
        'then the path\'s field shows whole in the menu, above the keyboard.',
        (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: ChatState.atRest),
            seeds: () => 'as56',
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);
          await tapPlus(tester);
          await settle(tester);
          setKeyboard(tester, 200);
          await tester.pump();
          await tester.tap(chip('Larch'));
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

      testWidgets('and its path\'s field open, '
          'when you drag the menu down, '
          'then its first folder shows whole at the menu\'s top.', (
        tester,
      ) async {
        setSideways(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          seeds: () => 'as56',
        );
        openChat(tester, ChatState.search.id);
        await settle(tester);
        await tapPlus(tester);
        await settle(tester);
        setKeyboard(tester, 200);
        await tester.pump();
        await tester.tap(chip('Larch'));
        await tester.pump();
        await settle(tester);
        await tester.ensureVisible(item('Another folder…'));
        await settle(tester);
        await tester.tap(item('Another folder…'));
        await tester.pump();
        await settle(tester);

        await tester.drag(menuItems, const Offset(0, 300));
        await settle(tester);

        final first = tester.getRect(find.byType(MenuItem).first);
        final shown = tester.getRect(menuItems);
        expect(first.top, greaterThanOrEqualTo(shown.top));
        expect(first.bottom, lessThanOrEqualTo(shown.bottom));
      });
    },
  );

  testWidgets(
    'Given a new chat on a phone 360 px tall turned sideways, with no keyboard up, after chats in nine folders, '
    'when you open its folder chip\'s menu, '
    'then the menu stands above the gesture bar, nothing overflowing.',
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
      openChat(tester, const ChatId(1));
      await settle(tester);
      await tapPlus(tester);
      await settle(tester);

      await tester.tap(chip('atlas'));
      await tester.pump();
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(menu).bottom,
        lessThanOrEqualTo(shortSideways.height - shortBars.bottom),
      );
    },
  );

  testWidgets(
    'Given a new chat\'s folder menu above a 200 px keyboard on a sideways phone, '
    'when the status bar grows and moves its chip down, '
    'then the menu follows its chip while still fitting above the keyboard.',
    (tester) async {
      setSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);
      await tapPlus(tester);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await settle(tester);
      final before = tester.getRect(find.byType(MenuPanel));
      final gap = before.top - tester.getRect(chip('Larch')).bottom;

      tester.view.viewPadding = const FakeViewPadding(
        top: 64,
        left: 48,
        bottom: 20,
      );
      setKeyboard(tester, 200);
      await tester.pump();
      await settle(tester);

      final after = tester.getRect(find.byType(MenuPanel));
      expect(after.top, greaterThan(before.top));
      expect(after.top - tester.getRect(chip('Larch')).bottom, gap);
      expect(after.bottom, lessThanOrEqualTo(sideways.height - 200));
      expect(tester.takeException(), isNull);
    },
  );
}
