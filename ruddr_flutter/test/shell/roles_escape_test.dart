import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnCard;
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/goals.dart' show aimChip;
import '../support/motion.dart';
import '../support/templates.dart';
import 'agent_card_test.dart'
    show openCard, openRoles, pickRole, roleMenu, roleValueOf;
import 'new_chat_goal_test.dart' show clickSetAGoal;
import 'roles_view_test.dart' show instructions;

// Escape leaves Roles and teams on the desktop for what you had open as you
// opened it (A569; navigation.md, *‹ goes up one level*), with nothing half
// written lost.

/// Presses Escape, and lets what it brings back come.
Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// Picks Roles and teams… in the roles open on the card that shows.
Future<void> _pickRolesAndTeams(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: roleMenu, matching: find.text('Roles and teams…')),
  );
  await settle(tester);
}

void main() {
  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when Roles and teams is opened from Design pages' card and Escape is pressed, "
        'then Design pages shows again.',
        (tester) async {
          await show(tester);
          await openCard(tester);
          await openRoles(tester);
          await _pickRolesAndTeams(tester);

          await _escape(tester);

          expect(
            (chat: openChatOf(tester), roles: rolesView.evaluate().length),
            (chat: ChatState.designPages.id, roles: 0),
          );
        },
      );

      testWidgets(
        'when a new chat is given Navigator, Roles and teams opened from its Role and Escape pressed, '
        'then the new chat shows again, in Navigator still.',
        (tester) async {
          await show(tester);
          await tapPlus(tester);
          await settle(tester);
          await pickRole(tester, 'Navigator');
          await openRolesAndTeams(tester);

          await _escape(tester);

          expect(
            (role: roleValueOf(tester), roles: rolesView.evaluate().length),
            (role: 'Navigator', roles: 0),
          );
        },
      );

      testWidgets(
        "when a goal is set by a new chat's ◎, nothing written, Roles and teams opened from its Role and Escape pressed, "
        'then the new chat shows again, its goal set still.',
        (tester) async {
          await show(tester);
          await tapPlus(tester);
          await settle(tester);
          await clickSetAGoal(tester);
          await openRolesAndTeams(tester);

          await _escape(tester);

          expect(
            (
              goal: aimChip('Goal').evaluate().length,
              roles: rolesView.evaluate().length,
            ),
            (goal: 1, roles: 0),
          );
        },
      );

      testWidgets(
        'when "Read the brief." is written in a new chat, Roles and teams opened from its Role and Escape pressed, '
        'then the new chat shows again, its words in its box.',
        (tester) async {
          await show(tester);
          await tapPlus(tester);
          await settle(tester);
          await tester.enterText(composerField, 'Read the brief.');
          await openRolesAndTeams(tester);

          await _escape(tester);

          expect(
            (
              box: tester.widget<EditableText>(composerField).controller.text,
              roles: rolesView.evaluate().length,
            ),
            (box: 'Read the brief.', roles: 0),
          );
        },
      );

      testWidgets(
        "when \"Be brief.\" is written in kestrel's reviewer's instructions and Escape pressed twice at once, "
        "then its file holds it, and the new chat it was opened from shows.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.enterText(instructions, 'Be brief.');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await _escape(tester);

          expect(
            (
              file: backend.rolesSaved.single.$1.body,
              newChat: newChatCard.evaluate().length,
              roles: rolesView.evaluate().length,
            ),
            (file: 'Be brief.', newChat: 1, roles: 0),
          );
        },
      );

      testWidgets(
        "when kestrel's reviewer's instructions have the keys and Escape is pressed, "
        'then they let go of the keys, and Roles and teams stays.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(instructions);
          await tester.pump();

          await _escape(tester);

          expect(
            (
              typing: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: instructions,
                      matching: find.byType(EditableText),
                    ),
                  )
                  .focusNode
                  .hasFocus,
              roles: rolesView.evaluate().length,
            ),
            (typing: false, roles: 1),
          );
        },
      );

      testWidgets('when a new role is being named and Escape is pressed, '
          "then its field goes, and Roles and teams stays.", (tester) async {
        await show(tester);
        await openRolesAndTeams(tester);
        await tester.tap(iconButtonSaying('New role'));
        await settle(tester);

        await _escape(tester);

        expect(
          (
            field: find.byType(NameField).evaluate().length,
            roles: rolesView.evaluate().length,
          ),
          (field: 0, roles: 1),
        );
      });

      testWidgets(
        "when the card of what kestrel's reviewer runs on is open and Escape is pressed, "
        'then the card goes, and Roles and teams stays.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(inRolesView(find.text('Codex · astra · xhigh')));
          await settle(tester);

          await _escape(tester);

          expect(
            (
              card: find.byType(RunsOnCard).evaluate().length,
              roles: rolesView.evaluate().length,
            ),
            (card: 0, roles: 1),
          );
        },
      );
    },
  );
}
