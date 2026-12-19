import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart' show RolesTeamsView;
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../support/app.dart' show deliver, drawingClock;
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/semantics.dart';
import 'agent_card_test.dart'
    show
        agentAvatar,
        inCard,
        openCard,
        openDesignPages,
        openRoles,
        pick,
        pickRole,
        ringOf,
        roleMenu,
        roleValue,
        roleValueOf,
        rolesOf;
import 'compaction_test.dart' show restOn;
import 'new_chat_roles_test.dart' show HeldRoles, fadedOf;

// A chat's role, picked on its agent's card (picker.md, *The card has four
// rows*; L215; A140; S133's chats.setRole): its Role row names the chat's
// role, or reads Add a role with none, and a click drops down the roles a
// chat can take, No role at their head and the chat's role checked, then
// Roles and teams…; a pick gives the chat that role, which its agent takes
// as it relaunches at its next idle moment, the avatar's ring and tip
// saying it until then. Its menu holds no Role…. The row stands first,
// from the start, its roles read or not, and its dropdown shows still bars
// where they will be until they come (A345).

/// Your roles coordinator, implementer and reviewer.
const yourRoles = [
  Role(name: 'coordinator', agent: AgentKind.claude),
  Role(name: 'implementer', agent: AgentKind.claude),
  Role(name: 'reviewer', agent: AgentKind.codex),
];

