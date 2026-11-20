import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/menu_toast.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'agent_card_test.dart' show inCard, openCard;

// Role… in a chat's menu (A119; S133's chats.setRole): it opens the roles
// New chat offers, No role at their head and the chat's role marked; a pick
// gives the chat that role, which its agent takes as it relaunches at its
// next idle moment, as the menu's toast says, its card naming it from then.

/// Role…'s menu, while it shows.
Finder get roleMenu => find.byType(ChatRoleMenu);

/// What Role…'s menu holds, in its order: each item's words, ✓ after the
/// marked one, and `—` for a line between them.
String roleMenuOf(WidgetTester tester) => [
  for (final widget in tester.widgetList<Widget>(
    find.descendant(
      of: roleMenu,
      matching: find.byWidgetPredicate(
        (widget) => widget is MenuItem || widget is MenuDivider,
      ),
    ),
  ))
    switch (widget) {
      MenuItem(:final label, chosen: true) => '$label ✓',
      MenuItem(:final label) => label,
      _ => '—',
    },
].join(', ');

/// The menu's toast, while it shows.
Finder get menuToast => find.descendant(
  of: find.byType(MenuToastLayer),
  matching: find.byType(ToastBody),
);

/// What the menu's toast says: its head, then the line under it, if any.
List<String?> menuToastSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: menuToast, matching: find.byType(Text)),
  ))
    text.data,
];

/// Opens the open chat's ⋯, chooses Role… and lets its menu grow.
Future<void> openRoleMenu(WidgetTester tester) =>
    chooseInChatMenu(tester, 'Role…');

/// Clicks [label] in Role…'s menu, and lets the server's answer and the
/// toast come.
Future<void> pickRole(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: roleMenu, matching: find.text(label)));
  await settle(tester);
}

