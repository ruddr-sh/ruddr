import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/project.dart'
    show FolderWork, FolderWorkKind;

import '../phone/project_rename_test.dart' show renameUnderOverview;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show showAgentsPage, showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'project_rename_test.dart' show clickInSheet, renameInHead;

// Captures of a project's rename that waits for the server's work in its
// folder (L199), for the coordinator: pebble_sync's Overview, its row at
// the rail's foot and its head saying it renames once A126 and L190's land
// ends, and the phone's Overview saying it renames once S148's review ends.

void main() {
  testWidgets(
    "Given pebble_sync's Overview, its rename to sync_engine waiting for A126 and L190's land, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ProjectOfYourOwn.backend()
        ..renamesWaitForWork.add((
          const FolderWork(FolderWorkKind.land, ['A126', 'L190']),
          Completer<void>().future,
        ));
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await renameInHead(tester, 'sync_engine');
      await clickInSheet(tester, 'Rename');
      await deliver(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'rename-waits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given pebble_sync's Overview on the phone, its rename to sync_engine waiting for S148's review, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      final backend = ProjectOfYourOwn.backend()
        ..renamesWaitForWork.add((
          const FolderWork(FolderWorkKind.review, ['S148']),
          Completer<void>().future,
        ));
      await showAgentsPageOnPhone(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await settle(tester);
      await renameUnderOverview(tester, 'sync_engine');
      await clickInSheet(tester, 'Rename');
      await deliver(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'rename-waits.phone.light');

      expect(size, phoneDrawing);
    },
  );
}
