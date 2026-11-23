import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_test.dart'
    show agentAvatar, inCard, openCard, openDesignPages, pick, ringOf;
import 'compaction_test.dart' show restOn;

// A chat's role, picked on its agent's card (picker.md, *The card has three
// rows*; L215; S133's chats.setRole): its first row lists the roles New
// chat offers, No role at their head and the chat's role marked; a pick
// gives the chat that role, which its agent takes as it relaunches at its
// next idle moment, the avatar's ring and tip saying it until then. Its
// menu holds no Role….

/// What the card's roles' row reads, while it shows: each role's words in
/// its order, ✓ after the one marked.
String roleRowOf(WidgetTester tester) {
  final row = tester.widget<Tabs<String?>>(
    inCard(
      find.descendant(
        of: find.byType(RoleRow),
        matching: find.byType(Tabs<String?>),
      ),
    ),
  );
  return [
    for (final value in row.values)
      value == row.chosen ? '${row.labelOf(value)} ✓' : row.labelOf(value),
  ].join(', ');
}

/// Your roles coordinator, implementer and reviewer.
const yourRoles = [
  Role(name: 'coordinator', agent: AgentKind.claude),
  Role(name: 'implementer', agent: AgentKind.claude),
  Role(name: 'reviewer', agent: AgentKind.codex),
];

void main() {
  group(
    "Given Design pages open at rest, herdr's coordinator, with your roles coordinator, implementer and reviewer, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..roleFiles = yourRoles,
      );

      testWidgets(
        'when its card opens, '
        'then its first row reads No role, Coordinator, Implementer and Reviewer, Coordinator marked.',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          expect(
            roleRowOf(tester),
            'No role, Coordinator ✓, Implementer, Reviewer',
          );
        },
      );

      testWidgets('when Reviewer is picked in its card, '
          'then the server is asked to give Design pages reviewer.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'Reviewer');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, 'reviewer')]);
      });

      testWidgets('when No role is picked in its card, '
          'then the server is asked to give Design pages no role.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'No role');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, null)]);
      });

      testWidgets(
        'when Reviewer is picked in its card and its agent relaunches in it, '
        'then its card names reviewer, and its first row marks Reviewer.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pick(tester, 'Reviewer');

          backend.relaunchInRole(PickerPage.designPages.id);
          await settle(tester);

          expect(
            (
              named: inCard(find.text('reviewer')).evaluate().length,
              row: roleRowOf(tester),
            ),
            (named: 1, row: 'No role, Coordinator, Implementer, Reviewer ✓'),
          );
        },
      );

      testWidgets('when its ⋯ opens, '
          'then its menu holds no Role….', (tester) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuOf(tester), isNot(contains('Role…')));
      });
    },
  );

  group(
    "Given Design pages at work, herdr's coordinator, with your roles coordinator, implementer and reviewer, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.working)
              ..roleFiles = yourRoles,
      );

      testWidgets('when Reviewer is picked in its card, '
          'then its first row marks Reviewer, and its avatar wears the ring.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'Reviewer');

        expect(
          (roleRowOf(tester), ringOf(tester)),
          ('No role, Coordinator, Implementer, Reviewer ✓', 1.0),
        );
      });

      testWidgets(
        'when Reviewer is picked in its card and the pointer rests on its avatar, '
        'then its tip says reviewer from its next turn, and coordinator until then.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pick(tester, 'Reviewer');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);

          await restOn(tester, agentAvatar);

          expect(
            find.text('reviewer from its next turn · coordinator until then'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Reviewer and high are picked in its card and the pointer rests on its avatar, '
        'then its tip says reviewer on Opus · high from its next turn, and coordinator on Opus · max until then.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pick(tester, 'Reviewer');
          await pick(tester, 'high');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);

          await restOn(tester, agentAvatar);

          expect(
            find.text(
              'reviewer · Opus · high from its next turn · '
              'coordinator · Opus · max until then',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Reviewer is picked in its card and its turn ends, its agent relaunching in it, '
        'then its avatar wears no ring.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pick(tester, 'Reviewer');

          backend.relaunchInRole(PickerPage.designPages.id);
          await settle(tester);

          expect(ringOf(tester), 0);
        },
      );

      testWidgets(
        'when Reviewer and after it Coordinator, its own, are picked in its card, '
        'then its avatar wears no ring.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pick(tester, 'Reviewer');

          await pick(tester, 'Coordinator');

          expect(ringOf(tester), 0);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open at rest in no role, with your roles coordinator, implementer and reviewer, on the desktop, '
    'when its card opens, '
    'then its first row marks No role.',
    (tester) async {
      final backend = PickerPage.backend(
        PickerPage.designPages.copyWith(role: null),
      )..roleFiles = yourRoles;
      await openDesignPages(tester, backend);

      await openCard(tester);

      expect(
        roleRowOf(tester),
        'No role ✓, Coordinator, Implementer, Reviewer',
      );
    },
  );
}