void main() {
  readsSemantics();

  group(
    "Given Design pages open at rest, kestrel's coordinator, with your roles coordinator, implementer and reviewer, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..roleFiles = yourRoles,
      );

      testWidgets('when its card opens, '
          'then its Role row reads Coordinator.', (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(roleValueOf(tester), 'Coordinator');
      });

      testWidgets(
        'when its card opens and its role is clicked, '
        'then the roles drop down, No role, Coordinator checked, Implementer and Reviewer, then Roles and teams….',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await openRoles(tester);

          expect(
            rolesOf(tester),
            'No role, Coordinator ✓, Implementer, Reviewer, Roles and teams…',
          );
        },
      );

      testWidgets(
        'when Reviewer is picked from its roles, '
        'then the roles fold away, and the card stays open with Reviewer in its Role row.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await pickRole(tester, 'Reviewer');

          expect(
            (
              menu: roleMenu.evaluate().length,
              card: find.byType(AgentCard).evaluate().length,
              role: roleValueOf(tester),
            ),
            (menu: 0, card: 1, role: 'Reviewer'),
          );
        },
      );

      testWidgets('when Roles and teams… is clicked in its roles, '
          'then Roles and teams opens in the chat area.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await openRoles(tester);

        await tester.tap(
          find.descendant(
            of: roleMenu,
            matching: find.text('Roles and teams…'),
          ),
        );
        await settle(tester);

        expect(find.byType(RolesTeamsView), findsOneWidget);
      });

      testWidgets('when Reviewer is picked from its roles, '
          'then the server is asked to give Design pages reviewer.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pickRole(tester, 'Reviewer');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, 'reviewer')]);
      });

      testWidgets('when No role is picked from its roles, '
          'then the server is asked to give Design pages no role.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pickRole(tester, 'No role');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, null)]);
      });

      testWidgets(
        'when Reviewer is picked from its roles and its agent relaunches in it, '
        'then its card names reviewer, and its Role row reads Reviewer.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pickRole(tester, 'Reviewer');

          backend.relaunchInRole(PickerPage.designPages.id);
          await settle(tester);

          expect(
            (
              named: inCard(find.text('reviewer')).evaluate().length,
              row: roleValueOf(tester),
            ),
            (named: 1, row: 'Reviewer'),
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
    "Given Design pages at work, kestrel's coordinator, with your roles coordinator, implementer and reviewer, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.working)
              ..roleFiles = yourRoles,
      );

      testWidgets('when Reviewer is picked from its roles, '
          'then its Role row reads Reviewer, and its avatar wears the ring.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pickRole(tester, 'Reviewer');

        expect((roleValueOf(tester), ringOf(tester)), ('Reviewer', 1.0));
      });

      testWidgets(
        'when Reviewer is picked from its roles and the pointer rests on its avatar, '
        'then its tip says reviewer from its next turn, and coordinator until then.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pickRole(tester, 'Reviewer');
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
        'when Reviewer and high are picked on its card and the pointer rests on its avatar, '
        'then its tip says reviewer on Opus · high from its next turn, and coordinator on Opus · max until then.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pickRole(tester, 'Reviewer');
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
        'when Reviewer is picked from its roles and its turn ends, its agent relaunching in it, '
        'then its avatar wears no ring.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pickRole(tester, 'Reviewer');

          backend.relaunchInRole(PickerPage.designPages.id);
          await settle(tester);

          expect(ringOf(tester), 0);
        },
      );

      testWidgets(
        'when Reviewer and after it Coordinator, its own, are picked from its roles, '
        'then its avatar wears no ring.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await pickRole(tester, 'Reviewer');

          await pickRole(tester, 'Coordinator');

          expect(ringOf(tester), 0);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open at rest in no role, with your roles coordinator, implementer and reviewer, on the desktop, '
    'when its card opens, '
    'then its Role row reads Add a role.',
    (tester) async {
      final backend = PickerPage.backend(
        PickerPage.designPages.copyWith(role: null),
      )..roleFiles = yourRoles;
      await openDesignPages(tester, backend);

      await openCard(tester);

      expect(roleValueOf(tester), 'Add a role');
    },
  );

  testWidgets(
    'Given Design pages open at rest in no role, with your roles coordinator, implementer and reviewer, on the desktop, '
    'when its card opens and Add a role is clicked, '
    'then the roles drop down, No role checked.',
    (tester) async {
      final backend = PickerPage.backend(
        PickerPage.designPages.copyWith(role: null),
      )..roleFiles = yourRoles;
      await openDesignPages(tester, backend);
      await openCard(tester);

      await openRoles(tester);

      expect(
        rolesOf(tester),
        'No role ✓, Coordinator, Implementer, Reviewer, Roles and teams…',
      );
    },
  );

  group(
    "Given Design pages open at rest, kestrel's coordinator, with your roles coordinator, implementer and reviewer yet to come, on the desktop,",
    () {
      late HeldRoles backend;

      setUp(
        () => backend = HeldRoles(
          chats: [PickerPage.designPages, ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          roleFiles: yourRoles,
          clock: drawingClock(PickerPage.now),
        ),
      );

      testWidgets('when its card opens, '
          'then its Role row reads Coordinator, above its Agent row.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(
          (
            role: roleValueOf(tester),
            above:
                tester.getRect(inCard(find.text('Role'))).bottom <
                tester.getRect(inCard(find.text('Agent'))).top,
          ),
          (role: 'Coordinator', above: true),
        );
      });

      testWidgets('when its card opens and the roles come, '
          'then its Agent, Model and Effort rows stand where they stood.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        List<double> tops() => [
          for (final label in ['Agent', 'Model', 'Effort'])
            tester.getRect(inCard(find.text(label))).top,
        ];
        final before = tops();

        backend.letThrough();
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(tops(), before);
      });

      testWidgets(
        'when its card opens and its role is clicked, '
        'then the roles drop down at once, in the frame the click shows, No role, then still bars where the roles will be, then Roles and teams….',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await tester.tap(roleValue);
          await tester.pump();

          final bars = find.descendant(
            of: roleMenu,
            matching: find.byType(StillBars),
          );
          expect(
            (
              items: rolesOf(tester),
              between:
                  tester.getRect(find.text('No role')).bottom <=
                      tester.getRect(bars).top &&
                  tester.getRect(bars).bottom <=
                      tester.getRect(find.text('Roles and teams…')).top,
            ),
            (items: 'No role, Roles and teams…', between: true),
          );
        },
      );

      testWidgets(
        'when its roles are dropped down and they come, '
        "then within motion.md's limit they stand in the bars' place, No role, Coordinator checked, Implementer and Reviewer, then Roles and teams….",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          final moved = await settle(tester);

          expect(
            (
              within: moved <= motionLimit,
              items: rolesOf(tester),
              bars: find
                  .descendant(of: roleMenu, matching: find.byType(StillBars))
                  .evaluate()
                  .length,
            ),
            (
              within: true,
              items:
                  'No role, Coordinator ✓, Implementer, Reviewer, Roles and teams…',
              bars: 0,
            ),
          );
        },
      );

      testWidgets(
        'when its roles are dropped down and they come, '
        'then Implementer fades in as it opens, part of the way through at mid-motion (loading.md, *Motion*).',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            fadedOf(
              tester,
              find.descendant(of: roleMenu, matching: find.text('Implementer')),
            ),
            inExclusiveRange(0, 1),
          );
        },
      );
    },
  );
}
