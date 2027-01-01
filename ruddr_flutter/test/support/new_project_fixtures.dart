import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show RailViewLink;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/popover.dart';

import 'app.dart';
import 'fixtures.dart';
import 'motion.dart';

/// Design page 17's round 2, a project of your own
/// (`design/agents/round2.html`): the owner's five projects and the shell
/// page's chats, pebble_sync's three more, and the folders New project
/// offers, made up as the page's are.
abstract final class ProjectOfYourOwn {
  /// The repositories with no project yet, as Bring in finds them.
  static const weatherApp = ProjectFolder(
    name: 'weather_app',
    folder: '/home/you/code/weather_app',
  );
  static const sketchbook = ProjectFolder(
    name: 'sketchbook',
    folder: '/home/you/code/sketchbook',
  );
  static const dotfiles = ProjectFolder(
    name: 'dotfiles',
    folder: '/home/you/dotfiles',
  );
  static const folders = [weatherApp, sketchbook, dotfiles];

  /// The folders in `~/Codes` that `~/Codes/sk` completes to, and one of
  /// its own in sketches.
  static const others = {
    '/home/you/Codes/sketches/inks',
    '/home/you/Codes/skyline',
    '/home/you/Codes/skills-demo',
  };

  /// pebble_sync's other chats, as its Overview's colour draws them.
  static final syncV2 = _pebbleSync(31, 'Sync v2', 'a5y2', 14, 12);
  static final batchUploads = _pebbleSync(32, 'Batch uploads', 'a3ux', 13, 40);
  static final watchReruns = _pebbleSync(33, 'Watch reruns', 'aw3r', 9, 5);

  static Chat _pebbleSync(
    int id,
    String name,
    String seed,
    int hour,
    int minute,
  ) => Chat(
    id: ChatId(id),
    name: name,
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    latest: 'Two drafts are open.',
    latestAt: DateTime(2026, 11, 6, hour, minute),
    seed: seed,
  );

  /// Every chat, the shell page's and pebble_sync's.
  static final chats = [...ChatState.chats, syncV2, batchUploads, watchReruns];

  /// The app's backend with [folders] to offer, the page's unless given.
  static FakeBackend backend({List<ProjectFolder> folders = folders}) =>
      FakeBackend(
        chats: chats,
        projects: Projects.all,
        folders: others,
        newProjectFolders: folders,
      );
}

/// What New project's sheet draws of [text], outside its fields, which
/// hold what you type.
Finder inNewProject(String text) => find.byElementPredicate(
  (element) =>
      element.widget is Text &&
      (element.widget as Text).data == text &&
      element.findAncestorWidgetOfExactType<SheetPanel>() != null &&
      element.findAncestorWidgetOfExactType<TextField>() == null,
  description: 'New project drawing "$text"',
);

/// The swatch that says [tip] on hover, as "teal" or "kestrel's teal".
Finder swatchOf(String tip) =>
    find.byWidgetPredicate((widget) => widget is Swatch && widget.tip == tip);

/// The faces New project draws, in their order.
List<Avatar> facesOf(WidgetTester tester) => [
  for (final face in tester.widgetList<Avatar>(
    find.descendant(
      of: find.byWidgetPredicate((widget) => widget is SheetPanel),
      matching: find.byType(Avatar),
    ),
  ))
    face,
];

/// Opens New project by Projects' +, its one way in, going to Projects
/// first while the rail shows Chats, and lets its sheet grow and its
/// folders come.
Future<void> openNewProject(WidgetTester tester) async {
  if (tester.widget<IconButtonGhost>(plusButton).label != 'New project') {
    await tester.tap(
      find.descendant(
        of: find.byType(RailViewLink),
        matching: find.text('Projects'),
      ),
    );
    await settle(tester);
  }
  await tester.tap(plusButton);
  await settle(tester);
}
