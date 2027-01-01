import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/semantics.dart';
import '../support/short_menu_fixtures.dart';
import '../support/system.dart';
import 'older_version_test.dart'
    show at, atCapacity, openAtInterrupted, withVersions;
import 'pause_ask_test.dart' show chooseOnRow, clickHeadsPause, showOnDesktop;

// Captures of what a pause says (L730): Pause all's part on an older
// version, each row by when it updates, and the question before one agent
// or a team pauses, its last sentence on one line.

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages at capacity, and Search on Claude Code 2.1.300 with 2.1.330 installed, in the light theme, '
    "when Pause all's panel is opened from the bar's count and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: withVersions(TeamState.atRest, {
          ChatState.search.id: const AgentVersion(
            runs: '2.1.300',
            newer: '2.1.330',
          ),
        }),
        projects: Projects.all,
      );
      atCapacity(backend, ChatState.designPages.id, at(14, 36));
      await openAtInterrupted(
        tester,
        backend,
        '1 interrupted · next try 14:36',
      );

      final size = await captureWindow(tester, 'pause-older-version.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator at work with 20 of its 26 members, in the light theme, '
    "when its head's Pause is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(
        tester,
        ShortMenuPage.backend(),
        ShortMenuPage.coordinator.id,
      );
      await clickHeadsPause(tester);

      final size = await captureWindow(tester, 'pause-asks-team.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Marketing at work, on its own, in the light theme, '
      "when its row's Pause… is chosen and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await showOnDesktop(
      tester,
      ShortMenuPage.backend(),
      ShortMenuPage.coordinator.id,
    );
    await chooseOnRow(tester, 'Marketing', 'Pause…');

    final size = await captureWindow(tester, 'pause-asks-one.light');

    expect(size, desktopDrawing);
  });
}
