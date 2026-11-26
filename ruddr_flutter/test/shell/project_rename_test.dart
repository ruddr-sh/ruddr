import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart'
    show FolderWork, FolderWorkKind, ProjectRenaming;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ProjectLink;
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show NameAndDoors;
import 'package:ruddr_flutter/src/shell/project_rename.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectRow;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart' show AvatarPalettes;
import 'package:ruddr_flutter/src/shell/project_view.dart' show OverviewNewChat;

import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;

// A project's rename from its name (agents.md, *Rename*; projects/p1 A;
// A111): its name in its Overview's head turns into a field, a sheet asks
// first with its new path and its agents, Renaming… shows while it runs,
// and a refusal's words stand under the field again.

/// pebble_sync's row at the rail's foot.
Finder get pebbleSyncRow => find.byWidgetPredicate(
  (widget) =>
      widget is ProjectRow && widget.project.id == Projects.pebbleSync.id,
);

/// What [finder] finds in pebble_sync's row at the rail's foot.
Finder inPebbleSyncRow(Finder finder) =>
    find.descendant(of: pebbleSyncRow, matching: finder);

/// The project's name in its Overview's head.
Finder get headName => find.byType(ProjectName);

/// The field the project's name turns into.
Finder get nameField =>
    find.descendant(of: headName, matching: find.byType(EditableText));

/// What the field the project's name turned into holds; null while it
/// isn't open.
String? nameFieldHolds(WidgetTester tester) {
  final fields = tester.widgetList<EditableText>(nameField);
  return fields.isEmpty ? null : fields.single.controller.text;
}

/// The words of the rename's sheet, in their order, its buttons' too.
List<String> sheetSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(RenameSheet), matching: find.byType(Text)),
  ))
    ?text.data,
];

/// Clicks the project's name in its Overview's head, then types [name] in
/// the field it turns into and presses Enter, and lets the sheet that asks
/// rise.
Future<void> renameInHead(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: headName, matching: find.text('pebble_sync')),
  );
  await tester.pump();
  await tester.enterText(nameField, name);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
}

/// Clicks [label] in the rename's sheet.
Future<void> clickInSheet(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(RenameSheet), matching: find.text(label)),
  );
  await tester.pump();
}

/// The face beside Renaming… in pebble_sync's row.
Finder get renamingFace => inPebbleSyncRow(
  find.descendant(
    of: find.byType(RenamingWords),
    matching: find.byType(Avatar),
  ),
);

/// How the face beside Renaming… in pebble_sync's row is drawn: how
/// opaque, whether it works, and in which colours.
({double shown, bool working, List<Color> colours}) renamingFaceDrawn(
  WidgetTester tester,
) {
  final face = tester.widget<Avatar>(renamingFace);
  return (
    shown: opacityOf(tester, renamingFace),
    working: face.working,
    colours: face.colors,
  );
}

