import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import 'shell_test.dart' show openNewChatsRoles;

// Captures of design page 63's A team, From a new chat's Role
// (navigation.md, *One + per page*; A234): a new chat in kestrel, its card's
// Role open, the roles, then kestrel's Build team and your Small team, each
// with how many agents it starts, then Roles and teams… at its foot.

/// The shell's chats, with its roles, kestrel's Build team and your Small
/// team, as page 63 draws them.
FakeBackend withTeams() => FakeBackend(
  chats: ChatState.chats,
  roleFiles: ChatState.roles,
  teamFiles: [TemplatesPage.smallTeam.copyWith(place: TemplatePlace.yours)],
  projectTeams: {
    Projects.kestrel.id: [
      TemplatesPage.buildTeam.copyWith(place: TemplatePlace.project),
    ],
  },
);

void main() {
  testWidgets(
    "Given a new chat from Design pages in kestrel, with the shell's roles, kestrel's Build team and your Small team, in the light theme, "
    'when its Role opens on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: withTeams(),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );

      await openNewChatsRoles(tester, from: ChatState.designPages.id);

      expect(
        await captureWindow(tester, 'plus-role-teams.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a new chat from Design pages in kestrel, with the shell's roles, kestrel's Build team and your Small team, in the dark theme, "
    'when its Role opens on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: withTeams(),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );

      await openNewChatsRoles(tester, from: ChatState.designPages.id);

      expect(
        await captureWindow(tester, 'plus-role-teams.dark'),
        desktopDrawing,
      );
    },
  );
}
