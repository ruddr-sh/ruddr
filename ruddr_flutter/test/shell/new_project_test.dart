import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/system.dart';
import '../support/templates.dart';

// New project (A94; agents.md, *A project of your own*; design page 17's
// round 2): a folder of yours made a project before any agent runs there,
// from + and from the foot of the rail's projects, its folder, its name
// and its colour, six faces tried in it.

/// Orange and teal, as their swatches have them.
const orange = Color(0xFFE0773A);
const teal = Color(0xFF24898A);

/// The words each item of the menu that shows says, in order.
List<String> menuLabels(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    item.label,
];

/// New project's fields: the path you type first, while you type one, and
/// its name last.
Finder get fieldsIn => find.descendant(
  of: find.byType(NewProjectSheet),
  matching: find.byType(TextField),
);

/// The path Another folder… holds as you type it.
Finder get pathField => fieldsIn.first;

/// New project's Name field.
Finder get nameField => fieldsIn.last;

/// The name New project's Name field holds.
String nameIn(WidgetTester tester) =>
    tester.widget<TextField>(nameField).controller!.text;

/// The rows of faces New project draws, the one fading in last as a pick
/// draws new ones.
Finder get faceRows => find.descendant(
  of: find.byType(NewProjectSheet),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Row &&
        widget.children.isNotEmpty &&
        widget.children.every((child) => child is Avatar),
  ),
);

/// How many faces New project draws, and how many lines they stand in.
({int faces, int lines}) faceLines(WidgetTester tester) {
  final faces = find.descendant(
    of: find.byType(NewProjectSheet),
    matching: find.byType(Avatar),
  );
  return (
    faces: faces.evaluate().length,
    lines: {
      for (final face in faces.evaluate())
        tester.getTopLeft(find.byWidget(face.widget)).dy,
    }.length,
  );
}

/// Moves one mouse onto what [first] finds, then onto what [then] finds,
/// letting what each move starts end.
Future<void> moveMouseOnto(
  WidgetTester tester,
  Finder first,
  Finder then,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(first));
  await settle(tester);
  await mouse.moveTo(tester.getCenter(then));
  await settle(tester);
}

/// The swatches New project's colour shows, by what each says on hover:
/// the one picked and those another project holds.
({String? picked, List<String> held}) swatchesIn(WidgetTester tester) {
  final swatches = tester.widgetList<Swatch>(
    find.descendant(
      of: find.byType(NewProjectSheet),
      matching: find.byType(Swatch),
    ),
  );
  return (
    picked: swatches.where((swatch) => swatch.picked).firstOrNull?.tip,
    held: [
      for (final swatch in swatches)
        if (swatch.held) swatch.tip,
    ],
  );
}

/// Chooses Another folder… in the folder's list, and types [path] in it.
Future<void> typePath(WidgetTester tester, String path) async {
  await tester.tap(inNewProject('weather_app'));
  await settle(tester);
  await tester.tap(itemSaying('Another folder…'));
  await settle(tester);
  await tester.enterText(pathField, path);
  await settle(tester);
}

/// The paths that complete the one typed, in order, one after another,
/// and the one highlighted.
({String paths, String? highlighted}) completionsIn(WidgetTester tester) {
  final rows = tester.widgetList<Semantics>(
    find.descendant(
      of: find.byType(NewProjectSheet),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label ?? '').startsWith('~/Codes/'),
      ),
    ),
  );
  return (
    paths: [for (final row in rows) row.properties.label!].join(', '),
    highlighted: rows
        .where((row) => row.properties.selected ?? false)
        .firstOrNull
        ?.properties
        .label,
  );
}

