import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart'
    show FolderWork, FolderWorkKind, ProjectRenaming;
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/project_rename.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../shell/icon_tips_test.dart' show menuItem;
import '../shell/menus_test.dart' show menuShown;
import '../shell/project_rename_test.dart'
    show clickInSheet, nameField, nameFieldHolds, sheetSays;
import '../support/app.dart' show deliver, showChat, showProject;
import '../support/chat_menu.dart' show showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';

// A project's rename and menu on the phone (agents.md, *Rename*;
// navigation.md, *Doors, menus and keys*, the phone; A111): its Overview's
// screen has ⋮ with the project's menu, and its name under Overview renames
// it, asking first in a sheet.

/// ⋮ in the app bar of the project's screen.
Finder get screenMore => find.descendant(
  of: find.byType(ProjectScreen),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'More',
  ),
);

/// Taps [finder], and lets what it opens settle.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// Taps the project's name under Overview, types [name] in the field it
/// turns into, and presses the keyboard's Done, and lets the sheet that
/// asks rise.
Future<void> renameUnderOverview(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ProjectName),
      matching: find.text('pebble_sync'),
    ),
  );
  await tester.pump();
  await tester.enterText(nameField, name);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await settle(tester);
}

void main() {
  group("Given pebble_sync's Overview on the phone, with its four chats,", () {
    late FakeBackend backend;

    setUp(() => backend = ProjectOfYourOwn.backend());

    Future<void> showOverview(WidgetTester tester) async {
      await showAgentsPageOnPhone(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await settle(tester);
    }

    testWidgets(
      'when its ⋮ is tapped, '
      'then its sheet holds Rename…, Colour…, Archive and Delete…, with no New chat.',
      (tester) async {
        await showOverview(tester);

        await tapAndSettle(tester, screenMore);

        expect(menuShown(tester), 'Rename…, Colour…, —, Archive, Delete…');
      },
    );

    testWidgets(
      'when Rename… is chosen in its ⋮, '
      'then its name under Overview turns into a field holding pebble_sync.',
      (tester) async {
        await showOverview(tester);
        await tapAndSettle(tester, screenMore);

        await tapAndSettle(tester, menuItem('Rename…'));

        expect(nameFieldHolds(tester), 'pebble_sync');
      },
    );

    testWidgets("when Colour… is chosen in its ⋮, "
        "then its colour rises in a sheet, headed pebble_sync's colour.", (
      tester,
    ) async {
      await showOverview(tester);
      await tapAndSettle(tester, screenMore);

      await tapAndSettle(tester, menuItem('Colour…'));

      expect(find.text("pebble_sync's colour").evaluate().length, 1);
    });

    testWidgets(
      'when its name under Overview is tapped, sync_engine typed and Done pressed, '
      'then a sheet asks first: Rename pebble_sync to sync_engine, its new path, and that its 4 agents pause while it moves and resume there.',
      (tester) async {
        await showOverview(tester);

        await renameUnderOverview(tester, 'sync_engine');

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
      'when its name under Overview is renamed sync_engine and the sheet\'s Rename tapped, '
      'then its name under Overview reads sync_engine.',
      (tester) async {
        await showOverview(tester);
        await renameUnderOverview(tester, 'sync_engine');

        await clickInSheet(tester, 'Rename');
        await deliver(tester);
        await settle(tester);

        expect(
          find
              .descendant(
                of: find.byType(ProjectName),
                matching: find.text('sync_engine'),
              )
              .evaluate()
              .length,
          1,
        );
      },
    );
  });

  // A member's head shows its name alone, never its first prompt or its
  // transcript's title (L232). The owner, 2026-11-26: "Seems a bad
  // reference that also appears when I open their chats".
  testWidgets(
    "Given pebble_sync renaming to sync_engine, with Retry fix's tester at work in it, "
    "when the tester's chat opens on the phone, "
    'then its name, tester, is followed by Renaming… (L232).',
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
      await showAgentsPageOnPhone(tester, backend);

      await showChat(tester, TeamState.tester.id);
      await deliver(tester);

      final screen = find.byType(ChatScreen);
      expect(
        tester
                .getRect(
                  find.descendant(of: screen, matching: find.text('Renaming…')),
                )
                .left >
            tester
                .getRect(
                  find.descendant(of: screen, matching: find.text('tester')),
                )
                .right,
        isTrue,
      );
    },
  );

  group(
    "Given pebble_sync's Overview on the phone, the server slow to rename it,",
    () {
      late FakeBackend backend;
      late Completer<void> moved;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets(
        'when its name under Overview is renamed sync_engine and the sheet\'s Rename tapped, '
        'then its screen says Renaming….',
        (tester) async {
          moved = Completer();
          backend.renamesWait.add(moved.future);
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.pebbleSync.id);
          await settle(tester);
          await renameUnderOverview(tester, 'sync_engine');

          await clickInSheet(tester, 'Rename');
          await deliver(tester);

          expect(
            find
                .descendant(
                  of: find.byType(ProjectScreen),
                  matching: find.text('Renaming…'),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );
    },
  );

  group(
    "Given pebble_sync's Overview on the phone, the server's rename of it waiting for S148's review,",
    () {
      late FakeBackend backend;
      late Completer<void> reviewed;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets(
        'when its name under Overview is renamed sync_engine and the sheet\'s Rename tapped, '
        "then its screen says Renaming once S148's review ends.",
        (tester) async {
          reviewed = Completer();
          backend.renamesWaitForWork.add((
            const FolderWork(FolderWorkKind.review, ['S148']),
            reviewed.future,
          ));
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.pebbleSync.id);
          await settle(tester);
          await renameUnderOverview(tester, 'sync_engine');

          await clickInSheet(tester, 'Rename');
          await deliver(tester);

          expect(
            find
                .descendant(
                  of: find.byType(ProjectScreen),
                  matching: find.text("Renaming once S148's review ends"),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );
    },
  );
}
