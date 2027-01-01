import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/kept_paint.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/system.dart';
import 'projects_rail_test.dart' show projectView;

// A project's colour later (A94; agents.md, *A project of your own*; design
// page 17's round 2, Its colour): its Overview's dot opens the swatches,
// its own first; a rest tries one on every avatar of its agents, a click
// picks it, and leaving keeps it.

/// Cyan and orange, as their swatches have them.
const cyan = Color(0xFF1C8DB5);
const orange = Color(0xFFE0773A);

/// The seeds of pebble_sync's four chats.
const offlineSeeds = {'aa53', 'a5y2', 'a3ux', 'aw3r'};

/// The colours every avatar of pebble_sync's chats on screen is drawn in,
/// when they all share them; null when they don't, or none shows.
List<Color>? offlineColoursOf(WidgetTester tester) {
  final colours = {
    for (final avatar in tester.widgetList<Avatar>(find.byType(Avatar)))
      if (offlineSeeds.contains(avatar.seed)) avatar.colors,
  };
  return colours.length == 1 ? colours.single : null;
}

/// What each swatch of the colour that shows says on hover, in order, the
/// one picked marked.
List<String> swatchTips(WidgetTester tester) => [
  for (final swatch in tester.widgetList<Swatch>(find.byType(Swatch)))
    '${swatch.tip}${swatch.picked ? ' ✓' : ''}',
];

/// Opens pebble_sync's colour from its Overview's dot.
Future<void> openColour(WidgetTester tester) async {
  await tester.tap(find.byType(ProjectColourDot));
  await settle(tester);
}