void main() {
  group('Given three folders with no project yet, and the owner\'s five projects,', () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    testWidgets('when you open +, '
        'then New project… follows Bring in…, before Roles and teams.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await tester.tap(plusButton);
      await settle(tester);

      expect(menuLabels(tester), [
        'New chat',
        'New team…',
        'Bring in…',
        'New project…',
        'Roles and teams',
      ]);
    });

    testWidgets(
      'when you open +, '
      'then New project… says it adds a folder from where to manage agents.',
      (tester) async {
        await showAgentsPage(tester, backend);

        await tester.tap(plusButton);
        await settle(tester);

        expect(
          tester.widget<MenuItem>(itemSaying('New project…')).detail,
          'Add a folder from where to manage agents',
        );
      },
    );

    testWidgets('when you choose New project… in +, '
        'then its folder is weather_app, at ~/code/weather_app.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(
        (
          inNewProject('weather_app').evaluate().length,
          inNewProject('~/code/weather_app').evaluate().length,
        ),
        (1, 1),
      );
    });

    testWidgets('when you choose New project… in +, '
        'then its name is weather_app, its folder\'s.', (tester) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(nameIn(tester), 'weather_app');
    });

    testWidgets('when you choose New project… in +, '
        'then orange is picked, the first colour no project holds.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(swatchesIn(tester).picked, 'orange');
    });

    testWidgets('when you choose New project… in +, '
        "then the colours the owner's projects hold say whose they are.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(swatchesIn(tester).held, [
        "Larch's rose",
        "field_notebook's green",
        "herdr's teal",
        "Basalt upkeep's blue",
        "pebble_sync's purple",
      ]);
    });

    testWidgets('when you choose New project… in +, '
        'then its six faces stand in one line.', (tester) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(faceLines(tester), (faces: 6, lines: 1));
    });

    testWidgets('when you choose New project… in +, '
        "then six faces show in orange's five shades.", (tester) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      final faces = facesOf(tester);
      expect(
        (
          faces.length,
          faces.every((face) => face.colors == AvatarPalettes.familyOf(orange)),
        ),
        (6, true),
      );
    });

    testWidgets(
      'when you open its folder, '
      'then it lists the three folders, weather_app checked, and Another folder… after them.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(inNewProject('weather_app'));
        await settle(tester);

        expect(
          [
            for (final item in tester.widgetList<MenuItem>(
              find.byType(MenuItem),
            ))
              '${item.label}${item.chosen ? ' ✓' : ''}',
          ],
          ['weather_app ✓', 'sketchbook', 'dotfiles', 'Another folder…'],
        );
      },
    );

    testWidgets('when you choose sketchbook in its folder\'s list, '
        'then its name follows, sketchbook.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.tap(inNewProject('weather_app'));
      await settle(tester);
      await tester.tap(itemSaying('sketchbook'));
      await settle(tester);

      expect(nameIn(tester), 'sketchbook');
    });

    testWidgets('when you name it Weather and then choose sketchbook, '
        'then it keeps the name you gave it.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.enterText(nameField, 'Weather');
      await tester.tap(inNewProject('weather_app'));
      await settle(tester);
      await tester.tap(itemSaying('sketchbook'));
      await settle(tester);

      expect(nameIn(tester), 'Weather');
    });

    testWidgets(
      'when the mouse rests on the teal swatch, '
      "then its six faces are drawn in teal's shades, each keeping its face.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        final before = [
          for (final face in facesOf(tester)) face.seed,
        ].join(' ');

        await restMouseOn(tester, swatchOf("herdr's teal"));
        await settle(tester);

        final faces = facesOf(tester);
        expect(
          (
            [for (final face in faces) face.seed].join(' '),
            faces.every((face) => face.colors == AvatarPalettes.familyOf(teal)),
          ),
          (before, true),
        );
      },
    );

    testWidgets(
      'when the mouse rests on the teal swatch and leaves the swatches after it, '
      "then its faces are back in orange's shades.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await moveMouseOnto(
          tester,
          swatchOf("herdr's teal"),
          inNewProject('Faces'),
        );

        expect(
          facesOf(
            tester,
          ).every((face) => face.colors == AvatarPalettes.familyOf(orange)),
          isTrue,
        );
      },
    );

    testWidgets(
      'when you click the teal swatch, '
      'then teal is picked, though herdr holds it, and six new faces are drawn in it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        final before = {for (final face in facesOf(tester)) face.seed};

        await tester.tap(swatchOf("herdr's teal"));
        await settle(tester);

        final faces = facesOf(tester);
        expect(
          (
            swatchesIn(tester).picked,
            faces.length,
            faces.any((face) => before.contains(face.seed)),
            faces.every((face) => face.colors == AvatarPalettes.familyOf(teal)),
          ),
          ("herdr's teal", 6, false, true),
        );
      },
    );

    testWidgets(
      'when you name it Weather and create the project, '
      'then the server makes weather_app\'s folder a project named Weather, in orange.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.enterText(nameField, 'Weather');
        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        expect(backend.madeProjects, [
          ('/home/you/code/weather_app', 'Weather', orange),
        ]);
      },
    );

    testWidgets(
      'when you create the project, '
      'then its sheet closes and the rail is in Projects, weather_app open at its foot.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final open = tester
            .widgetList<ProjectRow>(find.byType(ProjectRow))
            .where((row) => row.open)
            .single;
        expect(
          (find.byType(NewProjectSheet).evaluate().length, open.project.name),
          (0, 'weather_app'),
        );
      },
    );

    testWidgets(
      'when you create the project, '
      'then its Overview shows, with no chats yet and New chat ready in its folder.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        expect(
          inChatArea('0 chats · 0 agents · ~/code/weather_app'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when you press Cancel, '
        'then its sheet closes and no project is made.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.tap(buttonSaying('Cancel'));
      await settle(tester);

      expect(
        (
          find.byType(NewProjectSheet).evaluate().length,
          backend.madeProjects.length,
        ),
        (0, 0),
      );
    });

    testWidgets(
      'when you choose Another folder… and type ~/Codes/sk, '
      'then the folders there that start with sk complete it, the first highlighted.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await typePath(tester, '~/Codes/sk');

        expect(completionsIn(tester), (
          paths: '~/Codes/sketches, ~/Codes/skills-demo, ~/Codes/skyline',
          highlighted: '~/Codes/sketches',
        ));
      },
    );

    testWidgets('when you type ~/Codes/sk in Another folder…, '
        'then its name suggests sketches, muted, the folder highlighted.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await typePath(tester, '~/Codes/sk');

      final name = tester.widget<TextField>(nameField);
      expect(
        (name.controller!.text, name.decoration!.hintText),
        ('', 'sketches'),
      );
    });

    testWidgets('when you type ~/Codes/sk in Another folder… and press ↓, '
        'then ~/Codes/skills-demo is highlighted.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);
      await typePath(tester, '~/Codes/sk');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(completionsIn(tester).highlighted, '~/Codes/skills-demo');
    });

    testWidgets(
      'when you type ~/Codes/sk in Another folder… and press Tab, '
      'then the path reads ~/Codes/sketches/, and inks, its own folder, completes it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(tester);

        expect(
          (
            tester.widget<TextField>(pathField).controller!.text,
            completionsIn(tester).paths,
          ),
          ('~/Codes/sketches/', '~/Codes/sketches/inks'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder… and press Enter, '
      'then its folder is sketches, at ~/Codes/sketches, and so is its name.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);

        expect(
          (inNewProject('~/Codes/sketches').evaluate().length, nameIn(tester)),
          (1, 'sketches'),
        );
      },
    );

    testWidgets('when you type ~/Codes/sk in Another folder… and press Escape, '
        'then its folder is weather_app again.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);
      await typePath(tester, '~/Codes/sk');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        (
          inNewProject('~/code/weather_app').evaluate().length,
          find.byType(NewProjectSheet).evaluate().length,
        ),
        (1, 1),
      );
    });

    testWidgets(
      'when you type ~/Codes/nowhere in Another folder… and create the project, '
      "then the sheet stays, its foot saying the server's words in the negative ink.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/nowhere');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final said = tester.widget<Text>(
          inNewProject('no folder at ~/Codes/nowhere'),
        );
        expect(
          said.style!.color,
          Palette.of(tester.element(find.byType(NewProjectSheet))).negative,
        );
      },
    );

    testWidgets(
      'when you type ~/code/herdr, herdr\'s folder, and create the project, '
      'then herdr opens as it is, and no project is added.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/code/herdr');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final open = tester
            .widgetList<ProjectRow>(find.byType(ProjectRow))
            .where((row) => row.open)
            .single;
        expect(
          (open.project, backend.projects.length),
          (Projects.herdr, Projects.all.length),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder… and click ~/Codes/skills-demo, '
      'then its folder is skills-demo, at ~/Codes/skills-demo, and so is its name.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await tester.tap(inNewProject('~/Codes/skills-demo'));
        await settle(tester);

        expect(
          (
            inNewProject('~/Codes/skills-demo').evaluate().length,
            nameIn(tester),
          ),
          (1, 'skills-demo'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, ~/Codes/sky after it while its folders are still read, and press Enter, '
      'then its folder is skyline, the one of those listed that completes it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        backend.completionsWait = true;
        await tester.enterText(pathField, '~/Codes/sky');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        backend.complete();
        await settle(tester);

        expect(
          (inNewProject('~/Codes/skyline').evaluate().length, nameIn(tester)),
          (1, 'skyline'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, ~/Co after it while its folders are still read, and press Enter, '
      'then its folder is ~/Co as typed, and its name Co, none of the folders in Codes.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        backend.completionsWait = true;
        await tester.enterText(pathField, '~/Co');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        backend.complete();
        await settle(tester);

        expect(
          (inNewProject('~/Co').evaluate().length, nameIn(tester)),
          (1, 'Co'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, clear it before its folders are read, and they come, '
      'then no folder completes it, and Create the project cannot be pressed.',
      (tester) async {
        backend.completionsWait = true;
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await tester.enterText(pathField, '');
        backend.complete();
        await settle(tester);

        expect(
          (
            completionsIn(tester).paths,
            tester.widget<Button>(buttonSaying('Create the project')).onPressed,
          ),
          ('', null),
        );
      },
    );

    testWidgets(
      'when you create the project, press Cancel while the server makes it, and it answers once the sheet has gone, '
      'then nothing goes wrong, and the project made opens nowhere.',
      (tester) async {
        final made = Completer<void>();
        backend.makesWait.add(made.future);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await tester.pump();
        await tester.tap(buttonSaying('Cancel'));
        await settle(tester);
        made.complete();
        await settle(tester);
        final thrown = tester.takeException();

        expect(
          (
            thrown,
            inChatArea(
              '0 chats · 0 agents · ~/code/weather_app',
            ).evaluate().length,
          ),
          (null, 0),
        );
      },
    );

    testWidgets(
      'when you create the project and the connection drops before the server answers, '
      "then Create the project can be pressed again, its foot saying the server didn't take it.",
      (tester) async {
        final made = Completer<void>();
        backend.makesWait.add(made.future);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await tester.pump();
        made.completeError(Exception('connection dropped'));
        await settle(tester);
        final reported = tester.takeException();

        expect(
          (
            reported is Exception,
            tester
                    .widget<Button>(buttonSaying('Create the project'))
                    .onPressed !=
                null,
            inNewProject("the server didn't take it").evaluate().length,
          ),
          (true, true, 1),
        );
      },
    );
  });

  testWidgets(
    'Given thirty folders under ~/Codes whose names start with folder, '
    "when you type ~/Codes/folder in New project's Another folder…, "
    'then Create the project stays in the window, with nothing drawn past its room.',
    (tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: ProjectOfYourOwn.chats,
          projects: Projects.all,
          newProjectFolders: ProjectOfYourOwn.folders,
          folders: {
            for (var at = 0; at < 30; at++) '/home/you/Codes/folder-$at',
          },
        ),
      );
      await openNewProject(tester);

      await typePath(tester, '~/Codes/folder');
      final overflow = tester.takeException();

      final window =
          Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(
        (
          overflow,
          window.contains(tester.getCenter(buttonSaying('Create the project'))),
        ),
        (null, true),
      );
    },
  );

  testWidgets(
    'Given thirty folders under ~/Codes, folder-00 to folder-29, '
    "when you type ~/Codes/folder in New project's Another folder… and press ↓ twenty-nine times, "
    'then ~/Codes/folder-29 is highlighted, wholly in sight in the sheet.',
    (tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: ProjectOfYourOwn.chats,
          projects: Projects.all,
          newProjectFolders: ProjectOfYourOwn.folders,
          folders: {
            for (var at = 0; at < 30; at++)
              '/home/you/Codes/folder-${'$at'.padLeft(2, '0')}',
          },
        ),
      );
      await openNewProject(tester);
      await typePath(tester, '~/Codes/folder');

      for (var press = 0; press < 29; press++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
      }
      await settle(tester);

      final row = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '~/Codes/folder-29',
      );
      final room = tester.getRect(
        find.ancestor(of: row, matching: find.byType(Scrollable)).first,
      );
      expect(
        (
          completionsIn(tester).highlighted,
          room.top <= tester.getRect(row).top &&
              tester.getRect(row).bottom <= room.bottom,
        ),
        ('~/Codes/folder-29', true),
      );
    },
  );

  testWidgets(
    'Given New project on the phone, and the keyboard over the foot of its screen, 300 points tall, '
    'when you type ~/Codes/sk in Another folder…, '
    'then Create the project stands above the keyboard, with nothing drawn past its room.',
    (tester) async {
      await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await openNewProject(tester);

      await typePath(tester, '~/Codes/sk');
      final overflow = tester.takeException();

      final keyboardTop =
          tester.view.physicalSize.height / tester.view.devicePixelRatio - 300;
      expect(
        (
          overflow,
          tester.getBottomLeft(buttonSaying('Create the project')).dy <=
              keyboardTop,
        ),
        (null, true),
      );
    },
  );

  testWidgets('Given no folder that has no project yet, '
      'when you choose New project… in +, '
      'then its folder is a path to type.', (tester) async {
    await showAgentsPage(tester, ProjectOfYourOwn.backend(folders: const []));

    await openNewProject(tester);

    expect(
      tester.widget<TextField>(pathField).decoration!.hintText,
      "A folder's path, ~ for your home",
    );
  });

  group('Given the rail in Projects, its projects folded to herdr,', () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    testWidgets('when it shows, '
        'then New project ends the list, after herdr.', (tester) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.herdr.id);

      expect(
        tester.getTopLeft(find.byType(NewProjectRow)).dy,
        greaterThan(
          tester.getBottomLeft(find.widgetWithText(ProjectRow, 'herdr')).dy - 1,
        ),
      );
    });

    testWidgets('when you click New project at its foot, '
        "then New project's sheet opens, on weather_app.", (tester) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.herdr.id);

      await tester.tap(find.byType(NewProjectRow));
      await settle(tester);

      expect(inNewProject('weather_app'), findsOneWidget);
    });
  });

  testWidgets('Given the phone, '
      "when you choose New project… in +'s sheet, "
      "then New project's sheet rises, on weather_app.", (tester) async {
    await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());

    await openNewProject(tester);

    expect(inNewProject('weather_app'), findsOneWidget);
  });

  group("Given +'s menu open,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    Future<void> chooseNewProject(WidgetTester tester) async {
      await showAgentsPage(tester, backend);
      await tester.tap(plusButton);
      await settle(tester);
      await tester.tap(itemSaying('New project…'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('when you choose New project… and half a short motion passes, '
        'then its sheet is growing in, part of it drawn.', (tester) async {
      await chooseNewProject(tester);

      await tester.pump(midMotion);
      final growing = grownOf(tester, find.byType(NewProjectSheet));
      await settle(tester);
      final whole = grownOf(tester, find.byType(NewProjectSheet));

      expect(growing > 0 && growing < whole, isTrue);
    });

    testWidgets("when you choose New project… and motion.md's limit passes, "
        'then its sheet stands whole.', (tester) async {
      await chooseNewProject(tester);

      await tester.pump(motionLimit);
      await tester.pump();
      final atLimit = grownOf(tester, find.byType(NewProjectSheet));
      await settle(tester);
      final whole = grownOf(tester, find.byType(NewProjectSheet));

      expect(atLimit, whole);
    });
  });

  testWidgets("Given reduced motion and +'s menu open, "
      'when you choose New project…, '
      'then the frame its sheet opens in shows it whole.', (tester) async {
    setReducedMotion(tester);
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await tester.tap(plusButton);
    await settle(tester);

    await tester.tap(itemSaying('New project…'));
    await tester.pump();
    await tester.pump();
    final opened = grownOf(tester, find.byType(NewProjectSheet));
    await settle(tester);
    final whole = grownOf(tester, find.byType(NewProjectSheet));

    expect(opened, whole);
  });

  testWidgets(
    "Given three folders with no project yet, and the owner's five projects, on the phone, "
    'when you choose New project… in +, '
    'then five faces stand in one line.',
    (tester) async {
      await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());

      await openNewProject(tester);

      expect(faceLines(tester), (faces: 5, lines: 1));
    },
  );

  group("Given New project's sheet,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    testWidgets(
      'when you click the teal swatch and half a short motion passes, '
      'then the new faces are fading in over the old.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(swatchOf("herdr's teal"));
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, faceRows.last), inExclusiveRange(0, 1));
      },
    );

    testWidgets("when you click the teal swatch and motion.md's limit passes, "
        'then six faces stand, the new ones, whole.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.tap(swatchOf("herdr's teal"));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (facesOf(tester).length, opacityOf(tester, faceRows.last)),
        (6, 1.0),
      );
    });

    testWidgets(
      'when you click the teal swatch under reduced motion and a frame passes, '
      'then six faces stand, the new ones, whole at once.',
      (tester) async {
        setReducedMotion(tester);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(swatchOf("herdr's teal"));
        await tester.pump();
        await tester.pump();

        expect(
          (facesOf(tester).length, opacityOf(tester, faceRows.last)),
          (6, 1.0),
        );
      },
    );
  });
}
