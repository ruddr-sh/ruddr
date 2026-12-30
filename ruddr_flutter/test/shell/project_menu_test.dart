import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart'
    show ProjectColourDot;
import 'package:ruddr_flutter/src/shell/project_menu.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectRow;
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart' show showProject;
import '../support/chat_menu.dart' show rightClick, showAgentsPage;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/state_strip.dart' show restMouseOn;
import 'icon_tips_test.dart' show keyBeside, menuItem;
import 'menus_test.dart' show menuShown;
import 'project_rename_test.dart' show nameFieldHolds, pebbleSyncRow;

// A project's menu (navigation.md, *Doors, menus and keys*, rule 2; design
// page 23, Menus, 3; A111): its row at the rail's foot opens it with a
// right-click, or from ⋯ as you rest on it, holding Rename… and Colour… as
// a chat's menu holds its own, New chat having left it for Chats' +
// (navigation.md, *One + per page*), and Archive and Delete… as a chat's ends
// (small-r10/p2 A).

/// kestrel's row at the rail's foot.
Finder get kestrelRow => find.byWidgetPredicate(
  (widget) => widget is ProjectRow && widget.project.id == Projects.kestrel.id,
);

/// ⋯ on kestrel's row, while it shows.
Finder get rowMore => moreOn(kestrelRow);

/// ⋯ on the project's row [row] finds, while it shows.
Finder moreOn(Finder row) => find
    .descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.label == 'More',
      ),
    )
    .hitTestable();

/// Chooses [label] in the menu that shows, and lets what it opens settle.
Future<void> choose(WidgetTester tester, String label) async {
  await tester.tap(menuItem(label));
  await settle(tester);
}

/// Rests the pointer on [row] and clicks its ⋯, and lets its menu settle.
Future<void> openMenuOf(WidgetTester tester, Finder row) async {
  await restMouseOn(tester, row);
  await tester.tap(moreOn(row));
  await settle(tester);
}

/// Whether [label]'s line stands whole in the project's menu, and the menu
/// whole in the window.
bool lineWhole(WidgetTester tester, String label) {
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final menu = tester.getRect(find.byType(ProjectMenuPanel));
  final line = tester.getRect(menuItem(label));
  return menu.expandToInclude(line) == menu &&
      window.expandToInclude(menu) == window;
}

void main() {
  testWidgets(
    "Given Projects open on pebble_sync's Overview in a window 1280 x 800, its row alone at the rail's foot, "
    'when the pointer rests on that row and its ⋯ is clicked, '
    'then its menu stands over ⋯, Rename… and Colour… whole (L708).',
    (tester) async {
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);

      await openMenuOf(tester, pebbleSyncRow);

      expect(
        (
          rename: lineWhole(tester, 'Rename…'),
          colour: lineWhole(tester, 'Colour…'),
          over:
              tester.getRect(find.byType(ProjectMenuPanel)).bottom <=
              tester.getRect(moreOn(pebbleSyncRow)).top,
        ),
        (rename: true, colour: true, over: true),
      );
    },
  );

  testWidgets(
    "Given Projects open in a window 1280 x 800, its five projects at the rail's foot, "
    'when the pointer rests on the top one and its ⋯ is clicked, '
    'then its menu stands under ⋯, Rename… and Colour… whole.',
    (tester) async {
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      await tester.tap(pebbleSyncRow);
      await settle(tester);
      final top = find.byType(ProjectRow).first;

      await openMenuOf(tester, top);

      expect(
        (
          rename: lineWhole(tester, 'Rename…'),
          colour: lineWhole(tester, 'Colour…'),
          under:
              tester.getRect(find.byType(ProjectMenuPanel)).top >=
              tester.getRect(moreOn(top)).bottom,
        ),
        (rename: true, colour: true, under: true),
      );
    },
  );

  group(
    "Given Projects open on pebble_sync's Overview, every project at the rail's foot,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      Future<void> showProjects(WidgetTester tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        // A click on the open project's row unfolds the rest.
        await tester.tap(pebbleSyncRow);
        await settle(tester);
      }

      testWidgets(
        "when kestrel's row is right-clicked, "
        'then its menu holds Rename…, Colour…, Archive and Delete…, with no New chat.',
        (tester) async {
          await showProjects(tester);

          await rightClick(tester, kestrelRow);
          await settle(tester);

          expect(menuShown(tester), 'Rename…, Colour…, —, Archive, Delete…');
        },
      );

      testWidgets("when kestrel's row is right-clicked, "
          'then its Rename… names F2.', (tester) async {
        await showProjects(tester);

        await rightClick(tester, kestrelRow);
        await settle(tester);

        expect(keyBeside(tester, 'Rename…'), 'F2');
      });

      testWidgets("when kestrel's row is right-clicked, "
          "then its Colour…'s swatch is a circle in kestrel's teal.", (
        tester,
      ) async {
        await showProjects(tester);

        await rightClick(tester, kestrelRow);
        await settle(tester);

        expect(
          tester
              .widget<ProjectSwatch>(
                find.descendant(
                  of: menuItem('Colour…'),
                  matching: find.byType(ProjectSwatch),
                ),
              )
              .colour,
          AvatarPalettes.dotOf(Projects.kestrel.palette),
        );
      });

      testWidgets('when the window shows them, '
          "then kestrel's row shows no ⋯.", (tester) async {
        await showProjects(tester);

        expect(rowMore.evaluate().length, 0);
      });

      testWidgets("when the pointer rests on kestrel's row, "
          'then ⋯ shows at its end.', (tester) async {
        await showProjects(tester);

        await restMouseOn(tester, kestrelRow);

        expect(rowMore.evaluate().length, 1);
      });

      testWidgets(
        "when the pointer rests on kestrel's row and its ⋯ is clicked, "
        'then its menu holds Rename…, Colour…, Archive and Delete…, with no New chat.',
        (tester) async {
          await showProjects(tester);
          await restMouseOn(tester, kestrelRow);

          await tester.tap(rowMore);
          await settle(tester);

          expect(menuShown(tester), 'Rename…, Colour…, —, Archive, Delete…');
        },
      );

      testWidgets("when Rename… is chosen in kestrel's row's menu, "
          'then kestrel\'s Overview shows, its name a field holding kestrel.', (
        tester,
      ) async {
        await showProjects(tester);
        await rightClick(tester, kestrelRow);
        await settle(tester);

        await choose(tester, 'Rename…');

        expect(nameFieldHolds(tester), 'kestrel');
      });

      testWidgets(
        "when Colour… is chosen in kestrel's row's menu, "
        "then kestrel's Overview shows with its colour open, headed kestrel's colour.",
        (tester) async {
          await showProjects(tester);
          await rightClick(tester, kestrelRow);
          await settle(tester);

          await choose(tester, 'Colour…');

          expect(
            (
              dot: find.byType(ProjectColourDot).evaluate().length,
              colour: find.text("kestrel's colour").evaluate().length,
            ),
            (dot: 1, colour: 1),
          );
        },
      );
    },
  );
}