void main() {
  group("Given pebble_sync's Overview open, with its four chats,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    Future<void> showOverview(WidgetTester tester) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
    }

    testWidgets(
      'when it shows, '
      'then New chat in its head stands on the ink with round ends, as Send.',
      (tester) async {
        await showOverview(tester);

        final newChat = find.byType(OverviewNewChat);
        expect(faceOf(tester, newChat), inkFace(paletteOf(tester, newChat)));
      },
    );

    testWidgets(
      'when its name is clicked, sync_engine typed and Enter pressed, '
      "then the sheet's Rename stands on the ink with round ends, as Send.",
      (tester) async {
        await showOverview(tester);

        await renameInHead(tester, 'sync_engine');

        final rename = find.descendant(
          of: find.byType(RenameSheet),
          matching: buttonSaying('Rename'),
        );
        expect(faceOf(tester, rename), inkFace(paletteOf(tester, rename)));
      },
    );

    testWidgets('when its name in the head is clicked, '
        'then it turns into a field holding pebble_sync.', (tester) async {
      await showOverview(tester);

      await tester.tap(
        find.descendant(of: headName, matching: find.text('pebble_sync')),
      );
      await tester.pump();

      expect(nameFieldHolds(tester), 'pebble_sync');
    });

    testWidgets(
      'when its name is clicked, sync_engine typed and Enter pressed, '
      'then a sheet asks first: Rename pebble_sync to sync_engine, its new path, and that its 4 agents pause while it moves and resume there.',
      (tester) async {
        await showOverview(tester);

        await renameInHead(tester, 'sync_engine');

        expect(sheetSays(tester), [
          'Rename pebble_sync to sync_engine',
          '~/code/sync_engine',
          'Its 4 agents pause while it moves, and resume there as they ran.',
          'Cancel',
          'Rename',
        ]);
      },
    );

    testWidgets(
      'when its name is clicked, sync_engine typed, Enter pressed and the sheet\'s Rename clicked, '
      "then the server renames it sync_engine, and its head and its row at the rail's foot read sync_engine.",
      (tester) async {
        await showOverview(tester);
        await renameInHead(tester, 'sync_engine');

        await clickInSheet(tester, 'Rename');
        await settle(tester);

        expect(
          (
            asked: backend.projectRenames.single,
            head: find
                .descendant(of: headName, matching: find.text('sync_engine'))
                .evaluate()
                .length,
            row: inPebbleSyncRow(find.text('sync_engine')).evaluate().length,
          ),
          (asked: (Projects.pebbleSync.id, 'sync_engine'), head: 1, row: 1),
        );
      },
    );

    testWidgets(
      "when its name is clicked, sync_engine typed, Enter pressed and the sheet's Cancel clicked, "
      'then nothing is renamed, and its head reads pebble_sync, its field gone.',
      (tester) async {
        await showOverview(tester);
        await renameInHead(tester, 'sync_engine');

        await clickInSheet(tester, 'Cancel');
        await settle(tester);

        expect(
          (
            asked: backend.projectRenames.length,
            sheet: find.byType(RenameSheet).evaluate().length,
            field: nameFieldHolds(tester),
            head: find
                .descendant(of: headName, matching: find.text('pebble_sync'))
                .evaluate()
                .length,
          ),
          (asked: 0, sheet: 0, field: null, head: 1),
        );
      },
    );

    testWidgets(
      'when its name is clicked, sync_engine typed, Enter pressed and then Escape, '
      'then the sheet goes and nothing is renamed.',
      (tester) async {
        await showOverview(tester);
        await renameInHead(tester, 'sync_engine');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (
            asked: backend.projectRenames.length,
            sheet: find.byType(RenameSheet).evaluate().length,
          ),
          (asked: 0, sheet: 0),
        );
      },
    );

    testWidgets('when F2 is pressed, '
        'then its name turns into a field holding pebble_sync.', (
      tester,
    ) async {
      await showOverview(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await deliver(tester);

      expect(nameFieldHolds(tester), 'pebble_sync');
    });
  });

  group("Given pebble_sync's Overview open, the server slow to rename it,", () {
    late FakeBackend backend;
    late Completer<void> moved;

    setUp(() => backend = ProjectOfYourOwn.backend());

    /// Holds the server's renames until [moved] completes, made in the
    /// test's own zone, whose frames run what its completing wakes; then
    /// asks pebble_sync's rename to sync_engine from its Overview.
    Future<void> askRename(WidgetTester tester) async {
      moved = Completer();
      backend.renamesWait.add(moved.future);
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await renameInHead(tester, 'sync_engine');
    }

    testWidgets(
      "when it is renamed sync_engine through its sheet, "
      "then its row at the rail's foot and its head read sync_engine, followed by Renaming….",
      (tester) async {
        await askRename(tester);

        await clickInSheet(tester, 'Rename');
        await deliver(tester);

        expect(
          (
            row: inPebbleSyncRow(find.byType(RenamingWords)).evaluate().length,
            rowName: inPebbleSyncRow(
              find.text('sync_engine'),
            ).evaluate().length,
            head: find
                .descendant(
                  of: find.byType(ProjectName),
                  matching: find.text('sync_engine'),
                )
                .evaluate()
                .length,
            headWords: inChatArea('Renaming…').evaluate().length,
          ),
          (row: 1, rowName: 1, head: 1, headWords: 1),
        );
      },
    );

    testWidgets(
      'when it is renamed sync_engine through its sheet and Retry fix opened, '
      'then its head reads sync_engine after its name, followed by Renaming….',
      (tester) async {
        await askRename(tester);

        await clickInSheet(tester, 'Rename');
        await deliver(tester);
        await showChat(tester, ChatState.retryFix.id);

        expect(
          (
            project: find
                .descendant(
                  of: find.byType(ProjectLink),
                  matching: find.text('sync_engine'),
                )
                .evaluate()
                .length,
            words: find
                .descendant(
                  of: find.byType(ProjectLink),
                  matching: find.text('Renaming…'),
                )
                .evaluate()
                .length,
          ),
          (project: 1, words: 1),
        );
      },
    );

    testWidgets('when it is renamed sync_engine through its sheet, '
        'then no face shows beside Renaming… before half a second.', (
      tester,
    ) async {
      await askRename(tester);

      await clickInSheet(tester, 'Rename');
      await deliver(tester);

      final drawn = renamingFaceDrawn(tester);
      expect(
        (shown: drawn.shown, working: drawn.working),
        (shown: 0.0, working: false),
      );
    });

    testWidgets(
      'when it is renamed sync_engine through its sheet and half a second passes, '
      "then a face in pebble_sync's colours shows beside Renaming…, working.",
      (tester) async {
        await askRename(tester);

        await clickInSheet(tester, 'Rename');
        await deliver(tester);
        await tester.pump(onItsWayAfter);
        await tester.pump();
        await tester.pump(motionLimit);

        final drawn = renamingFaceDrawn(tester);
        expect(
          (shown: drawn.shown, working: drawn.working),
          (shown: 1.0, working: true),
        );
        expect(drawn.colours, AvatarPalettes.pebbleSync);
      },
    );

    testWidgets(
      'when it is renamed sync_engine through its sheet and the server has moved it, '
      "then Renaming… is gone, and its row reads sync_engine.",
      (tester) async {
        await askRename(tester);
        await clickInSheet(tester, 'Rename');
        await deliver(tester);

        moved.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          (
            words: find.byType(RenamingWords).evaluate().length,
            row: inPebbleSyncRow(find.text('sync_engine')).evaluate().length,
          ),
          (words: 0, row: 1),
        );
      },
    );
  });

  group(
    "Given pebble_sync's Overview open, the server refusing its rename: nothing moved: ~/code/sync_engine is there already,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ProjectOfYourOwn.backend()
          ..renameRefusals.add(
            'nothing moved: ~/code/sync_engine is there already',
          ),
      );

      Future<void> renameIt(WidgetTester tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        await renameInHead(tester, 'sync_engine');
        await clickInSheet(tester, 'Rename');
        await settle(tester);
      }

      testWidgets(
        'when it is renamed sync_engine through its sheet, '
        "then its field opens again holding sync_engine, the server's words under it, and its row reads pebble_sync.",
        (tester) async {
          await renameIt(tester);

          expect(
            (
              field: nameFieldHolds(tester),
              words: find
                  .text(
                    'nothing moved: ~/code/sync_engine is there already',
                  )
                  .evaluate()
                  .length,
              row: inPebbleSyncRow(
                find.text('pebble_sync'),
              ).evaluate().length,
            ),
            (field: 'sync_engine', words: 1, row: 1),
          );
        },
      );

      testWidgets(
        'when it is renamed sync_engine through its sheet and then a letter typed in the field, '
        "then the server's words are gone.",
        (tester) async {
          await renameIt(tester);

          await tester.enterText(nameField, 'sync_engine2');
          await deliver(tester);
          await settle(tester);

          expect(
            find
                .text(
                  'nothing moved: ~/code/sync_engine is there already',
                )
                .evaluate()
                .length,
            0,
          );
        },
      );

      testWidgets(
        'when it is renamed sync_engine through its sheet and then Enter pressed in the field it opens, '
        'then the sheet asks again: Rename pebble_sync to sync_engine.',
        (tester) async {
          await renameIt(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(sheetSays(tester).first, 'Rename pebble_sync to sync_engine');
        },
      );
    },
  );

  group(
    "Given pebble_sync's Overview open, the server refusing its rename: nothing moved: ~/code/sync_engine is there already, its words followed frame by frame,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ProjectOfYourOwn.backend()
          ..renameRefusals.add(
            'nothing moved: ~/code/sync_engine is there already',
          ),
      );

      /// The server's words under the field.
      final words = find.text(
        'nothing moved: ~/code/sync_engine is there already',
      );

      /// How far the server's words have grown under the field, in each
      /// frame over [time]; null in a frame they aren't drawn.
      Future<List<double?>> wordsGrowing(WidgetTester tester, Duration time) =>
          eachFrame(
            tester,
            time,
            () => words.evaluate().isEmpty ? null : grownOf(tester, words),
          );

      testWidgets('when it is renamed sync_engine through its sheet, '
          'then its words grow from the field as they come, short of whole.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        await renameInHead(tester, 'sync_engine');

        await clickInSheet(tester, 'Rename');
        final grown = await wordsGrowing(tester, motionLimit * 2);
        await settle(tester);
        final whole = grownOf(tester, words);

        expect(grown, contains(inExclusiveRange(0, whole)));
      });

      testWidgets(
        'when it is renamed sync_engine through its sheet and then a letter typed in the field, '
        'then its words fold back into the field as they go, short of whole.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await showProject(tester, Projects.pebbleSync.id);
          await renameInHead(tester, 'sync_engine');
          await clickInSheet(tester, 'Rename');
          await settle(tester);
          final whole = grownOf(tester, words);

          await tester.enterText(nameField, 'sync_engine2');
          final grown = await wordsGrowing(tester, motionLimit);

          expect(grown, contains(inExclusiveRange(0, whole)));
        },
      );
    },
  );

  group(
    "Given pebble_sync's Overview open with reduced motion, the server refusing its rename: nothing moved: ~/code/sync_engine is there already,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ProjectOfYourOwn.backend()
          ..renameRefusals.add(
            'nothing moved: ~/code/sync_engine is there already',
          ),
      );

      /// Starts the app with reduced motion, renames pebble_sync
      /// sync_engine through its sheet, and lets the refusal's words come.
      Future<void> renameIt(WidgetTester tester) async {
        setReducedMotion(tester);
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        await renameInHead(tester, 'sync_engine');
        await clickInSheet(tester, 'Rename');
        await settle(tester);
      }

      testWidgets(
        'when it is renamed sync_engine through its sheet and then a letter typed in the field, '
        "then the server's words are gone in the next frame.",
        (tester) async {
          await renameIt(tester);

          await tester.enterText(nameField, 'sync_engine2');
          await deliver(tester);

          expect(
            find
                .text(
                  'nothing moved: ~/code/sync_engine is there already',
                )
                .evaluate()
                .length,
            0,
          );
        },
      );

      testWidgets(
        'when it is renamed sync_engine through its sheet and then Escape pressed in the field, '
        "then the server's words are gone in the next frame, with the field.",
        (tester) async {
          await renameIt(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await deliver(tester);

          expect(
            (
              words: find
                  .text(
                    'nothing moved: ~/code/sync_engine is there already',
                  )
                  .evaluate()
                  .length,
              field: nameField.evaluate().length,
            ),
            (words: 0, field: 0),
          );
        },
      );
    },
  );

  // A member's head shows its name alone, never its first prompt or its
  // transcript's title (L232). The owner, 2026-11-26: "Seems a bad
  // reference that also appears when I open their chats".
  testWidgets(
    "Given pebble_sync renaming to sync_engine, with Retry fix's tester at work in it, "
    "when the tester's chat opens, "
    'then its head reads its name, tester, followed by Renaming… (L232).',
    (tester) async {
      final backend = FakeBackend(
        chats: TeamState.atRest,
        projects: [
          for (final project in Projects.all)
            project.id == Projects.pebbleSync.id
                ? project.renamed(
                    renaming: const ProjectRenaming(name: 'sync_engine'),
                  )
                : project,
        ],
      );
      await showAgentsPage(tester, backend);

      await showChat(tester, TeamState.tester.id);
      await deliver(tester);

      final head = find.byType(NameAndDoors);
      expect(
        tester
                .getRect(
                  find.descendant(of: head, matching: find.text('Renaming…')),
                )
                .left >
            tester
                .getRect(
                  find.descendant(of: head, matching: find.text('tester')),
                )
                .right,
        isTrue,
      );
    },
  );

  group(
    "Given pebble_sync's Overview open, the server's rename of it waiting for A126 and L190's land,",
    () {
      late FakeBackend backend;
      late Completer<void> landed;

      setUp(() => backend = ProjectOfYourOwn.backend());

      /// Holds the server's rename on A126 and L190's land until [landed]
      /// completes, made in the test's own zone; then renames pebble_sync
      /// to sync_engine from its Overview, through its sheet.
      Future<void> renameWhileItLands(WidgetTester tester) async {
        landed = Completer();
        backend.renamesWaitForWork.add((
          const FolderWork(FolderWorkKind.land, ['A126', 'L190']),
          landed.future,
        ));
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.pebbleSync.id);
        await renameInHead(tester, 'sync_engine');
        await clickInSheet(tester, 'Rename');
        await deliver(tester);
      }

      testWidgets(
        'when it is renamed sync_engine through its sheet, '
        "then its row at the rail's foot and its head say Renaming once A126 and L190's land ends.",
        (tester) async {
          await renameWhileItLands(tester);

          expect(
            (
              row: inPebbleSyncRow(
                find.text("Renaming once A126 and L190's land ends"),
              ).evaluate().length,
              head: inChatArea(
                "Renaming once A126 and L190's land ends",
              ).evaluate().length,
            ),
            (row: 1, head: 1),
          );
        },
      );

      testWidgets(
        'when it is renamed sync_engine through its sheet and Retry fix opened, '
        "then its head says Renaming once A126 and L190's land ends after the project's name.",
        (tester) async {
          await renameWhileItLands(tester);

          await showChat(tester, ChatState.retryFix.id);

          expect(
            find
                .descendant(
                  of: find.byType(ProjectLink),
                  matching: find.text(
                    "Renaming once A126 and L190's land ends",
                  ),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );

      testWidgets(
        'when it is renamed sync_engine through its sheet and the land ends, the server still moving it, '
        "then its row at the rail's foot says Renaming….",
        (tester) async {
          final moved = Completer<void>();
          backend.renamesWait.add(moved.future);
          await renameWhileItLands(tester);

          landed.complete();
          await deliver(tester);

          expect(inPebbleSyncRow(find.text('Renaming…')).evaluate().length, 1);
        },
      );
    },
  );

  // A member's head shows its name alone, never its first prompt or its
  // transcript's title (L232). The owner, 2026-11-26: "Seems a bad
  // reference that also appears when I open their chats".
  testWidgets(
    "Given pebble_sync renaming to sync_engine once S148's review ends, with Retry fix's tester at work in it, "
    "when the tester's chat opens, "
    "then its head reads its name, tester, followed by Renaming once S148's review ends (L232).",
    (tester) async {
      final backend = FakeBackend(
        chats: TeamState.atRest,
        projects: [
          for (final project in Projects.all)
            project.id == Projects.pebbleSync.id
                ? project.renamed(
                    renaming: const ProjectRenaming(
                      name: 'sync_engine',
                      waiting: true,
                      waitsFor: FolderWork(FolderWorkKind.review, ['S148']),
                    ),
                  )
                : project,
        ],
      );
      await showAgentsPage(tester, backend);

      await showChat(tester, TeamState.tester.id);
      await deliver(tester);

      final head = find.byType(NameAndDoors);
      expect(
        tester
                .getRect(
                  find.descendant(
                    of: head,
                    matching: find.text("Renaming once S148's review ends"),
                  ),
                )
                .left >
            tester
                .getRect(
                  find.descendant(of: head, matching: find.text('tester')),
                )
                .right,
        isTrue,
      );
    },
  );
}
