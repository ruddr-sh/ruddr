import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/no_project_fixtures.dart';
import '../support/phone.dart' show setPhoneDrawingSize, setWindowSize;
import '../support/templates.dart' show openRolesAndTeams;
import 'new_chat_roles_test.dart' as roles;
import 'new_chat_test.dart' show chip, item;
import 'project_chip_test.dart' show headerColours;

// A chat can start in No project (agents.md, *Chats with no project*;
// design page 64; A232): No project on a new chat's project chip, its chat
// grey, naming no project, in Chats alone.

/// Opens a new chat's project chip, reading [project], and lets its menu
/// open.
Future<void> openProjectChip(WidgetTester tester, String project) async {
  await tester.tap(chip(project));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Chooses [label] in the open menu, and lets what it moves end.
Future<void> choose(WidgetTester tester, String label) async {
  await tester.tap(item(label));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The labels of the open menu's items, in their order.
List<String> menuLabels(WidgetTester tester) => [
  for (final each in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    each.label,
];

/// The row of [chat] in the list.
Finder rowOfChat(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// The colours [chat]'s row draws its face in.
List<Color> rowColours(WidgetTester tester, ChatId chat) => tester
    .widget<Avatar>(
      find.descendant(of: rowOfChat(chat), matching: find.byType(Avatar)),
    )
    .colors;

/// The projects Projects lists at the rail's foot, unfolded, in order.
List<String> listedProjects(WidgetTester tester) => [
  for (final row in tester.widgetList<ProjectRow>(find.byType(ProjectRow)))
    row.project.name,
];

void main() {
  group('Given Design pages open, in kestrel, and a new chat from it,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.atRest));

    Future<void> openNew(WidgetTester tester) async {
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.designPages.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
    }

    testWidgets(
      'when you open its project chip, '
      'then its menu offers No project under the projects, above Another folder….',
      (tester) async {
        await openNew(tester);

        await openProjectChip(tester, 'kestrel');

        expect(menuLabels(tester), [
          'Larch',
          'field_notebook',
          'kestrel',
          'Basalt upkeep',
          'pebble_sync',
          'No project',
          'Another folder…',
        ]);
      },
    );

    testWidgets('when you pick No project on its project chip, '
        "then the chip says No project after no project's grey dot.", (
      tester,
    ) async {
      await openNew(tester);
      await openProjectChip(tester, 'kestrel');

      await choose(tester, 'No project');

      final dot = tester.widget<ProjectDot>(
        find.descendant(
          of: chip('No project'),
          matching: find.byType(ProjectDot),
        ),
      );
      expect(dot.palette, ProjectPalette.noProject);
    });

    testWidgets('when you pick No project on its project chip, '
        "then its face is drawn in no project's greys.", (tester) async {
      await openNew(tester);
      await openProjectChip(tester, 'kestrel');

      await choose(tester, 'No project');

      expect(headerColours(tester), AvatarPalettes.noProject);
    });

    testWidgets(
      'when you pick No project on its project chip and send its first message, '
      "then its agent starts in No project's own folder.",
      (tester) async {
        await openNew(tester);
        await openProjectChip(tester, 'kestrel');
        await choose(tester, 'No project');

        await sendFromComposer(tester, 'Plan three days in Porto by train.');
        await tester.pump();

        expect(
          [
            for (final (_, folder, task, _, _) in backend.launched)
              (folder, task),
          ],
          [
            (
              '~/.ruddr/agents/no_project',
              'Plan three days in Porto by train.',
            ),
          ],
        );
      },
    );

    testWidgets(
      'when you pick No project, then kestrel again, on its project chip, and send its first message, '
      "then its agent starts in kestrel's folder.",
      (tester) async {
        await openNew(tester);
        await openProjectChip(tester, 'kestrel');
        await choose(tester, 'No project');
        await openProjectChip(tester, 'No project');
        await choose(tester, 'kestrel');

        await sendFromComposer(tester, 'Plan three days in Porto by train.');
        await tester.pump();

        expect(
          [
            for (final (_, folder, task, _, _) in backend.launched)
              (folder, task),
          ],
          [('~/code/kestrel', 'Plan three days in Porto by train.')],
        );
      },
    );

    testWidgets('when its first message starts it in No project, '
        'then Projects lists the same five projects as before it.', (
      tester,
    ) async {
      await openNew(tester);
      await openProjectChip(tester, 'kestrel');
      await choose(tester, 'No project');

      await sendFromComposer(tester, 'Plan three days in Porto by train.');
      await tester.pump();
      await tester.pump(motionLimit);
      await showProject(tester, Projects.kestrel.id);
      // A click on the open project's row unfolds the rest.
      await tester.tap(find.widgetWithText(ProjectRow, 'kestrel'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(listedProjects(tester), [
        'Larch',
        'field_notebook',
        'kestrel',
        'Basalt upkeep',
        'pebble_sync',
      ]);
    });
  });

  group(
    "Given Design pages open, in kestrel, whose own role is Planner, and a new chat from it in Planner,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          projectRoles: {
            Projects.kestrel.id: const [
              Role(
                name: 'planner',
                agent: AgentKind.claude,
                place: TemplatePlace.project,
              ),
            ],
          },
        ),
      );

      /// Opens a new chat from Design pages, in Planner.
      Future<void> openInPlanner(WidgetTester tester) async {
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.designPages.id);
        await tapPlus(tester);
        await settle(tester);
        await roles.openRoles(tester);
        await roles.choose(tester, 'Planner');
      }

      testWidgets('when you move it to No project and send its first message, '
          'then its agent starts in no role, as No project has no Planner.', (
        tester,
      ) async {
        await openInPlanner(tester);

        await openProjectChip(tester, 'kestrel');
        await choose(tester, 'No project');
        await settle(tester);
        await sendFromComposer(tester, 'Plan three days in Porto by train.');
        await tester.pump();

        expect(
          [
            for (final (_, folder, _, _, role) in backend.launched)
              (folder, role),
          ],
          [('~/.ruddr/agents/no_project', null)],
        );
      });

      testWidgets(
        'when you move it to No project and send its first message while your roles are still read there, '
        'then its agent starts in no role, once they are read.',
        (tester) async {
          await openInPlanner(tester);
          await writeInComposer(tester, 'Plan three days in Porto by train.');
          final read = Completer<void>();

          backend.rolesWait.add(read.future);
          await openProjectChip(tester, 'kestrel');
          await choose(tester, 'No project');
          await ctrlEnter(tester);
          await tester.pump();
          read.complete();
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [
              for (final (_, folder, _, _, role) in backend.launched)
                (folder, role),
            ],
            [('~/.ruddr/agents/no_project', null)],
          );
        },
      );
    },
  );

  group('Given Trip plans in no project among the shell\'s chats,', () {
    late FakeBackend backend;

    setUp(() => backend = NoProject.backend());

    testWidgets(
      'when the list shows, '
      "then Trip plans' row names no project, its face in no project's greys.",
      (tester) async {
        await pumpApp(tester, backend: backend);

        expect(
          (
            line: listLines(tester).contains('Trip plans'),
            face: rowColours(tester, NoProject.tripPlans.id),
          ),
          (line: true, face: AvatarPalettes.noProject),
        );
      },
    );

    testWidgets('when you open Trip plans, '
        "then its head names no project, its face in no project's greys.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, NoProject.tripPlans.id);

      expect(
        (
          project: find.byType(ProjectLink).evaluate().length,
          face: headerColours(tester),
        ),
        (project: 0, face: AvatarPalettes.noProject),
      );
    });

    testWidgets(
      'when you open a new chat from Trip plans and send its first message, '
      "then its agent starts in No project's own folder, never in Trip plans'.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, NoProject.tripPlans.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);

        await sendFromComposer(tester, 'Find a hotel near São Bento.');
        await tester.pump();

        expect(
          [
            for (final (_, folder, task, _, _) in backend.launched)
              (folder, task),
          ],
          [('~/.ruddr/agents/no_project', 'Find a hotel near São Bento.')],
        );
      },
    );

    testWidgets('when you group the list by project, '
        'then Trip plans stands last, under No project.', (tester) async {
      // As tall as the whole list, which builds the rows it shows.
      setWindowSize(tester, const Size(1280, 1600));
      await pumpApp(tester, backend: backend);
      await openFilter(tester);

      await turnGrouping(tester);

      expect(listLines(tester).reversed.take(2), ['Trip plans', 'No project']);
    });
  });

  testWidgets(
    'Given Trip plans in no project, its news at 14:30, and Design pages in kestrel, its news at 14:20, the list grouped by project with kestrel hidden, and Trip plans open, '
    'when you tick kestrel back on, then leave Trip plans for Roles and teams, '
    'then No project stands last again, under kestrel.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            NoProject.tripPlans.copyWith(newsAt: DateTime(2026, 11, 6, 14, 30)),
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              newsAt: DateTime(2026, 11, 6, 14, 20),
            ),
          ],
        ),
      );
      await openFilter(tester);
      await turnGrouping(tester);
      await tickInFilter(tester, 'kestrel');
      await tester.tap(filterButton);
      await settle(tester);
      await showChat(tester, NoProject.tripPlans.id);
      await openFilter(tester);
      await tickInFilter(tester, 'kestrel');
      await tester.tap(filterButton);
      await settle(tester);

      await openRolesAndTeams(tester);

      expect(listLines(tester), [
        'kestrel',
        'Design pages',
        'No project',
        'Trip plans',
      ]);
    },
  );

  testWidgets(
    'Given the phone, and a new chat from the shell\'s chats, '
    'when you open its project chip, '
    'then its menu offers No project under the projects, above Another folder….',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await tapPlus(tester);
      await settle(tester);

      await tester.tap(
        find
            .descendant(
              of: find.byType(ChatScreen),
              matching: find.byType(HeaderChip),
            )
            .first,
      );
      await settle(tester);

      expect(menuLabels(tester), [
        'Larch',
        'field_notebook',
        'kestrel',
        'Basalt upkeep',
        'pebble_sync',
        'No project',
        'Another folder…',
      ]);
    },
  );
}
