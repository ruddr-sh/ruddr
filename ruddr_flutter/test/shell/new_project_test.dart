import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/new_project.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/chat_menu.dart';
import '../support/corners.dart' show cornerIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/system.dart';
import '../support/templates.dart';
import '../support/buttons.dart';
import 'projects_rail_test.dart' show showView;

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

/// Chooses Another folder… in the folder's list.
Future<void> chooseAnotherFolder(WidgetTester tester) async {
  await tester.tap(inNewProject('weather_app'));
  await settle(tester);
  await tester.tap(itemSaying('Another folder…'));
  await settle(tester);
}

/// Chooses Another folder… in the folder's list, and types [path] in it.
Future<void> typePath(WidgetTester tester, String path) async {
  await chooseAnotherFolder(tester);
  await tester.enterText(pathField, path);
  await settle(tester);
}

/// Types [text] with no click first, in whichever field has the keys.
Future<void> typeWhereTheKeysAre(WidgetTester tester, String text) async {
  tester.testTextInput.enterText(text);
  await settle(tester);
}

/// Presses [key], and lets what it starts end.
Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await settle(tester);
}

/// What the path Another folder… holds reads.
String pathIn(WidgetTester tester) =>
    tester.widget<TextField>(pathField).controller!.text;

/// Starts the app on [backend] with the rail in Projects beside an open
/// chat, and writes [draft] in its composer, which then has the keys.
Future<void> draftBesideProjects(
  WidgetTester tester,
  FakeBackend backend,
  String draft,
) async {
  await showAgentsPage(tester, backend);
  await showView(tester, 'Projects');
  await showChat(tester, ChatState.designPages.id);
  await writeInComposer(tester, draft);
  await settle(tester);
}

/// The draft the open chat's composer holds.
String draftIn(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.text;

/// The colour of the line around the path Another folder… holds.
Color pathLine(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.ancestor(of: pathField, matching: find.byType(DecoratedBox)).first,
  );
  return ((box.decoration as BoxDecoration).border! as Border).top.color;
}

/// The path of the folder that ends in Tab.
String tabbedPath(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.ancestor(of: inNewProject('Tab'), matching: find.byType(Row)),
        matching: find.byType(Text),
      ),
    )
    .map((text) => text.data!)
    .firstWhere((words) => words != 'Tab');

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

/// The words each item of the menu that shows says, in order, the chosen
/// one checked.
List<String> checkedLabels(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    '${item.label}${item.chosen ? ' ✓' : ''}',
];

/// The ink [text] is drawn in.
Color? inkOf(WidgetTester tester, Finder text) =>
    tester.widget<Text>(text).style?.color;

/// The line of New project's folder that shows [words].
Finder folderLine(String words) =>
    find.ancestor(of: inNewProject(words), matching: find.byType(Row)).first;

/// The face in New project's folder, beside [words].
Finder faceBeside(String words) =>
    find.descendant(of: folderLine(words), matching: find.byType(Avatar));

/// The folder's icon in New project's folder, beside [words].
Finder folderIconBeside(String words) => find.descendant(
  of: folderLine(words),
  matching: find.byWidgetPredicate(
    (widget) => widget is Glyph && widget.data == Glyphs.folder,
  ),
);

/// The seeds of the faces in New project's row of them.
Set<String> seedsInFaces(WidgetTester tester) => {
  for (final face in tester.widget<Row>(faceRows.last).children)
    (face as Avatar).seed,
};

/// How high [face] stands every half second, as a whole beat of its rise
/// and fall passes.
Future<List<double>> risesOver(WidgetTester tester, Finder face) async {
  const step = Duration(milliseconds: 500);
  final rises = <double>[];
  for (
    var passed = Duration.zero;
    passed <= Motion.full.bob * 2;
    passed += step
  ) {
    await tester.pump(step);
    rises.add(riseOf(tester, face));
  }
  return rises;
}

/// How [rises] change from each to the next.
List<double> changesIn(List<double> rises) => [
  for (var i = 1; i < rises.length; i++) rises[i] - rises[i - 1],
];

/// Whether [rises] go up somewhere, and down somewhere.
bool rose(List<double> rises) => changesIn(rises).any((change) => change > 0);
bool fell(List<double> rises) => changesIn(rises).any((change) => change < 0);

/// Whether [rises] stand still where a still face rests.
bool stillIn(List<double> rises) => rises.every((rise) => rise == 0);

/// Lets New project's folders be on their way half a second, after which
/// it says so (L100's hold), and lets the words come in.
Future<void> waitOutTheHold(WidgetTester tester) async {
  await tester.pump(onItsWayAfter);
  await settle(tester);
}

/// The chevron that opens New project's folder list.
Finder get folderChevron => find.descendant(
  of: find.byType(NewProjectSheet),
  matching: findGlyph(Glyphs.chevronDown),
);

/// Lets the folders [looked] holds back come: their answer lands as one
/// pump ends, and the next draws it.
Future<void> letCome(WidgetTester tester, Completer<void> looked) async {
  looked.complete();
  await tester.pump();
  await tester.pump();
}

