import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../phone/project_away_test.dart' show showHomeProjects;
import '../phone/project_rename_test.dart' show screenMore;
import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart'
    show rightClick, showAgentsPage, showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/projects_away.dart';
import '../support/system.dart';
import 'project_away_test.dart' show choose, showEveryProject;
import 'projects_rail_test.dart' show footRow;

// Captures of a project you're done with, and of one whose folder is gone
// (agents.md; design page 133's `#proj` and `#moved`; A631), for the
// coordinator, on both devices.

void main() {
  testWidgets(
    "Given field_notebook's menu open from its row, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showEveryProject(
        tester,
        ProjectsAway.inUse(),
        project: Projects.fieldNotebook.id,
      );
      await rightClick(tester, footRow('field_notebook'));
      await settle(tester);

      final size = await captureWindow(tester, 'project-away.menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Delete's question of field_notebook, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showEveryProject(
      tester,
      ProjectsAway.inUse(),
      project: Projects.fieldNotebook.id,
    );
    await choose(tester, 'Delete…');

    final size = await captureWindow(tester, 'project-away.delete.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given field_notebook archived, open from under Archived, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showEveryProject(tester, ProjectsAway.archived());
      await tapAndSettle(tester, projectsArchivedFoot);
      await tapAndSettle(tester, footRow('field_notebook'));

      final size = await captureWindow(tester, 'project-away.archived.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given field_notebook gone, the same repository found, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        ProjectsAway.moved(
          const FolderGone(foundAt: '/home/you/Books/field_notebook'),
        ),
      );
      await showProject(tester, Projects.fieldNotebook.id);

      final size = await captureWindow(tester, 'project-gone.found.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given field_notebook gone, none found, a part of a folder typed in its card, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(tester, ProjectsAway.moved(const FolderGone()));
      await showProject(tester, Projects.fieldNotebook.id);
      await typeWhere(tester, '~/Books/fie');

      final size = await captureWindow(tester, 'project-gone.field.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's menu open from its row on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeProjects(tester, ProjectsAway.inUse());
      await tester.longPress(footRow('field_notebook'));
      await settle(tester);

      final size = await captureWindow(tester, 'project-away.phone.menu.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Delete's question of field_notebook on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPageOnPhone(tester, ProjectsAway.inUse());
      await showProject(tester, Projects.fieldNotebook.id);
      await tapAndSettle(tester, screenMore);
      await chooseInProjectMenu(tester, 'Delete…');

      final size = await captureWindow(
        tester,
        'project-away.phone.delete.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Archived open at the foot of Projects on the phone, field_notebook under it, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeProjects(tester, ProjectsAway.archived());
      await tapAndSettle(tester, projectsArchivedFoot);

      final size = await captureWindow(
        tester,
        'project-away.phone.archived.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given field_notebook archived on the phone, its Overview open, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPageOnPhone(tester, ProjectsAway.archived());
      await showProject(tester, Projects.fieldNotebook.id);

      final size = await captureWindow(
        tester,
        'project-away.phone.reopen.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given field_notebook gone on the phone, the same repository found, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPageOnPhone(
        tester,
        ProjectsAway.moved(
          const FolderGone(foundAt: '/home/you/Books/field_notebook'),
        ),
      );
      await showProject(tester, Projects.fieldNotebook.id);

      final size = await captureWindow(
        tester,
        'project-gone.phone.found.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given field_notebook gone on the phone, none found, a folder that is there typed, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPageOnPhone(
        tester,
        ProjectsAway.moved(const FolderGone()),
      );
      await showProject(tester, Projects.fieldNotebook.id);
      await typeWhere(tester, '~/Books/field_notebook');

      final size = await captureWindow(tester, 'project-gone.phone.field.dark');

      expect(size, phoneDrawing);
    },
  );
}
