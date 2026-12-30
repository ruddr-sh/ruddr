import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/project_choice_menu.dart';

import '../support/app.dart';
import '../support/chat_menu.dart'
    show
        archivedBar,
        archivedFoot,
        inDeleteSheet,
        inMenuToast,
        overviewArchivedFoot,
        overviewRowOf,
        rightClick,
        showAgentsPage;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show focusLines, lookThrough;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/projects_away.dart';
import '../support/semantics.dart';
import '../support/templates.dart' show buttonSaying;
import 'projects_rail_test.dart'
    show footNames, footRow, footValue, pageHeading, railChats, showView;

// A project you're done with (agents.md; design page 133's `#proj`; A631):
// the two rows its menu ends with, as a chat's, what each takes along, and
// where an archived one waits. The phone's are in test/phone.

/// Opens Projects on [project]'s Overview with every project at the rail's
/// foot.
Future<void> showEveryProject(
  WidgetTester tester,
  FakeBackend backend, {
  ProjectId project = const ProjectId(1),
}) async {
  await showAgentsPage(tester, backend);
  await showProject(tester, project);
  if (footNames(tester).length == 1) {
    await tester.tap(footRow(footNames(tester).single));
    await settle(tester);
  }
}

/// Chooses [item] in the menu a right-click on field_notebook's row opens.
Future<void> choose(WidgetTester tester, String item) async {
  await rightClick(tester, footRow('field_notebook'));
  await settle(tester);
  await chooseInProjectMenu(tester, item);
}

/// The words of Delete's question under its title.
List<String> asks(WidgetTester tester) => [
  for (final words in const ['Ruddr forgets', 'Its folder stays'])
    tester.widget<Text>(inDeleteSheet(find.textContaining(words))).data!,
];

