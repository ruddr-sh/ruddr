import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/chat_role_test.dart'
    show menuToastSays, openRoleMenu, pickRole, roleMenu, roleMenuOf;
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';

// Role… on the phone (A119): the chat's ⋮ holds it after Rename, as the
// desktop's ⋯ does, and it opens a sheet of its own, Role over the chat's
// name, with the roles New chat offers; a tap gives the chat that role, as
// the toast says.

void main() {
  group(
    "Given Design pages open at rest on the phone, herdr's coordinator, with your roles coordinator, implementer and reviewer,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..roleFiles = const [
                Role(name: 'coordinator', agent: AgentKind.claude),
                Role(name: 'implementer', agent: AgentKind.claude),
                Role(name: 'reviewer', agent: AgentKind.codex),
              ],
      );

      testWidgets('when its ⋮ is tapped, '
          'then Role… stands after Rename.', (tester) async {
        await showAgentsPageOnPhone(
          tester,
          backend,
          chat: PickerPage.designPages.id,
        );

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuOf(tester), contains('Rename, Role…, Start fresh'));
      });

      testWidgets(
        'when Role… is tapped in its ⋮, '
        'then a sheet titled Role over Design pages reads No role and a line over Coordinator, marked, Implementer and Reviewer.',
        (tester) async {
          await showAgentsPageOnPhone(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );

          await openRoleMenu(tester);

          expect(
            (
              sheet: Popover.inSheet(tester.element(roleMenu)),
              title: [
                for (final text in tester.widgetList<Text>(
                  find.descendant(
                    of: find.byType(SheetTitle),
                    matching: find.byType(Text),
                  ),
                ))
                  text.data,
              ].join(' / '),
              items: roleMenuOf(tester),
            ),
            (
              sheet: true,
              title: 'Role / Design pages',
              items: 'No role, —, Coordinator ✓, Implementer, Reviewer',
            ),
          );
        },
      );

      testWidgets("when Reviewer is tapped in Role's sheet, "
          'then the server is asked to give Design pages reviewer.', (
        tester,
      ) async {
        await showAgentsPageOnPhone(
          tester,
          backend,
          chat: PickerPage.designPages.id,
        );
        await openRoleMenu(tester);

        await pickRole(tester, 'Reviewer');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, 'reviewer')]);
      });

      testWidgets(
        "when Reviewer is tapped in Role's sheet, "
        'then a toast says Design pages takes Reviewer at its next idle moment, its sheet gone.',
        (tester) async {
          await showAgentsPageOnPhone(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );
          await openRoleMenu(tester);

          await pickRole(tester, 'Reviewer');

          expect(
            (
              says: menuToastSays(tester).join(' / '),
              sheet: roleMenu.evaluate().length,
            ),
            (
              says:
                  'Design pages takes Reviewer / At its next idle moment, on its own session.',
              sheet: 0,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest on the phone, herdr's coordinator, with your role reviewer, under reduced motion, "
    'when Role… is tapped in its ⋮, '
    "then the next frame shows Role's sheet.",
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPageOnPhone(
        tester,
        PickerPage.backend(PickerPage.designPages)
          ..roleFiles = const [Role(name: 'reviewer', agent: AgentKind.codex)],
        chat: PickerPage.designPages.id,
      );
      await tester.tap(headerMenu);
      await settle(tester);

      await tester.tap(menuItem('Role…'));
      await tester.pump();

      expect(roleMenu, findsOneWidget);
    },
  );
}
