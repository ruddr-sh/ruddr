import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'agent_card_test.dart' show openRoles, pickRole, roleMenu, roleValue;
import 'new_chat_chips_test.dart' show cutShort, inLongFolder, longName;
import 'new_chat_test.dart' as fresh;

/// A role's name of thirty-two wide letters, as long as the server takes.
const wideRole = 'wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww';

/// The server's roles: Coordinator, and one of [wideRole]'s name.
const wideRoles = [
  Role(name: Role.coordinator, agent: AgentKind.claude),
  Role(name: wideRole, agent: AgentKind.codex),
];

void main() {
  testWidgets(
    'Given a server role of thirty-two wide letters and a new chat on the phone, '
    'when that role is chosen from its card, '
    'then its Role row ends its name in …, inside the sheet.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, roleFiles: wideRoles),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await openRunsOn(tester);

      await pickRole(tester, Role.labelOf(wideRole));
      await settle(tester);

      expect(
        (
          cut: cutShort(tester, Role.labelOf(wideRole)),
          inside:
              tester.getRect(roleValue).right <=
              tester.getRect(find.byType(RunsOnCard)).right,
        ),
        (cut: true, inside: true),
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
      "when its card's role is clicked, "
      'then the roles drop down under it, inside the card.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);
    await openRunsOn(tester);

    await openRoles(tester);

    final role = tester.getRect(roleValue);
    final card = tester.getRect(find.byType(RunsOnCard));
    final menu = tester.getRect(roleMenu);
    expect(
      (
        under: menu.top >= role.bottom,
        inside: menu.left >= card.left && menu.right <= card.right,
      ),
      (under: true, inside: true),
    );
  });

  testWidgets(
    'Given a server role of thirty-two wide letters and a new chat on the desktop, '
    "when its card's role is clicked, "
    "then that role's item ends its name in … inside the roles.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, roleFiles: wideRoles),
      );
      await tapPlus(tester);
      await settle(tester);
      await openRunsOn(tester);

      await openRoles(tester);
      final overflow = tester.takeException();

      expect(overflow, isNull);
      expect(cutShort(tester, Role.labelOf(wideRole)), isTrue);
      expect(
        tester.getRect(find.text(Role.labelOf(wideRole))).right,
        lessThanOrEqualTo(tester.getRect(roleMenu).right),
      );
    },
  );
}