/// Closes what floats over the window, as Escape does.
Future<void> leaveColour(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// The app's chats as the window shows them.
List<({String name, ProjectPalette palette})> shownChats(WidgetTester tester) =>
    [
      for (final chat
          in ProviderScope.containerOf(
                tester.element(find.byType(RuddrApp)),
              ).read(chatsProvider).value ??
              const [])
        (name: chat.name, palette: chat.palette),
    ];

void main() {
  group("Given pebble_sync's Overview open, in its purple,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    Future<void> show(WidgetTester tester) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
    }

    testWidgets(
      'when you click its dot, '
      'then its colour opens, purple first and picked, the other eleven after it, whose holders say theirs.',
      (tester) async {
        await show(tester);

        await openColour(tester);

        expect(swatchTips(tester), [
          'Current: purple ✓',
          "Larch's rose",
          'orange',
          'amber',
          'olive',
          "field_notebook's green",
          "kestrel's teal",
          'cyan',
          "Basalt upkeep's blue",
          'indigo',
          'magenta',
          'slate',
        ]);
      },
    );

    testWidgets('when you click its dot, '
        "then its colour is headed pebble_sync's colour.", (tester) async {
      await show(tester);

      await openColour(tester);

      expect(find.text("pebble_sync's colour"), findsOneWidget);
    });

    testWidgets('when the mouse rests on cyan in its colour, '
        "then every avatar of its chats on screen is drawn in cyan's shades.", (
      tester,
    ) async {
      await show(tester);
      await openColour(tester);

      await restMouseOn(tester, swatchOf('cyan'));
      await settle(tester);

      expect(offlineColoursOf(tester), AvatarPalettes.familyOf(cyan));
    });

    testWidgets('when the mouse rests on cyan in its colour, '
        "then the other projects' chats keep their colours.", (tester) async {
      await show(tester);
      await openColour(tester);

      await restMouseOn(tester, swatchOf('cyan'));
      await settle(tester);

      expect(
        [
          for (final chat in shownChats(tester))
            if (chat.name == 'Design pages' || chat.name == 'Search')
              chat.palette,
        ],
        [ProjectPalette.warm, ProjectPalette.teal],
      );
    });

    testWidgets('when the mouse rests on cyan and then leaves the swatches, '
        'then its avatars are back in its purple.', (tester) async {
      await show(tester);
      await openColour(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(swatchOf('cyan')));
      await settle(tester);
      await mouse.moveTo(tester.getCenter(find.text("pebble_sync's colour")));
      await settle(tester);

      expect(offlineColoursOf(tester), AvatarPalettes.pebbleSync);
    });

    testWidgets(
      'when you click cyan, '
      "then its avatars stay in cyan's shades while its colour is open, and nothing is kept yet.",
      (tester) async {
        await show(tester);
        await openColour(tester);

        await tester.tap(swatchOf('cyan'));
        await settle(tester);

        expect(
          (
            offlineColoursOf(tester) == AvatarPalettes.familyOf(cyan),
            backend.coloursPicked.length,
          ),
          (true, 0),
        );
      },
    );

    testWidgets('when you click cyan and leave its colour, '
        'then cyan is kept for pebble_sync, on every device.', (tester) async {
      await show(tester);
      await openColour(tester);

      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await leaveColour(tester);

      expect(backend.coloursPicked, [(Projects.pebbleSync.id, cyan)]);
    });

    testWidgets('when you click cyan and leave its colour, '
        "then its dot at the rail's foot and its avatars are cyan.", (
      tester,
    ) async {
      await show(tester);
      await openColour(tester);

      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await leaveColour(tester);

      final row = tester.widget<ProjectRow>(
        find.widgetWithText(ProjectRow, 'pebble_sync'),
      );
      expect(
        (
          AvatarPalettes.dotOf(row.project.palette),
          offlineColoursOf(tester) == AvatarPalettes.familyOf(cyan),
        ),
        (cyan, true),
      );
    });

    testWidgets('when you click cyan, purple after it, and leave its colour, '
        'then nothing is kept and its avatars are in its purple.', (
      tester,
    ) async {
      await show(tester);
      await openColour(tester);

      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await tester.tap(swatchOf('Current: purple'));
      await settle(tester);
      await leaveColour(tester);

      expect(
        (
          backend.coloursPicked.length,
          offlineColoursOf(tester) == AvatarPalettes.pebbleSync,
        ),
        (0, true),
      );
    });

    testWidgets('when you type #123456 under any colour and leave its colour, '
        'then #123456 is kept for pebble_sync.', (tester) async {
      await show(tester);
      await openColour(tester);

      await tester.tap(find.byType(AnyColour));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(AnyColourPanel),
          matching: find.byType(TextField),
        ),
        '#123456',
      );
      await settle(tester);
      await leaveColour(tester);
      await leaveColour(tester);

      expect(backend.coloursPicked, [
        (Projects.pebbleSync.id, const Color(0xFF123456)),
      ]);
    });

    testWidgets(
      'when you click cyan and leave its colour while the server keeps it, open it again and click orange, and cyan is kept, '
      "then its avatars stay in orange's shades while its colour is open.",
      (tester) async {
        final kept = Completer<void>();
        backend.coloursWait.add(kept.future);
        await show(tester);
        await openColour(tester);
        await tester.tap(swatchOf('cyan'));
        await settle(tester);
        await leaveColour(tester);
        await openColour(tester);

        await tester.tap(swatchOf('orange'));
        await settle(tester);
        kept.complete();
        await settle(tester);

        expect(offlineColoursOf(tester), AvatarPalettes.familyOf(orange));
      },
    );
  });

  testWidgets("Given pebble_sync's Overview on the phone, "
      'when you touch its dot, cyan in its sheet, and close the sheet, '
      'then cyan is kept for pebble_sync.', (tester) async {
    final backend = ProjectOfYourOwn.backend();
    await showAgentsPageOnPhone(tester, backend);
    await tester.tap(find.text('Projects'));
    await settle(tester);
    await showProject(tester, Projects.pebbleSync.id, page: null);
    await tester.tap(projectView('Overview'));
    await settle(tester);

    await openColour(tester);
    await tester.tap(swatchOf('cyan'));
    await settle(tester);
    await leaveColour(tester);

    expect(backend.coloursPicked, [(Projects.pebbleSync.id, cyan)]);
  });

  group("Given pebble_sync's colour open from its Overview,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    /// Retry fix's ground in its purple, and in cyan's shades.
    final purple = Beam('aa53', AvatarPalettes.pebbleSync).ground;
    final inCyan = Beam('aa53', AvatarPalettes.familyOf(cyan)).ground;

    Future<void> show(WidgetTester tester) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await openColour(tester);
    }

    testWidgets(
      'when the mouse comes onto cyan and half a short motion passes, '
      "then Retry fix's avatar's ground lies between its purple's and cyan's.",
      (tester) async {
        await show(tester);

        await moveMouseOn(tester, swatchOf('cyan'));
        await tester.pump(midMotion);

        final ground = paintedGroundOf(tester, 'aa53');
        expect((ground != purple, ground != inCyan), (true, true));
      },
    );

    testWidgets("when the mouse comes onto cyan and motion.md's limit passes, "
        "then Retry fix's avatar's ground is cyan's.", (tester) async {
      await show(tester);

      await moveMouseOn(tester, swatchOf('cyan'));
      await tester.pump(motionLimit);

      expect(paintedGroundOf(tester, 'aa53'), inCyan);
    });
  });

  testWidgets(
    "Given reduced motion and pebble_sync's colour open from its Overview, "
    'when the mouse comes onto cyan and a frame passes, '
    "then Retry fix's avatar's ground is cyan's at once.",
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      await openColour(tester);

      await moveMouseOn(tester, swatchOf('cyan'));
      await tester.pump();

      expect(
        paintedGroundOf(tester, 'aa53'),
        Beam('aa53', AvatarPalettes.familyOf(cyan)).ground,
      );
    },
  );
}

/// Moves a mouse onto what [finder] finds, and lets the frame it starts
/// come.
Future<void> moveMouseOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump();
}

/// The ground the first avatar of [seed] on screen paints its beam on: the
/// first part it draws, to a whole step of each channel, as the paint keeps
/// it.
Color paintedGroundOf(WidgetTester tester, String seed) {
  final painter = find
      .descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is Avatar && widget.seed == seed,
        ),
        matching: find.byType(KeptPaint),
      )
      .first;
  final canvas = TestRecordingCanvas();
  tester
      .widget<KeptPaint>(painter)
      .painter
      .paint(canvas, tester.getSize(painter));
  final drawn = canvas.invocations.firstWhere(
    (call) => call.invocation.memberName == #drawRect,
  );
  return Color(
    (drawn.invocation.positionalArguments[1] as Paint).color.toARGB32(),
  );
}
