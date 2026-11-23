import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/agent_card_test.dart' show pick;
import '../shell/chat_role_test.dart' show roleRowOf, yourRoles;
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'compaction_test.dart' show openOnPhone;

// A chat's role on the phone (L215): the agent's card, which the app bar's
// avatar opens as a sheet, holds the roles' row as the desktop's card does;
// the chat's ⋮ holds no Role….

void main() {
  group(
    "Given Design pages on the phone at rest, herdr's coordinator, with your roles coordinator, implementer and reviewer,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..roleFiles = yourRoles,
      );

      testWidgets(
        "when the app bar's avatar is tapped, "
        'then its sheet reads No role, Coordinator, Implementer and Reviewer first, Coordinator marked.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · herdr',
          );

          await openSheet(tester);

          expect(
            (
              sheet: Popover.inSheet(tester.element(find.byType(RoleRow))),
              row: roleRowOf(tester),
            ),
            (sheet: true, row: 'No role, Coordinator ✓, Implementer, Reviewer'),
          );
        },
      );

      testWidgets(
        "when the app bar's avatar is tapped and Reviewer tapped in its sheet, "
        'then the server is asked to give Design pages reviewer.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · herdr',
          );
          await openSheet(tester);

          await pick(tester, 'Reviewer');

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