void main() {
  readsSemantics();

  group(
    'Given field_notebook with Observações and Contagens, and Cadernos archived in it before, every project at the foot,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectsAway.inUse());

      testWidgets(
        'when its row is right-clicked, '
        "then its menu ends as a chat's does, with Archive and Delete… under a line.",
        (tester) async {
          await showEveryProject(tester, backend);

          await rightClick(tester, footRow('field_notebook'));
          await settle(tester);

          expect(
            projectMenuShown(tester),
            'Rename…, Colour…, —, Archive, Delete…',
          );
        },
      );

      testWidgets('when it is archived, '
          'then it leaves the list, and Archived stands at its foot with 1.', (
        tester,
      ) async {
        await showEveryProject(tester, backend);

        await choose(tester, 'Archive');

        expect(
          {'names': footNames(tester), 'archived': projectsArchived(tester)},
          {
            'names': ['Larch', 'kestrel', 'Basalt upkeep', 'pebble_sync'],
            'archived': 1,
          },
        );
      });

      testWidgets('when it is archived and Chats opened, '
          'then its chats have left Chats, its Archived foot too.', (
        tester,
      ) async {
        await showEveryProject(tester, backend);

        await choose(tester, 'Archive');
        await showView(tester, 'Chats');

        expect(
          {'chats': railChats(tester), 'foot': archivedFoot.evaluate().length},
          {
            'chats': ['Retry fix', 'Search', 'Design pages', 'Triage', 'Home'],
            'foot': 0,
          },
        );
      });

      testWidgets('when it is archived and the server takes its time, '
          'then it has left the list already.', (tester) async {
        final answer = Completer<void>();
        addTearDown(answer.complete);
        backend.projectActsAfter = answer.future;
        await showEveryProject(tester, backend);

        await choose(tester, 'Archive');

        expect(
          {
            'named': footNames(tester).contains('field_notebook'),
            'archived': projectsArchived(tester),
            'server': archivedNow(backend),
          },
          {
            'named': false,
            'archived': 1,
            'server': {ChatState.cadernos.id},
          },
        );
      });

      testWidgets('when it is archived and the server refuses it, '
          'then it is back, and the toast says why under its name.', (
        tester,
      ) async {
        backend.projectRefusals.add('Contagens is starting');
        await showEveryProject(tester, backend);

        await choose(tester, 'Archive');
        tester.takeException();

        expect(
          (
            names: footNames(tester).contains('field_notebook'),
            archived: projectsArchived(tester),
            head: inMenuToast(find.text('field_notebook')).evaluate().length,
            why: inMenuToast(
              find.text('Contagens is starting'),
            ).evaluate().length,
          ),
          (names: true, archived: null, head: 1, why: 1),
        );
      });

      testWidgets('when it is archived while its Overview shows, '
          'then its Overview stays, as it was, with Reopen in its head.', (
        tester,
      ) async {
        await showEveryProject(
          tester,
          backend,
          project: Projects.fieldNotebook.id,
        );

        await choose(tester, 'Archive');

        expect(
          {
            'head': pageHeading('field_notebook').evaluate().length,
            'reopen': reopenInHead.evaluate().length,
            'chats': treeChats(tester),
          },
          {
            'head': 1,
            'reopen': 1,
            'chats': ['Observações', 'Contagens'],
          },
        );
      });
    },
  );

  group(
    'Given field_notebook archived with Observações and Contagens, and Cadernos archived in it before,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectsAway.archived());

      testWidgets('when every project shows, '
          'then it waits under Archived, folded, with 1.', (tester) async {
        await showEveryProject(tester, backend);

        expect(
          (
            row: footRow('field_notebook').evaluate().length,
            archived: projectsArchived(tester),
          ),
          (row: 0, archived: 1),
        );
      });

      testWidgets('when Archived is clicked, '
          'then its row shows under it.', (tester) async {
        await showEveryProject(tester, backend);

        await tester.tap(projectsArchivedFoot);
        await settle(tester);

        expect(
          tester.getTopLeft(footRow('field_notebook')).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(projectsArchivedFoot).dy),
        );
      });

      testWidgets(
        'when its row is right-clicked, '
        "then its menu holds Reopen and Delete…, as an archived chat's does.",
        (tester) async {
          await showEveryProject(tester, backend);
          await tester.tap(projectsArchivedFoot);
          await settle(tester);

          await rightClick(tester, footRow('field_notebook'));
          await settle(tester);

          expect(projectMenuShown(tester), 'Reopen, —, Delete…');
        },
      );

      testWidgets(
        'when it is opened, '
        'then its Overview has the two chats it was put away with as they were, and Cadernos alone under Archived.',
        (tester) async {
          await showEveryProject(tester, backend);
          await tester.tap(projectsArchivedFoot);
          await settle(tester);

          await tester.tap(footRow('field_notebook'));
          await settle(tester);
          await tester.tap(overviewArchivedFoot);
          await settle(tester);

          expect(
            {
              'chats': treeChats(tester),
              'counts': pageHeading(
                '2 chats · 2 agents · ~/code/field_notebook',
              ).evaluate().length,
              'cadernos': overviewRowOf('Cadernos').evaluate().length,
              'reopen': reopenInHead.evaluate().length,
            },
            {
              'chats': ['Observações', 'Contagens'],
              'counts': 1,
              'cadernos': 1,
              'reopen': 1,
            },
          );
        },
      );

      testWidgets(
        'when Reopen in its head is clicked, '
        'then it is back in its place with those two chats, and Cadernos stays archived.',
        (tester) async {
          await showEveryProject(
            tester,
            backend,
            project: Projects.fieldNotebook.id,
          );

          await tester.tap(reopenInHead);
          await settle(tester);

          expect(
            {
              'names': footNames(tester),
              'archived': projectsArchived(tester),
              'reopen': reopenInHead.evaluate().length,
              'server': archivedNow(backend),
            },
            {
              'names': [
                'Larch',
                'field_notebook',
                'kestrel',
                'Basalt upkeep',
                'pebble_sync',
              ],
              'archived': null,
              'reopen': 0,
              'server': {ChatState.cadernos.id},
            },
          );
        },
      );

      testWidgets('when Reopen is clicked and the server takes its time, '
          'then its two chats are back in Chats already.', (tester) async {
        final answer = Completer<void>();
        addTearDown(answer.complete);
        backend.projectActsAfter = answer.future;
        await showEveryProject(
          tester,
          backend,
          project: Projects.fieldNotebook.id,
        );

        await tester.tap(reopenInHead);
        await settle(tester);
        await showView(tester, 'Chats');

        expect(railChats(tester), containsAll(['Observações', 'Contagens']));
      });

      testWidgets('when Observações is opened and reopened by itself, '
          'then its project is back with that chat alone.', (tester) async {
        await showEveryProject(
          tester,
          backend,
          project: Projects.fieldNotebook.id,
        );
        await showChat(tester, ChatState.observacoes.id);

        await tester.tap(
          find.descendant(of: archivedBar, matching: find.text('Reopen')),
        );
        await settle(tester);

        expect(
          {
            'named': footNames(tester).contains('field_notebook'),
            'archived': projectsArchived(tester),
            'server': archivedNow(backend),
          },
          {
            'named': true,
            'archived': null,
            'server': {ChatState.contagens.id, ChatState.cadernos.id},
          },
        );
      });

      testWidgets("when a new chat's project is chosen, "
          'then the projects to choose from leave it out.', (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.search.id);
        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await settle(tester);

        await tester.tap(find.text('Larch').hitTestable().last);
        await settle(tester);

        expect(
          find
              .descendant(
                of: find.byType(ProjectChoiceMenu),
                matching: find.text('field_notebook'),
              )
              .evaluate()
              .length,
          0,
        );
      });
    },
  );

  group(
    'Given kestrel with Design pages, which asks P8, and Focus showing it under Needs you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          decisions: [DecisionsPage.p8],
          decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8View},
        ),
      );

      testWidgets('when kestrel is archived, '
          'then Focus no longer lists it.', (tester) async {
        await showAgentsPage(tester, backend);
        await lookThrough(tester, 'Focus');
        final before = focusLines(tester).contains('Design pages');

        await backend.archiveProject(Projects.kestrel.id);
        await settle(tester);

        expect(
          (before: before, after: focusLines(tester).contains('Design pages')),
          (before: true, after: false),
        );
      });

      testWidgets("when kestrel is archived and Archived opened, "
          'then its row says nothing needs you.', (tester) async {
        await showEveryProject(tester, backend);
        final before = footValue(tester, 'kestrel');

        await backend.archiveProject(Projects.kestrel.id);
        await settle(tester);
        await tester.tap(projectsArchivedFoot);
        await settle(tester);

        expect(
          (before: before, after: footValue(tester, 'kestrel')),
          (before: 'Needs you', after: null),
        );
      });
    },
  );

  group("Given field_notebook's Delete… in its menu,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectsAway.inUse());

    testWidgets('when it is chosen, '
        'then it asks first, counting what goes and saying what stays.', (
      tester,
    ) async {
      await showEveryProject(tester, backend);

      await choose(tester, 'Delete…');

      expect(
        {
          'title': inDeleteSheet(
            find.text('Delete field_notebook?'),
          ).evaluate().length,
          'asks': asks(tester),
          'deleted': backend.projectDeletes,
        },
        {
          'title': 1,
          'asks': [
            'Ruddr forgets the project: its 3 chats with their teams, '
                'its name and its colour.',
            "Its folder stays as it is, with its files. Its sessions stay Claude's, "
                'where they ran, and Bring in can find them again.',
          ],
          'deleted': <ProjectId>[],
        },
      );
    });

    testWidgets(
      'when it is chosen before the server has counted, '
      'then it asks at once, without the counts, its Delete where it stays as they come.',
      (tester) async {
        final counted = Completer<void>();
        backend.deletionsAfter = counted.future;
        await showEveryProject(tester, backend);

        await choose(tester, 'Delete…');
        final at = tester.getRect(inDeleteSheet(buttonSaying('Delete')));
        final first = asks(tester).first;
        counted.complete();
        await settle(tester);

        expect(
          (
            first: first,
            then: asks(tester).first,
            moved: tester.getRect(inDeleteSheet(buttonSaying('Delete'))) != at,
          ),
          (
            first:
                'Ruddr forgets the project: its chats with their teams, its '
                'decisions, pages and notes, its name and its colour.',
            then:
                'Ruddr forgets the project: its 3 chats with their teams, '
                'its name and its colour.',
            moved: false,
          ),
        );
      },
    );

    testWidgets('when Delete is clicked in it before the server has counted, '
        'then nothing is deleted, and it still asks.', (tester) async {
      final counted = Completer<void>();
      addTearDown(counted.complete);
      backend.deletionsAfter = counted.future;
      await showEveryProject(tester, backend);
      await choose(tester, 'Delete…');

      await tester.tap(inDeleteSheet(buttonSaying('Delete')));
      await settle(tester);

      expect(
        (
          deleted: backend.projectDeletes.length,
          asks: inDeleteSheet(
            find.text('Delete field_notebook?'),
          ).evaluate().length,
        ),
        (deleted: 0, asks: 1),
      );
    });

    testWidgets(
      'when the server has counted what it held back and Delete is clicked in it, '
      'then the project is deleted.',
      (tester) async {
        final counted = Completer<void>();
        backend.deletionsAfter = counted.future;
        await showEveryProject(tester, backend);
        await choose(tester, 'Delete…');

        counted.complete();
        await settle(tester);
        await tester.tap(inDeleteSheet(buttonSaying('Delete')));
        await settle(tester);

        expect(backend.projectDeletes, [Projects.fieldNotebook.id]);
      },
    );

    testWidgets('when Delete is clicked in it, '
        'then the project and its chats are gone, and no other.', (
      tester,
    ) async {
      await showEveryProject(tester, backend);

      await choose(tester, 'Delete…');
      await tester.tap(inDeleteSheet(buttonSaying('Delete')));
      await settle(tester);
      final names = footNames(tester);
      await showView(tester, 'Chats');

      expect(
        {'names': names, 'chats': railChats(tester)},
        {
          'names': ['Larch', 'kestrel', 'Basalt upkeep', 'pebble_sync'],
          'chats': ['Retry fix', 'Search', 'Design pages', 'Triage', 'Home'],
        },
      );
    });

    testWidgets('when Cancel is clicked in it, '
        'then nothing goes.', (tester) async {
      await showEveryProject(tester, backend);

      await choose(tester, 'Delete…');
      await tester.tap(inDeleteSheet(find.text('Cancel')));
      await settle(tester);

      expect(
        {
          'named': footNames(tester).contains('field_notebook'),
          'deleted': backend.projectDeletes,
        },
        {'named': true, 'deleted': <ProjectId>[]},
      );
    });

    testWidgets('when Delete is clicked in it and the server refuses it, '
        'then the project is back with its chats, and the toast says why.', (
      tester,
    ) async {
      backend.projectRefusals.add('Contagens is starting');
      await showEveryProject(tester, backend);

      await choose(tester, 'Delete…');
      await tester.tap(inDeleteSheet(buttonSaying('Delete')));
      await settle(tester);
      tester.takeException();
      final why = inMenuToast(
        find.text('Contagens is starting'),
      ).evaluate().length;
      final names = footNames(tester);
      await showView(tester, 'Chats');

      expect(
        (
          why: why,
          named: names.contains('field_notebook'),
          chats: railChats(tester).contains('Contagens'),
        ),
        (why: 1, named: true, chats: true),
      );
    });
  });

  testWidgets(
    'Given field_notebook alone, which you had archived, and no project open, '
    'when Projects opens in the rail, '
    'then it waits folded under Archived, no row of its own open.',
    (tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          projects: [Projects.fieldNotebook.archivedSince(ProjectsAway.away)],
        ),
      );

      await showView(tester, 'Projects');

      expect(
        (
          archived: projectsArchived(tester),
          rows: footRow('field_notebook').evaluate().length,
        ),
        (archived: 1, rows: 0),
      );
    },
  );

  testWidgets('Given Basalt upkeep with no chats, '
      "when its row's Delete… is chosen, "
      'then it says it has none, and where its folder is.', (tester) async {
    final backend = FakeBackend(
      chats: [
        for (final chat in ChatState.atRest)
          if (chat.projectId != Projects.basalt.id) chat,
      ],
      projects: Projects.all,
    );
    await showEveryProject(tester, backend);

    await rightClick(tester, footRow('Basalt upkeep'));
    await settle(tester);
    await chooseInProjectMenu(tester, 'Delete…');

    expect(asks(tester), [
      'Ruddr forgets the project: its name, its colour, its pages, '
          'decisions and notes. It has no chats.',
      'Its folder stays as it is, with its files: ~/code/basalt.',
    ]);
  });
}
