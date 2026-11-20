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
import '../support/templates.dart' show chipSaying;
import 'icon_tips_test.dart' show keyBeside, menuItem;
import 'menus_test.dart' show menuShown;
import 'project_rename_test.dart' show nameFieldHolds, pebbleSyncRow;

// A project's menu (navigation.md, *Doors, menus and keys*, rule 2; design
// page 23, Menus, 3; A111): its row at the rail's foot opens it with a
// right-click, or from ⋯ as you rest on it, holding New chat, Rename… and
// Colour… as a chat's menu holds its own.

/// herdr's row at the rail's foot.
Finder get herdrRow => find.byWidgetPredicate(
  (widget) => widget is ProjectRow && widget.project.id == Projects.herdr.id,
);

/// ⋯ on herdr's row, while it shows.
Finder get rowMore => find
    .descendant(
      of: herdrRow,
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

void main() {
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

      testWidgets("when herdr's row is right-clicked, "
          'then its menu holds New chat, Rename… and Colour….', (tester) async {
        await showProjects(tester);

        await rightClick(tester, herdrRow);
        await settle(tester);

        expect(menuShown(tester), 'New chat, Rename…, Colour…');
      });

      testWidgets("when herdr's row is right-clicked, "
          'then its Rename… names F2.', (tester) async {
        await showProjects(tester);

        await rightClick(tester, herdrRow);
        await settle(tester);

        expect(keyBeside(tester, 'Rename…'), 'F2');
      });

      testWidgets("when herdr's row is right-clicked, "
          "then its Colour…'s swatch is a circle in herdr's teal.", (
        tester,
      ) async {
        await showProjects(tester);

        await rightClick(tester, herdrRow);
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
          AvatarPalettes.dotOf(Projects.herdr.palette),
        );
      });

      testWidgets('when the window shows them, '
          "then herdr's row shows no ⋯.", (tester) async {
        await showProjects(tester);

        expect(rowMore.evaluate().length, 0);
      });

      testWidgets("when the pointer rests on herdr's row, "
          'then ⋯ shows at its end.', (tester) async {
        await showProjects(tester);

        await restMouseOn(tester, herdrRow);

        expect(rowMore.evaluate().length, 1);
      });

      testWidgets("when the pointer rests on herdr's row and its ⋯ is clicked, "
          'then its menu holds New chat, Rename… and Colour….', (tester) async {
        await showProjects(tester);
        await restMouseOn(tester, herdrRow);

        await tester.tap(rowMore);
        await settle(tester);

        expect(menuShown(tester), 'New chat, Rename…, Colour…');
      });

      testWidgets("when Rename… is chosen in herdr's row's menu, "
          'then herdr\'s Overview shows, its name a field holding herdr.', (
        tester,
      ) async {
        await showProjects(tester);
        await rightClick(tester, herdrRow);
        await settle(tester);

        await choose(tester, 'Rename…');

        expect(nameFieldHolds(tester), 'herdr');
      });

      testWidgets(
        "when Colour… is chosen in herdr's row's menu, "
        "then herdr's Overview shows with its colour open, headed herdr's colour.",
        (tester) async {
          await showProjects(tester);
          await rightClick(tester, herdrRow);
          await settle(tester);

          await choose(tester, 'Colour…');

          expect(
            (
              dot: find.byType(ProjectColourDot).evaluate().length,
              colour: find.text("herdr's colour").evaluate().length,
            ),
            (dot: 1, colour: 1),
          );
        },
      );

      testWidgets("when New chat is chosen in herdr's row's menu, "
          'then a new chat opens in herdr, its project chip saying so.', (
        tester,
      ) async {
        await showProjects(tester);
        await rightClick(tester, herdrRow);
        await settle(tester);

        await choose(tester, 'New chat');

        expect(chipSaying('herdr').evaluate().length, 1);
      });
    },
  );
}
