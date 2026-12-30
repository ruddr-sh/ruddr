import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../shell/projects_rail_test.dart' show footNames, footRow, viewLink;
import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/projects_away.dart';
import '../support/templates.dart' show buttonSaying;
import 'project_rename_test.dart' show screenMore;
import 'projects_test.dart' show homeChats, tapAndSettle;

// A project you're done with, and one whose folder is gone, on the phone
// (agents.md; design page 133; A631): the same rows by a long press and in its
// Overview's ⋮, Delete's question at the screen's centre, Reopen in the app
// bar, and the card with its field and its buttons under its words.

/// Opens Home on Projects, every project at its foot.
Future<void> showHomeProjects(WidgetTester tester, FakeBackend backend) async {
  await showAgentsPageOnPhone(tester, backend);
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, footRow(footNames(tester).single));
}

void main() {
  testWidgets(
    'Given field_notebook alone, which you had archived, and no project open, on the phone, '
    'when Projects opens, '
    'then it waits folded under Archived at the foot, no row of its own open.',
    (tester) async {
      await showAgentsPageOnPhone(
        tester,
        FakeBackend(
          projects: [Projects.fieldNotebook.archivedSince(ProjectsAway.away)],
        ),
      );

      await tapAndSettle(tester, viewLink('Projects'));

      expect(
        (
          archived: projectsArchived(tester),
          rows: footRow('field_notebook').evaluate().length,
        ),
        (archived: 1, rows: 0),
      );
    },
  );

  group(
    'Given field_notebook with Observações and Contagens, and Cadernos archived in it before, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectsAway.inUse());

      testWidgets(
        'when its row at the foot is pressed long, '
        "then its menu ends as a chat's does, with Archive and Delete… under a line.",
        (tester) async {
          await showHomeProjects(tester, backend);

          await tester.longPress(footRow('field_notebook'));
          await settle(tester);

          expect(
            projectMenuShown(tester),
            'Rename…, Colour…, —, Archive, Delete…',
          );
        },
      );

      testWidgets("when Archive is tapped in its Overview's ⋮, "
          'then its Overview stays, with Reopen in the app bar.', (
        tester,
      ) async {
        await showAgentsPageOnPhone(tester, backend);
        await showProject(tester, Projects.fieldNotebook.id);

        await tapAndSettle(tester, screenMore);
        await chooseInProjectMenu(tester, 'Archive');

        expect(
          {
            'screen': find.byType(ProjectScreen).evaluate().length,
            'reopen': reopenInHead.evaluate().length,
            'server': backend.projectArchives,
          },
          {
            'screen': 1,
            'reopen': 1,
            'server': [Projects.fieldNotebook.id],
          },
        );
      });

      testWidgets(
        'when it is archived from its row, '
        'then it waits under Archived at the foot, its chats gone from Chats.',
        (tester) async {
          await showHomeProjects(tester, backend);

          await tester.longPress(footRow('field_notebook'));
          await settle(tester);
          await chooseInProjectMenu(tester, 'Archive');
          final named = footNames(tester).contains('field_notebook');
          final archived = projectsArchived(tester);
          await tapAndSettle(tester, viewLink('Chats'));

          expect(
            {'named': named, 'archived': archived, 'chats': homeChats(tester)},
            {
              'named': false,
              'archived': 1,
              'chats': [
                'Retry fix',
                'Search',
                'Design pages',
                'Triage',
                'Home',
              ],
            },
          );
        },
      );

      testWidgets(
        "when Delete… is tapped in its Overview's ⋮, "
        "then the question at the screen's centre counts what goes and says what stays.",
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.fieldNotebook.id);

          await tapAndSettle(tester, screenMore);
          await chooseInProjectMenu(tester, 'Delete…');

          int asked(String words) => find.text(words).evaluate().length;
          expect(
            {
              'title': asked('Delete field_notebook?'),
              'forgets': asked(
                'Ruddr forgets the project: its 3 chats with their teams, '
                'its name and its colour.',
              ),
              'stays': asked(
                "Its folder stays as it is, with its files. Its sessions stay Claude's, "
                'where they ran, and Bring in can find them again.',
              ),
              'deleted': backend.projectDeletes,
            },
            {'title': 1, 'forgets': 1, 'stays': 1, 'deleted': <ProjectId>[]},
          );
        },
      );

      testWidgets(
        'when Delete is tapped in that question before the server has counted, '
        'then nothing is deleted, and it still asks.',
        (tester) async {
          final counted = Completer<void>();
          addTearDown(counted.complete);
          backend.deletionsAfter = counted.future;
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.fieldNotebook.id);
          await tapAndSettle(tester, screenMore);
          await chooseInProjectMenu(tester, 'Delete…');

          await tester.tap(buttonSaying('Delete').last);
          await settle(tester);

          expect(
            (
              deleted: backend.projectDeletes.length,
              asks: find.text('Delete field_notebook?').evaluate().length,
            ),
            (deleted: 0, asks: 1),
          );
        },
      );

      testWidgets(
        "when Delete is tapped in that question, from its Overview's ⋮, "
        'then Home shows again, the project gone from its foot.',
        (tester) async {
          await showHomeProjects(tester, backend);
          await showProject(tester, Projects.fieldNotebook.id);
          await tapAndSettle(tester, screenMore);
          await chooseInProjectMenu(tester, 'Delete…');

          await tester.tap(buttonSaying('Delete').last);
          await settle(tester);

          expect(
            {
              'question': find.text('Delete field_notebook?').evaluate().length,
              'screen': find.byType(ProjectScreen).evaluate().length,
              'named': footNames(tester).contains('field_notebook'),
              'deleted': backend.projectDeletes,
            },
            {
              'question': 0,
              'screen': 0,
              'named': false,
              'deleted': [Projects.fieldNotebook.id],
            },
          );
        },
      );

      testWidgets(
        'when its Decisions shows and it is deleted from another device, '
        "then Home shows, and no other project's Decisions.",
        (tester) async {
          await showHomeProjects(tester, backend);
          await showProject(
            tester,
            Projects.fieldNotebook.id,
            page: ProjectPage.decisions,
          );

          await backend.deleteProject(Projects.fieldNotebook.id);
          await settle(tester);

          expect(
            (
              home: viewLink('Projects').hitTestable().evaluate().length,
              screen: find.byType(ProjectScreen).evaluate().length,
            ),
            (home: 1, screen: 0),
          );
        },
      );
    },
  );

  testWidgets('Given field_notebook archived with its two chats on the phone, '
      "when Reopen is tapped in its Overview's app bar, "
      'then it is back at the foot with them, and Cadernos stays archived.', (
    tester,
  ) async {
    final backend = ProjectsAway.archived();
    await showHomeProjects(tester, backend);
    await showProject(tester, Projects.fieldNotebook.id);

    await tapAndSettle(tester, reopenInHead);

    expect(
      {
        'reopen': reopenInHead.evaluate().length,
        'server': archivedNow(backend),
      },
      {
        'reopen': 0,
        'server': {ChatState.cadernos.id},
      },
    );
  });

  group(
    'Given field_notebook on the phone, gone from ~/code/field_notebook, none found, and ~/Books/field_notebook on the machine,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectsAway.moved(const FolderGone()));

      testWidgets(
        'when its Overview opens, '
        "then the card's field stands under its words, as wide, and Use it under both.",
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.fieldNotebook.id);

          final words = tester.getRect(find.text('Its folder is gone'));
          final field = tester.getRect(goneField);
          final use = tester.getRect(goneButton('Use it'));
          final card = tester.getRect(goneCard);
          expect(
            (
              under: field.top >= words.bottom && use.top >= field.bottom,
              inside: field.left >= card.left && use.right <= card.right,
            ),
            (under: true, inside: true),
          );
        },
      );

      testWidgets('when the folder is typed there and Use it tapped, '
          'then the project stands there, and the card goes.', (tester) async {
        await showAgentsPageOnPhone(tester, backend);
        await showProject(tester, Projects.fieldNotebook.id);

        await typeWhere(tester, '~/Books/field_notebook');
        await tester.tap(goneButton('Use it'));
        await settle(tester);

        expect(
          {
            'pointed': backend.projectsPointed,
            'card': goneCard.evaluate().length,
          },
          {
            'pointed': [
              (Projects.fieldNotebook.id, '~/Books/field_notebook', yes: null),
            ],
            'card': 0,
          },
        );
      });
    },
  );
}