/// How tall the line of New project's folder that shows [words] is.
double lineHeight(WidgetTester tester, String words) =>
    tester.getSize(folderLine(words)).height;

/// Whether [opacity] is between none and whole, as midway through a fade.
bool fading(double opacity) => opacity > 0 && opacity < 1;

/// What the folders' rows open in, in New project's open list.
Finder get foldersFold => find
    .ancestor(of: itemSaying('weather_app'), matching: find.byType(Fold))
    .first;

/// How far the folders' rows in New project's open list have opened, of
/// their height.
double foldersOpened(WidgetTester tester) =>
    tester.getSize(foldersFold).height /
    tester
        .getSize(
          find.descendant(of: foldersFold, matching: find.byType(Column)).first,
        )
        .height;

void main() {
  group('Given three folders with no project yet, and the owner\'s five projects,', () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    testWidgets("when you click Projects' +, "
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

    testWidgets("when you click Projects' +, "
        'then its name is weather_app, its folder\'s.', (tester) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(nameIn(tester), 'weather_app');
    });

    testWidgets("when you click Projects' +, "
        'then orange is picked, the first colour no project holds.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(swatchesIn(tester).picked, 'orange');
    });

    testWidgets("when you click Projects' +, "
        "then the colours the owner's projects hold say whose they are.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(swatchesIn(tester).held, [
        "Larch's rose",
        "field_notebook's green",
        "kestrel's teal",
        "Basalt upkeep's blue",
        "pebble_sync's purple",
      ]);
    });

    testWidgets("when you click Projects' +, "
        'then its six faces stand in one line.', (tester) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      expect(faceLines(tester), (faces: 6, lines: 1));
    });

    testWidgets("when you click Projects' +, "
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

        expect(checkedLabels(tester), [
          'weather_app ✓',
          'sketchbook',
          'dotfiles',
          'Another folder…',
        ]);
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

        await restMouseOn(tester, swatchOf("kestrel's teal"));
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
          swatchOf("kestrel's teal"),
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
      'then teal is picked, though kestrel holds it, and six new faces are drawn in it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        final before = {for (final face in facesOf(tester)) face.seed};

        await tester.tap(swatchOf("kestrel's teal"));
        await settle(tester);

        final faces = facesOf(tester);
        expect(
          (
            swatchesIn(tester).picked,
            faces.length,
            faces.any((face) => before.contains(face.seed)),
            faces.every((face) => face.colors == AvatarPalettes.familyOf(teal)),
          ),
          ("kestrel's teal", 6, false, true),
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

    testWidgets('when you create the project, '
        'then its Overview shows, with no chats yet, at its folder.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.tap(buttonSaying('Create the project'));
      await settle(tester);

      expect(
        inChatArea('0 chats · 0 agents · ~/code/weather_app'),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you press Cancel, '
      'then its sheet goes back up at its full size each frame until it has gone (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        final rest = tester.getRect(find.byType(NewProjectSheet));

        await tester.tap(buttonSaying('Cancel'));
        final going = await eachFrame(
          tester,
          motionLimit,
          () => find.byType(NewProjectSheet).evaluate().isEmpty
              ? null
              : tester.getRect(find.byType(NewProjectSheet)),
        );

        // Seen going back up, frame by frame, before it goes.
        expect(going.nonNulls, hasLength(greaterThan(1)));
        expect([
          for (final rect in going.nonNulls) rect.height,
        ], everyElement(moreOrLessEquals(rest.height)));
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

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, '
      "then the highlighted ~/Codes/sketches takes its list's corners less how far in from the list's edge it stands.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await typePath(tester, '~/Codes/sk');

        final sketches = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.selected == true &&
              widget.properties.label == '~/Codes/sketches',
        );
        final (:corner, :inset) = cornerIn(
          tester,
          find.descendant(of: sketches, matching: find.byType(DecoratedBox)),
          find
              .ancestor(
                of: sketches,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is DecoratedBox &&
                      widget.decoration is BoxDecoration &&
                      (widget.decoration as BoxDecoration).borderRadius ==
                          BorderRadius.circular(Radii.card),
                ),
              )
              .first,
        );
        expect(corner, Radii.inside(Radii.card, inset));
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

    testWidgets(
      'when you type ~/Codes/sketches in Another folder… and press Enter, '
      'then its folder is sketches, at ~/Codes/sketches, and so is its name.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sketches');

        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (inNewProject('~/Codes/sketches').evaluate().length, nameIn(tester)),
          (1, 'sketches'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sketches/ in Another folder…, a slash at its end, and press Enter, '
      'then its folder is sketches, at ~/Codes/sketches, and so is its name (L615).',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sketches/');

        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (inNewProject('~/Codes/sketches').evaluate().length, nameIn(tester)),
          (1, 'sketches'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, press Tab and press Enter, '
      'then its folder is sketches, at ~/Codes/sketches, and so is its name (L615).',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (inNewProject('~/Codes/sketches').evaluate().length, nameIn(tester)),
          (1, 'sketches'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, press Tab twice and press Enter, '
      'then its folder is inks, at ~/Codes/sketches/inks, and so is its name.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (
            inNewProject('~/Codes/sketches/inks').evaluate().length,
            nameIn(tester),
          ),
          (1, 'inks'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/sketches/ in Another folder…, press ↓ and press Enter, '
      'then its folder is inks, at ~/Codes/sketches/inks, and so is its name.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sketches/');

        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (
            inNewProject('~/Codes/sketches/inks').evaluate().length,
            nameIn(tester),
          ),
          (1, 'inks'),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/ in Another folder…, '
      'then its folders complete it, the first ending in Tab and none highlighted, and its name suggests Codes (L615).',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await typePath(tester, '~/Codes/');

        expect(
          (
            completionsIn(tester),
            tabbedPath(tester),
            tester.widget<TextField>(nameField).decoration!.hintText,
          ),
          (
            (
              paths: '~/Codes/sketches, ~/Codes/skills-demo, ~/Codes/skyline',
              highlighted: null,
            ),
            '~/Codes/sketches',
            'Codes',
          ),
        );
      },
    );

    testWidgets('when you type ~/Codes/ in Another folder… and press ↓, '
        'then ~/Codes/sketches, the first, is highlighted.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);
      await typePath(tester, '~/Codes/');

      await press(tester, LogicalKeyboardKey.arrowDown);

      expect(completionsIn(tester).highlighted, '~/Codes/sketches');
    });

    testWidgets('when you type ~/Codes/ in Another folder… and press ↑, '
        'then ~/Codes/skyline, the last, is highlighted.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);
      await typePath(tester, '~/Codes/');

      await press(tester, LogicalKeyboardKey.arrowUp);

      expect(completionsIn(tester).highlighted, '~/Codes/skyline');
    });

    testWidgets(
      'when you type ~/Codes/sk in Another folder…, ~/Codes/s after it, and press ↓ before its folders come, '
      'then ~/Codes/skills-demo stays highlighted as they come.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        backend.completionsWait = true;
        await tester.enterText(pathField, '~/Codes/s');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        backend.complete();
        await settle(tester);

        expect(completionsIn(tester).highlighted, '~/Codes/skills-demo');
      },
    );

    testWidgets(
      'when you type ~/Codes/sketches/ in Another folder… and create the project, '
      "then the project open at the rail's foot is at ~/Codes/sketches (L615).",
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sketches/');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final open = tester
            .widgetList<ProjectRow>(find.byType(ProjectRow))
            .where((row) => row.open)
            .single;
        expect(open.project.folder, '/home/you/Codes/sketches');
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
      'when you type ~/Codes/nowhere in Another folder…, where no folder is, and create the project, '
      'then the sheet stays, its foot saying there is no folder at ~/Codes/nowhere yet in the muted ink.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/nowhere');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final said = tester.widget<Text>(
          inNewProject('No folder at ~/Codes/nowhere yet'),
        );
        expect(
          said.style!.color,
          Palette.of(tester.element(find.byType(NewProjectSheet))).ink3,
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/nowhere in Another folder…, where no folder is, and create the project, '
      'then its button offers to create the folder and project, and no project is made yet.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/nowhere');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        expect(
          [
            buttonSaying('Create the folder and project').evaluate().length,
            buttonSaying('Create the project').evaluate().length,
            backend.foldersMade,
            backend.projects.length,
          ],
          [1, 0, isEmpty, Projects.all.length],
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/nowhere in Another folder…, where no folder is, create the project, and then create the folder and project, '
      'then the server makes the folder, and its project opens at the rail\'s foot, at ~/Codes/nowhere.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/nowhere');
        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        await tester.tap(buttonSaying('Create the folder and project'));
        await settle(tester);

        final open = tester
            .widgetList<ProjectRow>(find.byType(ProjectRow))
            .where((row) => row.open)
            .single;
        expect(
          [backend.foldersMade, open.project.folder],
          [
            ['/home/you/Codes/nowhere'],
            '/home/you/Codes/nowhere',
          ],
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/nowhere in Another folder…, where no folder is, create the project, and then type ~/Codes/sk, '
      'then its button is Create the project again, and its foot tells of the colour.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/nowhere');
        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        await tester.enterText(pathField, '~/Codes/sk');
        await settle(tester);

        expect(
          (
            buttonSaying('Create the project').evaluate().length,
            buttonSaying('Create the folder and project').evaluate().length,
            inNewProject(
              'The colour of the project is used by its avatars and can be changed later.',
            ).evaluate().length,
          ),
          (1, 0, 1),
        );
      },
    );

    testWidgets(
      'when you type ~/Codes/plan/app, a folder the server can\'t make as a file is in its way, create the project, and then create the folder and project, '
      "then the sheet stays, its foot saying why in the negative ink, and no project is made.",
      (tester) async {
        backend.foldersUnmade['/home/you/Codes/plan/app'] = 'Not a directory';
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/Codes/plan/app');
        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        await tester.tap(buttonSaying('Create the folder and project'));
        await settle(tester);

        final said = tester.widget<Text>(
          inNewProject(
            "couldn't make a folder at ~/Codes/plan/app: Not a directory",
          ),
        );
        expect(
          [said.style!.color, backend.foldersMade, backend.projects.length],
          [
            Palette.of(tester.element(find.byType(NewProjectSheet))).negative,
            isEmpty,
            Projects.all.length,
          ],
        );
      },
    );

    testWidgets(
      'when you type ~/code/kestrel, kestrel\'s folder, and create the project, '
      'then kestrel opens as it is, and no project is added.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await typePath(tester, '~/code/kestrel');

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        final open = tester
            .widgetList<ProjectRow>(find.byType(ProjectRow))
            .where((row) => row.open)
            .single;
        expect(
          (open.project, backend.projects.length),
          (Projects.kestrel, Projects.all.length),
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
      'when you create the project, the server makes it, and its answer is lost on the way, '
      "then Create the project can't be pressed as it goes again, nothing saying it wasn't taken (A338).",
      (tester) async {
        backend.answersLost.add(Future.value());
        backend.answersHeld.add(Completer<void>().future);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);

        expect(
          (
            asked: backend.madeProjects.length,
            pressable:
                tester
                    .widget<Button>(buttonSaying('Create the project'))
                    .onPressed !=
                null,
            notTaken: inNewProject(
              "the server didn't take it",
            ).evaluate().length,
          ),
          (asked: 2, pressable: false, notTaken: 0),
        );
      },
    );

    testWidgets(
      'when you create the project, the server makes it, its answer is lost on the way, and its answer to it sent again comes, '
      'then the project the server made once opens (A338).',
      (tester) async {
        final answered = Completer<void>();
        backend.answersLost.add(Future.value());
        backend.answersHeld.add(answered.future);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(buttonSaying('Create the project'));
        await settle(tester);
        answered.complete();
        await settle(tester);

        expect(
          (
            made: backend.projects
                .where((project) => project.name == 'weather_app')
                .length,
            opened: inChatArea(
              '0 chats · 0 agents · ~/code/weather_app',
            ).evaluate().length,
          ),
          (made: 1, opened: 1),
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
      "when you click Projects' +, "
      'then its folder is a path to type.', (tester) async {
    await showAgentsPage(tester, ProjectOfYourOwn.backend(folders: const []));

    await openNewProject(tester);

    expect(
      tester.widget<TextField>(pathField).decoration!.hintText,
      "A folder's path, ~ for your home",
    );
  });

  testWidgets(
    'Given ~/Codes/quay and ~/Codes/quay-lib, and ~/Codes/quay-l typed in New project\'s Another folder…, '
    'when you take its last two characters back and press Enter, '
    'then its folder is quay, typed whole, never quay-lib.',
    (tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: ProjectOfYourOwn.chats,
          projects: Projects.all,
          newProjectFolders: ProjectOfYourOwn.folders,
          folders: const {'/home/you/Codes/quay', '/home/you/Codes/quay-lib'},
        ),
      );
      await openNewProject(tester);
      await typePath(tester, '~/Codes/quay-l');

      await tester.enterText(pathField, '~/Codes/quay');
      await settle(tester);
      await press(tester, LogicalKeyboardKey.enter);

      expect(
        (inNewProject('~/Codes/quay').evaluate().length, nameIn(tester)),
        (1, 'quay'),
      );
    },
  );

  group(
    "Given the rail in Projects, and a draft in the open chat's composer, which has the keys,",
    () {
      testWidgets(
        'when you choose Another folder… in New project and type ~/Codes/sk with no click first, '
        'then the path takes it, and the composer keeps its draft (L615).',
        (tester) async {
          await draftBesideProjects(
            tester,
            ProjectOfYourOwn.backend(),
            'A draft.',
          );
          await openNewProject(tester);

          await chooseAnotherFolder(tester);
          await typeWhereTheKeysAre(tester, '~/Codes/sk');

          expect((pathIn(tester), draftIn(tester)), ('~/Codes/sk', 'A draft.'));
        },
      );

      testWidgets(
        'when you open New project with no folder to offer and type ~/Codes/sk with no click first, '
        'then the path takes it, and the composer keeps its draft (L615).',
        (tester) async {
          await draftBesideProjects(
            tester,
            ProjectOfYourOwn.backend(folders: const []),
            'A draft.',
          );

          await openNewProject(tester);
          await typeWhereTheKeysAre(tester, '~/Codes/sk');

          expect((pathIn(tester), draftIn(tester)), ('~/Codes/sk', 'A draft.'));
        },
      );

      testWidgets(
        'when you type a path in Another folder…, press Escape, choose Another folder… again and type ~/Codes/sky with no click first, '
        'then the path reads ~/Codes/sky, and the composer keeps its draft (L615).',
        (tester) async {
          await draftBesideProjects(
            tester,
            ProjectOfYourOwn.backend(),
            'A draft.',
          );
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sk');
          await press(tester, LogicalKeyboardKey.escape);
          await chooseAnotherFolder(tester);
          await typeWhereTheKeysAre(tester, '~/Codes/sky');

          expect(
            (pathIn(tester), draftIn(tester)),
            ('~/Codes/sky', 'A draft.'),
          );
        },
      );
    },
  );

  testWidgets("Given a project's Overview, with no field in it, "
      'when you choose Another folder… in New project and type ~/Codes/sk with no click first, '
      'then the path takes it (L615).', (tester) async {
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await showProject(tester, Projects.kestrel.id);
    await openNewProject(tester);

    await chooseAnotherFolder(tester);
    await typeWhereTheKeysAre(tester, '~/Codes/sk');

    expect(pathIn(tester), '~/Codes/sk');
  });

  group("Given a path typed in New project's Another folder…,", () {
    testWidgets(
      'when a press in Name takes the keys from it and half a short motion passes, '
      'then its ring is fading out to the line of a field.',
      (tester) async {
        await showAgentsPage(tester, ProjectOfYourOwn.backend());
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        final ringed = pathLine(tester);
        await tester.tap(nameField);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = pathLine(tester);
        await settle(tester);

        final palette = paletteOf(tester, nameField);
        expect(
          (
            ringed == palette.accent,
            midway != palette.accent && midway != palette.line2,
            pathLine(tester) == palette.line2,
          ),
          (true, true, true),
        );
      },
    );

    testWidgets(
      'when a press in Name takes the keys from it and a press in it takes them back, '
      'then it has its ring, in the accent.',
      (tester) async {
        await showAgentsPage(tester, ProjectOfYourOwn.backend());
        await openNewProject(tester);
        await typePath(tester, '~/Codes/sk');

        await tester.tap(nameField);
        await settle(tester);
        await tester.tap(pathField);
        await settle(tester);

        expect(pathLine(tester), paletteOf(tester, pathField).accent);
      },
    );
  });

  group('Given the rail in Projects on kestrel,', () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    testWidgets(
      'when you click kestrel at the foot, unfolding the projects, '
      'then the list ends at pebble_sync, its last project, with no New project under it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);

        await tester.tap(find.widgetWithText(ProjectRow, 'kestrel'));
        await settle(tester);

        expect(
          (
            last: tester
                .widgetList<ProjectRow>(find.byType(ProjectRow))
                .last
                .project
                .name,
            newProject: find
                .descendant(
                  of: find.byType(ProjectList),
                  matching: find.text('New project'),
                )
                .evaluate()
                .length,
          ),
          (last: 'pebble_sync', newProject: 0),
        );
      },
    );
  });

  testWidgets('Given the phone, '
      "when you tap Projects' +, "
      "then New project's sheet rises, on weather_app.", (tester) async {
    await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());

    await openNewProject(tester);

    expect(inNewProject('weather_app'), findsOneWidget);
  });

  group('Given the rail in Projects,', () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    Future<void> clickPlus(WidgetTester tester) async {
      await showAgentsPage(tester, backend);
      await showView(tester, 'Projects');
      await tester.tap(plusButton);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('when you click its + and half a short motion passes, '
        'then its sheet is growing in, part of it drawn.', (tester) async {
      await clickPlus(tester);

      await tester.pump(midMotion);
      final growing = grownOf(tester, find.byType(NewProjectSheet));
      await settle(tester);
      final whole = grownOf(tester, find.byType(NewProjectSheet));

      expect(growing > 0 && growing < whole, isTrue);
    });

    testWidgets("when you click its + and motion.md's limit passes, "
        'then its sheet stands whole.', (tester) async {
      await clickPlus(tester);

      await tester.pump(motionLimit);
      await tester.pump();
      final atLimit = grownOf(tester, find.byType(NewProjectSheet));
      await settle(tester);
      final whole = grownOf(tester, find.byType(NewProjectSheet));

      expect(atLimit, whole);
    });
  });

  testWidgets('Given reduced motion and the rail in Projects, '
      'when you click its +, '
      'then the frame its sheet opens in shows it whole.', (tester) async {
    setReducedMotion(tester);
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await showView(tester, 'Projects');

    await tester.tap(plusButton);
    await tester.pump();
    await tester.pump();
    final opened = grownOf(tester, find.byType(NewProjectSheet));
    await settle(tester);
    final whole = grownOf(tester, find.byType(NewProjectSheet));

    expect(opened, whole);
  });

  testWidgets(
    "Given three folders with no project yet, and the owner's five projects, on the phone, "
    "when you tap Projects' +, "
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

    testWidgets('when it opens, '
        'then Create the project stands on the ink with round ends, as Send.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend);

      await openNewProject(tester);

      final create = buttonSaying('Create the project');
      expect(faceOf(tester, create), inkFace(paletteOf(tester, create)));
    });

    testWidgets(
      'when you click the teal swatch and half a short motion passes, '
      'then the new faces are fading in over the old.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await tester.tap(swatchOf("kestrel's teal"));
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, faceRows.last), inExclusiveRange(0, 1));
      },
    );

    testWidgets("when you click the teal swatch and motion.md's limit passes, "
        'then six faces stand, the new ones, whole.', (tester) async {
      await showAgentsPage(tester, backend);
      await openNewProject(tester);

      await tester.tap(swatchOf("kestrel's teal"));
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

        await tester.tap(swatchOf("kestrel's teal"));
        await tester.pump();
        await tester.pump();

        expect(
          (facesOf(tester).length, opacityOf(tester, faceRows.last)),
          (6, 1.0),
        );
      },
    );
  });

  group(
    "Given three folders with no project yet, on their way from a server slow to look for them, and the owner's five projects,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets("when you click Projects' + and motion.md's limit passes, "
          'then its folder says nothing yet, and no face works in it.', (
        tester,
      ) async {
        backend.foldersWait.add(Completer<void>().future);
        await showAgentsPage(tester, backend);

        await showView(tester, 'Projects');

        await tester.tap(plusButton);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            inNewProject('Looking for your repositories…').evaluate().length,
            facesOf(tester).length,
          ),
          (0, 6),
        );
      });

      testWidgets(
        "when you click Projects' + and they come within motion.md's limit, "
        'then its folder never says "Looking for your repositories…" on its way to weather_app.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);

          await showView(tester, 'Projects');

          await tester.tap(plusButton);
          final said = <int>[];
          Future<void> look(Duration passing) async {
            await tester.pump(passing);
            said.add(
              inNewProject('Looking for your repositories…').evaluate().length,
            );
          }

          await look(Duration.zero);
          await look(motionLimit);
          await letCome(tester, looked);
          for (var step = 0; step < 8; step++) {
            await look(midMotion);
          }
          await settle(tester);

          expect(said, everyElement(0));
          expect(inNewProject('weather_app'), findsOneWidget);
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes and half a short motion more, "
        'then "Looking for your repositories…" is fading in.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);

          await showView(tester, 'Projects');

          await tester.tap(plusButton);
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await tester.pump(midMotion);

          expect(
            fading(
              opacityOf(tester, inNewProject('Looking for your repositories…')),
            ),
            isTrue,
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes and motion.md's limit more, "
        'then "Looking for your repositories…" stands whole.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);

          await showView(tester, 'Projects');

          await tester.tap(plusButton);
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            opacityOf(tester, inNewProject('Looking for your repositories…')),
            1.0,
          );
        },
      );

      testWidgets(
        "when you click Projects' + under reduced motion, half a second passes and a frame more, "
        'then "Looking for your repositories…" stands whole.',
        (tester) async {
          setReducedMotion(tester);
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);

          await showView(tester, 'Projects');

          await tester.tap(plusButton);
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await tester.pump();

          expect(
            opacityOf(tester, inNewProject('Looking for your repositories…')),
            1.0,
          );
        },
      );

      testWidgets("when you click Projects' + and half a second passes, "
          'then its folder says "Looking for your repositories…", muted.', (
        tester,
      ) async {
        backend.foldersWait.add(Completer<void>().future);
        await showAgentsPage(tester, backend);

        await openNewProject(tester);
        await waitOutTheHold(tester);

        expect(
          inkOf(tester, inNewProject('Looking for your repositories…')),
          Palette.of(tester.element(find.byType(NewProjectSheet))).ink3,
        );
      });

      testWidgets(
        "when you click Projects' + and half a second passes, "
        'then one of its faces stands beside the words, rising and falling.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);

          await openNewProject(tester);
          await waitOutTheHold(tester);
          final face = faceBeside('Looking for your repositories…');
          final rises = await risesOver(tester, face);

          expect(
            (
              seedsInFaces(tester).contains(tester.widget<Avatar>(face).seed),
              rose(rises),
              fell(rises),
            ),
            (true, true, true),
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes and they come, "
        "then the folder's icon stands where the face stood.",
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          final face = tester.getCenter(
            faceBeside('Looking for your repositories…'),
          );
          final faceLine = tester.getCenter(
            folderLine('Looking for your repositories…'),
          );

          looked.complete();
          await settle(tester);
          final icon = tester.getCenter(folderIconBeside('weather_app'));
          final iconLine = tester.getCenter(folderLine('weather_app'));

          expect(icon.dx, moreOrLessEquals(face.dx));
          expect(
            icon.dy - iconLine.dy,
            moreOrLessEquals(face.dy - faceLine.dy),
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes and they come, "
        'then weather_app is chosen where the words stood, at ~/code/weather_app.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          final words = tester
              .getTopLeft(inNewProject('Looking for your repositories…'))
              .dx;

          looked.complete();
          await settle(tester);

          expect(
            (
              inNewProject('Looking for your repositories…').evaluate().length,
              tester.getTopLeft(inNewProject('weather_app')).dx,
              inNewProject('~/code/weather_app').evaluate().length,
            ),
            (0, words, 1),
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes, they come and half a short motion passes, "
        'then the words are fading out as weather_app fades in over them.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await letCome(tester, looked);
          await tester.pump(midMotion);

          expect(
            (
              fading(
                opacityOf(
                  tester,
                  inNewProject('Looking for your repositories…'),
                ),
              ),
              fading(opacityOf(tester, inNewProject('weather_app'))),
            ),
            (true, true),
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes, they come and motion.md's limit passes, "
        'then weather_app stands whole, and the words are gone.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await letCome(tester, looked);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            (
              opacityOf(tester, inNewProject('weather_app')),
              inNewProject('Looking for your repositories…').evaluate().length,
            ),
            (1.0, 0),
          );
        },
      );

      testWidgets(
        "when you click Projects' + under reduced motion, half a second passes, they come and a frame passes, "
        'then weather_app stands whole, and the words are gone.',
        (tester) async {
          setReducedMotion(tester);
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await letCome(tester, looked);

          expect(
            (
              opacityOf(tester, inNewProject('weather_app')),
              inNewProject('Looking for your repositories…').evaluate().length,
            ),
            (1.0, 0),
          );
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes, they come and half a short motion passes, "
        "then its folder's line is growing from the words' height to weather_app's two lines.",
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          final words = lineHeight(tester, 'Looking for your repositories…');

          await letCome(tester, looked);
          await tester.pump(midMotion);
          final growing = lineHeight(tester, 'weather_app');
          await settle(tester);
          final grown = lineHeight(tester, 'weather_app');

          expect(words < growing && growing < grown, isTrue);
        },
      );

      testWidgets(
        "when you click Projects' +, half a second passes, they come and motion.md's limit passes, "
        "then its folder's line stands as tall as weather_app's two lines.",
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await letCome(tester, looked);
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = lineHeight(tester, 'weather_app');
          await settle(tester);
          final grown = lineHeight(tester, 'weather_app');

          expect(atLimit, grown);
        },
      );

      testWidgets(
        "when you click Projects' + under reduced motion, half a second passes, they come and a frame passes, "
        "then its folder's line stands as tall as weather_app's two lines.",
        (tester) async {
          setReducedMotion(tester);
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await letCome(tester, looked);
          final drawn = lineHeight(tester, 'weather_app');
          await settle(tester);
          final grown = lineHeight(tester, 'weather_app');

          expect(drawn, grown);
        },
      );

      testWidgets(
        "when you click Projects' + under reduced motion and half a second passes, "
        'then the face beside "Looking for your repositories…" holds still in its ring.',
        (tester) async {
          setReducedMotion(tester);
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);

          await openNewProject(tester);
          await waitOutTheHold(tester);
          final face = faceBeside('Looking for your repositories…');
          final rises = await risesOver(tester, face);

          expect(
            (stillIn(rises), opacityOf(tester, inkRingOn(tester, face))),
            (true, 1.0),
          );
        },
      );

      testWidgets(
        'when half a second passes and you open its folder, '
        'then "Looking for your repositories…" stands above Another folder…, and nothing else.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);

          expect(menuLabels(tester), [
            'Looking for your repositories…',
            'Another folder…',
          ]);
        },
      );

      testWidgets(
        'when half a second passes and you open its folder, '
        'then the face beside "Looking for your repositories…" in it rises and falls.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);
          final rises = await risesOver(
            tester,
            find.descendant(
              of: itemSaying('Looking for your repositories…'),
              matching: find.byType(Avatar),
            ),
          );

          expect((rose(rises), fell(rises)), (true, true));
        },
      );

      testWidgets(
        'when half a second passes, you open its folder, they come and half a short motion passes, '
        'then the three folders are opening in place, above Another folder….',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);

          await letCome(tester, looked);
          await tester.pump(midMotion);

          expect(
            (
              fading(foldersOpened(tester)),
              tester.getRect(foldersFold).bottom <=
                  tester.getTopLeft(itemSaying('Another folder…')).dy,
            ),
            (true, true),
          );
        },
      );

      testWidgets(
        "when half a second passes, you open its folder, they come and motion.md's limit passes, "
        'then it lists the three folders whole, weather_app checked, and Another folder… after them.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);

          await letCome(tester, looked);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(foldersOpened(tester), 1.0);
          expect(checkedLabels(tester), [
            'weather_app ✓',
            'sketchbook',
            'dotfiles',
            'Another folder…',
          ]);
        },
      );

      testWidgets(
        'when half a second passes, you open its folder under reduced motion, they come and a frame passes, '
        'then it lists the three folders whole, weather_app checked, and Another folder… after them.',
        (tester) async {
          setReducedMotion(tester);
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);

          await letCome(tester, looked);

          expect(foldersOpened(tester), 1.0);
          expect(checkedLabels(tester), [
            'weather_app ✓',
            'sketchbook',
            'dotfiles',
            'Another folder…',
          ]);
        },
      );

      testWidgets('when you type ~/Codes/sk in Another folder… and they come, '
          'then the path stays as you typed it.', (tester) async {
        final looked = Completer<void>();
        backend.foldersWait.add(looked.future);
        await showAgentsPage(tester, backend);
        await openNewProject(tester);
        await tester.tap(folderChevron);
        await settle(tester);
        await tester.tap(itemSaying('Another folder…'));
        await settle(tester);
        await tester.enterText(pathField, '~/Codes/sk');
        await settle(tester);

        looked.complete();
        await settle(tester);

        expect(
          tester.widget<TextField>(pathField).controller!.text,
          '~/Codes/sk',
        );
      });

      testWidgets(
        "when you click Projects' + and the server fails to look for them, "
        'then its folder says "Couldn\'t look for your repositories", muted.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          looked.completeError(TimeoutException('projectFolders'));
          await settle(tester);

          expect(
            inkOf(tester, inNewProject("Couldn't look for your repositories")),
            Palette.of(tester.element(find.byType(NewProjectSheet))).ink3,
          );
        },
      );

      testWidgets(
        'when the server fails to look for them and you open its folder, '
        'then "Couldn\'t look for your repositories" stands above Another folder…, and nothing else.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          looked.completeError(TimeoutException('projectFolders'));
          await settle(tester);

          await tester.tap(inNewProject("Couldn't look for your repositories"));
          await settle(tester);

          expect(menuLabels(tester), [
            "Couldn't look for your repositories",
            'Another folder…',
          ]);
        },
      );

      testWidgets(
        'when the server refuses to look for them while hc is unavailable and you open its folder, '
        'then the line above Another folder… says why: hc is unavailable.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          looked.completeError(
            const Refused('hc is unavailable', passes: true),
          );
          await settle(tester);

          await tester.tap(inNewProject("Couldn't look for your repositories"));
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.text('hc is unavailable'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the server fails to look for them, you open its folder, and click "Couldn\'t look for your repositories" as it answers again, '
        'then its folder lists the three, above Another folder….',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          looked.completeError(TimeoutException('projectFolders'));
          await settle(tester);
          await tester.tap(inNewProject("Couldn't look for your repositories"));
          await settle(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.text("Couldn't look for your repositories"),
            ),
          );
          await settle(tester);

          expect(menuLabels(tester), [
            'weather_app',
            'sketchbook',
            'dotfiles',
            'Another folder…',
          ]);
        },
      );

      testWidgets(
        'when the server fails to look for them and you choose Another folder… in its folder, '
        'then its folder is a path to type.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          looked.completeError(TimeoutException('projectFolders'));
          await settle(tester);

          await tester.tap(inNewProject("Couldn't look for your repositories"));
          await settle(tester);
          await tester.tap(itemSaying('Another folder…'));
          await settle(tester);

          expect(
            tester.widget<TextField>(pathField).decoration!.hintText,
            "A folder's path, ~ for your home",
          );
        },
      );
    },
  );

  group(
    'Given three folders with no project yet, on their way from a server slow to look for them, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets("when you tap Projects' + and half a second passes, "
          'then its folder says "Looking for your repositories…", muted.', (
        tester,
      ) async {
        backend.foldersWait.add(Completer<void>().future);
        await showAgentsPageOnPhone(tester, backend);

        await openNewProject(tester);
        await waitOutTheHold(tester);

        expect(
          inkOf(tester, inNewProject('Looking for your repositories…')),
          Palette.of(tester.element(find.byType(NewProjectSheet))).ink3,
        );
      });

      testWidgets(
        "when you tap Projects' + and half a second passes, "
        'then one of its faces stands beside the words, rising and falling.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPageOnPhone(tester, backend);

          await openNewProject(tester);
          await waitOutTheHold(tester);
          final face = faceBeside('Looking for your repositories…');
          final rises = await risesOver(tester, face);

          expect(
            (
              seedsInFaces(tester).contains(tester.widget<Avatar>(face).seed),
              rose(rises),
              fell(rises),
            ),
            (true, true, true),
          );
        },
      );

      testWidgets(
        "when you tap Projects' + under reduced motion and half a second passes, "
        'then the face beside "Looking for your repositories…" holds still in its ring.',
        (tester) async {
          setReducedMotion(tester);
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPageOnPhone(tester, backend);

          await openNewProject(tester);
          await waitOutTheHold(tester);
          final face = faceBeside('Looking for your repositories…');
          final rises = await risesOver(tester, face);

          expect(
            (stillIn(rises), opacityOf(tester, inkRingOn(tester, face))),
            (true, 1.0),
          );
        },
      );

      testWidgets(
        'when half a second passes and you open its folder, '
        'then "Looking for your repositories…" stands above Another folder…, and nothing else.',
        (tester) async {
          backend.foldersWait.add(Completer<void>().future);
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);

          await tester.tap(inNewProject('Looking for your repositories…'));
          await settle(tester);

          expect(menuLabels(tester), [
            'Looking for your repositories…',
            'Another folder…',
          ]);
        },
      );

      testWidgets(
        "when you tap Projects' +, half a second passes and they come, "
        'then weather_app is chosen where the words stood, at ~/code/weather_app.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);
          await waitOutTheHold(tester);
          final words = tester
              .getTopLeft(inNewProject('Looking for your repositories…'))
              .dx;

          looked.complete();
          await settle(tester);

          expect(
            (
              inNewProject('Looking for your repositories…').evaluate().length,
              tester.getTopLeft(inNewProject('weather_app')).dx,
              inNewProject('~/code/weather_app').evaluate().length,
            ),
            (0, words, 1),
          );
        },
      );

      testWidgets(
        "when you tap Projects' + and the server fails to look for them, "
        'then its folder says "Couldn\'t look for your repositories", muted.',
        (tester) async {
          final looked = Completer<void>();
          backend.foldersWait.add(looked.future);
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);

          looked.completeError(TimeoutException('projectFolders'));
          await settle(tester);

          expect(
            inkOf(tester, inNewProject("Couldn't look for your repositories")),
            Palette.of(tester.element(find.byType(NewProjectSheet))).ink3,
          );
        },
      );
    },
  );
}
