import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'roles_view_test.dart' show instructions;

// Captures of what Roles and teams and New team say of their files on the
// desktop (A569), for the coordinator: what you wrote waiting as its file
// changed, or went, under a role's instructions and a team's rows, a name
// taken, and a member whose role is gone.

/// kestrel's reviewer's instructions, their last line changed to [last].
String _endingIn(String last) => '${TemplatesPage.reviewerBody}\n\n$last';

/// Opens Roles and teams on [backend] from Design pages, in [brightness].
Future<void> showRoles(
  WidgetTester tester,
  FakeBackend backend,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
  await openRolesAndTeams(tester);
}

/// Adds a line at the end of kestrel's reviewer's instructions, as an agent
/// adds another there.
Future<void> changeBoth(WidgetTester tester, FakeBackend backend) async {
  await tester.enterText(instructions, _endingIn('Say what is new.'));
  backend.agentWritesRole(
    RoleFile(role: TemplatesPage.reviewer, body: _endingIn('Cite the line.')),
    project: Projects.kestrel.id,
  );
  await settle(tester);
}

/// Leaves Build team's server-reviewer out as an agent gives it max.
Future<void> changeTeam(WidgetTester tester, FakeBackend backend) async {
  final build = backend.projectTeams[Projects.kestrel.id]!.single;
  await tester.tap(listRowSaying('Build team'));
  await settle(tester);
  final saving = Completer<void>();
  backend.teamSavesWait.add(saving.future);
  await tester.tap(iconButtonSaying('Leave server-reviewer out'));
  await tester.pump();
  backend.agentWritesTeam(
    build.copyWith(
      members: [
        for (final member in build.members)
          member.name == 'server-reviewer'
              ? member.copyWith(effort: 'max')
              : member,
      ],
    ),
    project: Projects.kestrel.id,
  );
  saving.complete();
  await settle(tester);
}

/// Writes in kestrel's reviewer as an agent deletes its file.
Future<void> writeInGone(WidgetTester tester, FakeBackend backend) async {
  await tester.enterText(instructions, _endingIn('Say what is new.'));
  backend.agentDeletesRole(
    'reviewer',
    TemplatePlace.project,
    project: Projects.kestrel.id,
  );
  await settle(tester);
}

/// Names a new role reviewer, which kestrel has.
Future<void> nameTaken(WidgetTester tester) async {
  await tester.tap(iconButtonSaying('New role'));
  await settle(tester);
  await tester.enterText(find.byType(NameField), 'reviewer');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await settle(tester);
}

/// Opens New team on kestrel's Harbour crew, whose dock-tester's role has no
/// file, in [brightness].
Future<void> showCrew(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showAgentsPage(
    tester,
    TemplatesPage.backend(
      kestrelTeams: const [
        TeamTemplate(
          name: 'harbour-crew',
          coordinator: TeamAgent(role: 'coordinator'),
          members: [
            TeamAgent(role: 'implementer'),
            TeamAgent(name: 'dock-tester', role: 'dock-tester'),
          ],
          place: TemplatePlace.project,
        ),
      ],
    ),
    chat: ChatState.designPages.id,
  );
  await openNewTeam(tester, 'Harbour crew');
}

void main() {
  testWidgets(
    "Given kestrel's reviewer open in Roles and teams on the desktop, in the light theme, "
    'when you and an agent each add a line at the end of its instructions and the window is captured, '
    'then the capture holds yours in its box, and why it waits under it.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.light);

      await changeBoth(tester, backend);

      await captureWindow(tester, 'roles-file-changed.light');

      expect(unsavedIn(tester, rolesView), startsWith('Its file changed'));
    },
  );

  testWidgets(
    "Given kestrel's reviewer open in Roles and teams on the desktop, in the light theme, "
    'when you write in its instructions, an agent deletes its file and the window is captured, '
    "then the capture holds yours in its box, and that the role's file is missing under it.",
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.light);

      await writeInGone(tester, backend);

      await captureWindow(tester, 'roles-file-gone.light');

      expect(
        unsavedIn(tester, rolesView),
        startsWith("The role's file is missing"),
      );
    },
  );

  testWidgets(
    "Given Roles and teams open on the desktop, in the light theme, "
    'when you leave a member of Build team out, an agent changes it and the window is captured, '
    'then the capture holds the rows as you have them, and why they wait under them.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.light);

      await changeTeam(tester, backend);

      await captureWindow(tester, 'roles-team-changed.light');

      expect(unsavedIn(tester, rolesView), startsWith('Its file changed'));
    },
  );

  testWidgets(
    "Given Roles and teams open on the desktop, in the light theme, "
    'when you name a new role reviewer, as kestrel\'s own is, and the window is captured, '
    'then the capture holds its field, and why it stays under it.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.light);

      await nameTaken(tester);

      await captureWindow(tester, 'roles-name-taken.light');

      expect(listRowSaying('kestrel has a role by that name'), findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel's Harbour crew, whose dock-tester's role has no file, in the light theme on the desktop, "
    'when New team opens on it and the window is captured, '
    "then the capture holds dock-tester's row saying its role is gone.",
    (tester) async {
      await showCrew(tester, Brightness.light);

      await captureWindow(tester, 'new-team-role-gone.light');

      expect(
        inTeamSheet(find.text('This role is gone. Choose another.')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given kestrel's reviewer open in Roles and teams on the desktop, in the dark theme, "
    'when you and an agent each add a line at the end of its instructions and the window is captured, '
    'then the capture holds yours in its box, and why it waits under it.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.dark);

      await changeBoth(tester, backend);

      await captureWindow(tester, 'roles-file-changed.dark');

      expect(unsavedIn(tester, rolesView), startsWith('Its file changed'));
    },
  );

  testWidgets(
    "Given kestrel's reviewer open in Roles and teams on the desktop, in the dark theme, "
    'when you write in its instructions, an agent deletes its file and the window is captured, '
    "then the capture holds yours in its box, and that the role's file is missing under it.",
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.dark);

      await writeInGone(tester, backend);

      await captureWindow(tester, 'roles-file-gone.dark');

      expect(
        unsavedIn(tester, rolesView),
        startsWith("The role's file is missing"),
      );
    },
  );

  testWidgets(
    "Given Roles and teams open on the desktop, in the dark theme, "
    'when you leave a member of Build team out, an agent changes it and the window is captured, '
    'then the capture holds the rows as you have them, and why they wait under them.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.dark);

      await changeTeam(tester, backend);

      await captureWindow(tester, 'roles-team-changed.dark');

      expect(unsavedIn(tester, rolesView), startsWith('Its file changed'));
    },
  );

  testWidgets(
    "Given Roles and teams open on the desktop, in the dark theme, "
    'when you name a new role reviewer, as kestrel\'s own is, and the window is captured, '
    'then the capture holds its field, and why it stays under it.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await showRoles(tester, backend, Brightness.dark);

      await nameTaken(tester);

      await captureWindow(tester, 'roles-name-taken.dark');

      expect(listRowSaying('kestrel has a role by that name'), findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel's Harbour crew, whose dock-tester's role has no file, in the dark theme on the desktop, "
    'when New team opens on it and the window is captured, '
    "then the capture holds dock-tester's row saying its role is gone.",
    (tester) async {
      await showCrew(tester, Brightness.dark);

      await captureWindow(tester, 'new-team-role-gone.dark');

      expect(
        inTeamSheet(find.text('This role is gone. Choose another.')),
        findsOneWidget,
      );
    },
  );
}
