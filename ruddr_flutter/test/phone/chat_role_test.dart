import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/agent_card_test.dart'
    show openRoles, pickRole, roleMenu, roleValue, rolesOf;
import '../shell/chat_role_test.dart' show yourRoles;
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/semantics.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'compaction_test.dart' show openOnPhone;

// A chat's role on the phone (L215; A140): the agent's card, which the app
// bar's avatar opens as a sheet, holds the Role row as the desktop's card
// does, its roles dropping down as a sheet of their own; the chat's ⋮
// holds no Role….

void main() {
  readsSemantics();

  group(
    "Given Design pages on the phone at rest, kestrel's coordinator, with your roles coordinator, implementer and reviewer,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..roleFiles = yourRoles,
      );

      testWidgets(
        "when the app bar's avatar is tapped and its role tapped in its sheet, "
        'then the roles rise in a sheet, No role, Coordinator checked, Implementer and Reviewer, with no Roles and teams…, which the phone has no screen for yet.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );
          await openSheet(tester);

          await openRoles(tester);

          expect(
            (
              card: Popover.inSheet(tester.element(roleValue)),
              roles: Popover.inSheet(tester.element(roleMenu)),
              listed: rolesOf(tester),
            ),
            (
              card: true,
              roles: true,
              listed: 'No role, Coordinator ✓, Implementer, Reviewer',
            ),
          );
        },
      );

      testWidgets(
        "when the app bar's avatar is tapped and Reviewer tapped in its sheet's roles, "
        'then the server is asked to give Design pages reviewer.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );
          await openSheet(tester);

          await pickRole(tester, 'Reviewer');

          expect(backend.rolesGiven, [(PickerPage.designPages.id, 'reviewer')]);
        },
      );

      testWidgets('when its ⋮ is tapped, '
          'then its menu holds no Role….', (tester) async {
        await showAgentsPageOnPhone(
          tester,
          backend,
          chat: PickerPage.designPages.id,
        );

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuOf(tester), isNot(contains('Role…')));
      });
    },
  );
}
