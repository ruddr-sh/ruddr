import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'roles_screen_test.dart'
    show
        instructionsScreen,
        on,
        openNewChatsRoleIn,
        rolesScreen,
        templateScreen,
        yourReviewer;

// Captures of what Roles and teams and New team say of their files on the
// phone (A569), for the coordinator: what you typed full screen waiting as
// its file changed, a name taken, and a member whose role is gone.

/// Your reviewer's instructions, ending in [last].
String _endingIn(String last) => '${TemplatesPage.reviewerBody}\n\n$last';

/// Opens Roles and teams from a new chat's Role in pebble_sync, or in
/// [project], on the phone in [brightness].
Future<FakeBackend> showRoles(
  WidgetTester tester,
  Brightness brightness, {
  Project? project,
}) async {
  setSystemBrightness(tester, brightness);
  final backend = TemplatesPage.backend(
    bodies: {yourReviewer: TemplatesPage.reviewerBody},
  );
  await openNewChatsRoleIn(
    tester,
    backend,
    project: (project ?? Projects.pebbleSync).name,
  );
  await pickInRole(tester, 'Roles and teams…');
  return backend;
}

/// Types a line at the end of your reviewer's instructions full screen, as
/// an agent adds another there.
Future<void> changeBoth(WidgetTester tester, FakeBackend backend) async {
  await tester.tap(on(rolesScreen, find.text('reviewer')));
  await settle(tester);
  await tester.tap(on(templateScreen, find.text('Edit')));
  await settle(tester);
  await tester.enterText(
    on(instructionsScreen, find.byType(EditableText)),
    _endingIn('Say what is new.'),
  );
  backend.agentWritesRole(
    RoleFile(
      role: TemplatesPage.yours.firstWhere((role) => role.name == 'reviewer'),
      body: _endingIn('Cite the line.'),
    ),
  );
  await settle(tester);
}

/// Names a new role reviewer, which kestrel has.
Future<void> nameTaken(WidgetTester tester) async {
  await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
  await settle(tester);
  await tester.enterText(find.byType(NameField), 'reviewer');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await settle(tester);
}

/// Opens New team on your Dock crew, whose dock-tester's role has no file,
/// from a new chat in pebble_sync, on the phone in [brightness].
Future<void> showCrew(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = TemplatesPage.backend();
  backend.teamFiles.add(
    const TeamTemplate(
      name: 'dock-crew',
      coordinator: TeamAgent(role: 'coordinator'),
      members: [
        TeamAgent(role: 'implementer'),
        TeamAgent(name: 'dock-tester', role: 'dock-tester'),
      ],
      place: TemplatePlace.yours,
    ),
  );
  await openNewChatsRoleIn(tester, backend, project: Projects.pebbleSync.name);
  await pickInRole(tester, 'Dock crew');
}

void main() {
  testWidgets(
    "Given your reviewer's instructions open full screen on the phone, in the light theme, "
    'when you and an agent each add a line at their end and the window is captured, '
    'then the capture holds yours, why it waits under it, and Done waiting.',
    (tester) async {
      final backend = await showRoles(tester, Brightness.light);
      await changeBoth(tester, backend);

      await captureWindow(tester, 'phone-roles-file-changed.light');

      expect(
        unsavedIn(tester, instructionsScreen),
        startsWith('Its file changed'),
      );
    },
  );

  testWidgets(
    'Given Roles and teams open on the phone from a new chat in kestrel, in the light theme, '
    'when you name a new role reviewer, as its own is, and the window is captured, '
    'then the capture holds its field, and why it stays under it.',
    (tester) async {
      await showRoles(tester, Brightness.light, project: Projects.kestrel);
      await nameTaken(tester);

      await captureWindow(tester, 'phone-roles-name-taken.light');

      expect(
        on(rolesScreen, find.text('kestrel has a role by that name')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given your Dock crew, whose dock-tester's role has no file, in the light theme on the phone, "
    'when New team opens on it and the window is captured, '
    "then the capture holds dock-tester's row saying its role is gone.",
    (tester) async {
      await showCrew(tester, Brightness.light);

      await captureWindow(tester, 'phone-new-team-role-gone.light');

      expect(
        phoneTeamRowsOf(tester).last,
        "dock-tester · This role is gone. Choose another.",
      );
    },
  );

  testWidgets(
    "Given your reviewer's instructions open full screen on the phone, in the dark theme, "
    'when you and an agent each add a line at their end and the window is captured, '
    'then the capture holds yours, why it waits under it, and Done waiting.',
    (tester) async {
      final backend = await showRoles(tester, Brightness.dark);
      await changeBoth(tester, backend);

      await captureWindow(tester, 'phone-roles-file-changed.dark');

      expect(
        unsavedIn(tester, instructionsScreen),
        startsWith('Its file changed'),
      );
    },
  );

  testWidgets(
    'Given Roles and teams open on the phone from a new chat in kestrel, in the dark theme, '
    'when you name a new role reviewer, as its own is, and the window is captured, '
    'then the capture holds its field, and why it stays under it.',
    (tester) async {
      await showRoles(tester, Brightness.dark, project: Projects.kestrel);
      await nameTaken(tester);

      await captureWindow(tester, 'phone-roles-name-taken.dark');

      expect(
        on(rolesScreen, find.text('kestrel has a role by that name')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given your Dock crew, whose dock-tester's role has no file, in the dark theme on the phone, "
    'when New team opens on it and the window is captured, '
    "then the capture holds dock-tester's row saying its role is gone.",
    (tester) async {
      await showCrew(tester, Brightness.dark);

      await captureWindow(tester, 'phone-new-team-role-gone.dark');

      expect(
        phoneTeamRowsOf(tester).last,
        "dock-tester · This role is gone. Choose another.",
      );
    },
  );
}
