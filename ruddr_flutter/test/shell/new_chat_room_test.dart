import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'new_chat_chips_test.dart' show cutShort, inLongFolder, longName;
import 'new_chat_test.dart' as fresh;

/// A role's name of thirty-two wide letters, as long as the server takes.
const wideRole = 'wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww';

void main() {
  testWidgets(
    'Given a server role of thirty-two wide letters and a new chat in pebble_sync on the phone, '
    'when that role is chosen, '
    "then its chip ends its name in … before the chip of what it runs on, at its row's end, while the project chip stays whole.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: Role.coordinator, agent: AgentKind.claude),
            Role(name: wideRole, agent: AgentKind.codex),
          ],
        ),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);

      await tester.tap(fresh.item(Role.labelOf(wideRole)));
      await settle(tester);

      // Their row of their own under New chat's name, inside its room
      // (L128).
      final room = find
          .ancestor(
            of: find.byType(NewChatChips),
            matching: find.byType(Padding),
          )
          .first;
      final end =
          tester.getRect(room).right -
          tester.widget<Padding>(room).padding.horizontal / 2 * PhoneShell.zoom;

      expect(cutShort(tester, Role.labelOf(wideRole)), isTrue);
      expect(
        tester.getRect(fresh.chip(Role.labelOf(wideRole))).right,
        lessThan(tester.getRect(runsOnChip).left),
      );
      expect(tester.getRect(runsOnChip).right, moreOrLessEquals(end));
      expect(cutShort(tester, 'pebble_sync'), isFalse);
    },
  );

  testWidgets(
    'Given a server role of thirty-two wide letters and a new chat in a folder of a long name on the phone, '
    'when that role is chosen, '
    'then both chips end their names in …, each as wide as the other.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [inLongFolder],
          roleFiles: const [
            Role(name: Role.coordinator, agent: AgentKind.claude),
            Role(name: wideRole, agent: AgentKind.codex),
          ],
        ),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);

      await tester.tap(fresh.item(Role.labelOf(wideRole)));
      await settle(tester);

      expect(cutShort(tester, Role.labelOf(wideRole)), isTrue);
      expect(cutShort(tester, longName), isTrue);
      expect(
        tester.getSize(fresh.chip(Role.labelOf(wideRole))).width,
        moreOrLessEquals(tester.getSize(fresh.chip(longName)).width),
      );
    },
  );

  testWidgets(
    'Given a new chat in a folder of a long name, cut short in a desktop window 700 px wide, '
    'when the window widens to 1000 px, '
    'then the next frame shows its project chip whole, at its final width.',
    (tester) async {
      setWindowSize(tester, const Size(700, 800));
      await pumpApp(tester, backend: FakeBackend(chats: [inLongFolder]));
      await tapPlus(tester);
      await settle(tester);

      setWindowSize(tester, const Size(1000, 800));
      await tester.pump();
      final next = tester.getSize(fresh.chip(longName));
      final whole = !cutShort(tester, longName);
      await settle(tester);

      expect(whole, isTrue);
      expect(next, tester.getSize(fresh.chip(longName)));
    },
  );

  testWidgets('Given a new chat on the desktop, '
      'when its role chip is tapped, '
      "then its menu opens from the chip's left edge.", (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);

    await tester.tap(fresh.chip('Coordinator'));
    await settle(tester);
    final menu = tester.getRect(find.byType(MenuPanel));

    expect(menu.left, tester.getRect(fresh.chip('Coordinator')).left);
  });

  testWidgets(
    'Given a server role of thirty-two wide letters and a new chat on the desktop, '
    'when its role chip is tapped, '
    "then that role's item ends its name in … inside the menu.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: Role.coordinator, agent: AgentKind.claude),
            Role(name: wideRole, agent: AgentKind.codex),
          ],
        ),
      );
      await tapPlus(tester);
      await settle(tester);

      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);
      final overflow = tester.takeException();

      expect(overflow, isNull);
      expect(cutShort(tester, Role.labelOf(wideRole)), isTrue);
      expect(
        tester.getRect(find.text(Role.labelOf(wideRole))).right,
        lessThanOrEqualTo(tester.getRect(find.byType(MenuPanel)).right),
      );
    },
  );
}