void main() {
  group(
    "Given Design pages open at rest, herdr's coordinator, with your roles coordinator, implementer and reviewer, on the desktop,",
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

      testWidgets('when its ⋯ opens, '
          'then Role… stands after Rename.', (tester) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuOf(tester), contains('Rename, Role…, Start fresh'));
      });

      testWidgets(
        'when Role… is chosen in its ⋯, '
        'then its menu reads No role and a line over Coordinator, marked, Implementer and Reviewer.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );

          await openRoleMenu(tester);

          expect(
            roleMenuOf(tester),
            'No role, —, Coordinator ✓, Implementer, Reviewer',
          );
        },
      );

      testWidgets(
        'when Role… is chosen in its ⋯, '
        "then Role…'s menu stands where the chat's menu stood, its end and its top on that one's.",
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );

          await tester.tap(headerMenu);
          await settle(tester);
          final menu = tester.getRect(chatMenu);
          await tester.tap(menuItem('Role…'));
          await settle(tester);
          final roles = tester.getRect(roleMenu);

          expect(
            (end: roles.right, top: roles.top),
            (end: menu.right, top: menu.top),
          );
        },
      );

      testWidgets(
        "when its row is right-clicked in the rail and Role… chosen, "
        "then Role…'s menu stands where the chat's menu stood, at the pointer.",
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );

          await rightClick(tester, railRowOf('Design pages'));
          await settle(tester);
          final menu = tester.getRect(chatMenu);
          await tester.tap(menuItem('Role…'));
          await settle(tester);
          final roles = tester.getRect(roleMenu);

          expect(roles.topLeft, menu.topLeft);
        },
      );

      testWidgets("when Reviewer is picked in Role…'s menu, "
          'then the server is asked to give Design pages reviewer.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);
        await openRoleMenu(tester);

        await pickRole(tester, 'Reviewer');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, 'reviewer')]);
      });

      testWidgets(
        "when Reviewer is picked in Role…'s menu, "
        'then a toast says Design pages takes Reviewer at its next idle moment.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );
          await openRoleMenu(tester);

          await pickRole(tester, 'Reviewer');

          expect(menuToastSays(tester), [
            'Design pages takes Reviewer',
            'At its next idle moment, on its own session.',
          ]);
        },
      );

      testWidgets(
        "when Reviewer is picked in Role…'s menu and its card opened before its agent relaunches, "
        'then the card still names coordinator.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );
          await openRoleMenu(tester);

          await pickRole(tester, 'Reviewer');
          await openCard(tester);

          expect(
            (
              coordinator: inCard(find.text('coordinator')).evaluate().length,
              reviewer: inCard(find.text('reviewer')).evaluate().length,
            ),
            (coordinator: 1, reviewer: 0),
          );
        },
      );

      testWidgets(
        "when Reviewer is picked in Role…'s menu and its agent relaunches, "
        'then its card names reviewer.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );
          await openRoleMenu(tester);

          await pickRole(tester, 'Reviewer');
          backend.relaunchInRole(PickerPage.designPages.id);
          await settle(tester);
          await openCard(tester);

          expect(
            (
              coordinator: inCard(find.text('coordinator')).evaluate().length,
              reviewer: inCard(find.text('reviewer')).evaluate().length,
            ),
            (coordinator: 0, reviewer: 1),
          );
        },
      );

      testWidgets("when No role is picked in Role…'s menu, "
          'then the server is asked to give Design pages no role.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);
        await openRoleMenu(tester);

        await pickRole(tester, 'No role');

        expect(backend.rolesGiven, [(PickerPage.designPages.id, null)]);
      });

      testWidgets(
        "when No role is picked in Role…'s menu, "
        'then a toast says Design pages takes no role at its next idle moment.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: PickerPage.designPages.id,
          );
          await openRoleMenu(tester);

          await pickRole(tester, 'No role');

          expect(menuToastSays(tester), [
            'Design pages takes no role',
            'At its next idle moment, on its own session.',
          ]);
        },
      );

      testWidgets("when Coordinator, its own, is picked in Role…'s menu, "
          'then a toast says Design pages stays in Coordinator, alone.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);
        await openRoleMenu(tester);

        await pickRole(tester, 'Coordinator');

        expect(menuToastSays(tester), ['Design pages stays in Coordinator']);
      });
    },
  );

  testWidgets(
    "Given Review S73 open, herdr's, in no role, with your roles coordinator, implementer and reviewer, "
    'when Role… is chosen in its ⋯, '
    'then its menu marks No role, over Coordinator, Implementer and Reviewer.',
    (tester) async {
      await showAgentsPage(
        tester,
        PickerPage.backend(PickerPage.designPages)
          ..roleFiles = const [
            Role(name: 'coordinator', agent: AgentKind.claude),
            Role(name: 'implementer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
        chat: const ChatId(12),
      );

      await openRoleMenu(tester);

      expect(
        roleMenuOf(tester),
        'No role ✓, —, Coordinator, Implementer, Reviewer',
      );
    },
  );

  testWidgets(
    "Given Design pages open, herdr's coordinator, paused, with your role reviewer, "
    "when Reviewer is picked in Role…'s menu, "
    'then a toast says Design pages takes Reviewer as it resumes.',
    (tester) async {
      await showAgentsPage(
        tester,
        PickerPage.backend(
          PickerPage.designPages.copyWith(pausedAt: PickerPage.now),
        )..roleFiles = const [Role(name: 'reviewer', agent: AgentKind.codex)],
        chat: PickerPage.designPages.id,
      );
      await openRoleMenu(tester);

      await pickRole(tester, 'Reviewer');

      expect(menuToastSays(tester), [
        'Design pages takes Reviewer',
        'As it resumes, on its own session.',
      ]);
    },
  );

  testWidgets(
    "Given Design pages open, herdr's coordinator, with your role reviewer, the server refusing its role: chat 3 has ended, "
    "when Reviewer is picked in Role…'s menu, "
    "then a toast says Design pages keeps its role, in the server's words.",
    (tester) async {
      await showAgentsPage(
        tester,
        PickerPage.backend(PickerPage.designPages)
          ..roleFiles = const [Role(name: 'reviewer', agent: AgentKind.codex)]
          ..roleRefusals.add('chat 3 has ended'),
        chat: PickerPage.designPages.id,
      );
      await openRoleMenu(tester);

      await pickRole(tester, 'Reviewer');

      expect(menuToastSays(tester), [
        'Design pages keeps its role',
        'chat 3 has ended',
      ]);
    },
  );

  testWidgets(
    "Given Design pages open at rest, herdr's coordinator, with your role reviewer, under reduced motion, "
    'when Role… is chosen in its ⋯, '
    "then the next frame shows Role…'s menu.",
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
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

  group(
    "Given Role…'s menu open over Design pages, herdr's coordinator, with your role reviewer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PickerPage.backend(PickerPage.designPages)
          ..roleFiles = const [Role(name: 'reviewer', agent: AgentKind.codex)],
      );

      testWidgets("when only Design pages' latest message changes, "
          "then Role…'s menu isn't built again.", (tester) async {
        await showAgentsPage(tester, backend, chat: PickerPage.designPages.id);
        await openRoleMenu(tester);
        var builds = 0;
        final before = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (element, builtOnce) {
          before?.call(element, builtOnce);
          if (element.widget is ChatRoleMenu) builds++;
        };
        addTearDown(() => debugOnRebuildDirtyWidget = before);

        backend.chats = [
          for (final chat in backend.chats)
            chat.id == PickerPage.designPages.id
                ? chat.copyWith(latest: 'The next file is ready.')
                : chat,
        ];
        await settle(tester);

        expect(builds, 0);
      });
    },
  );
}
