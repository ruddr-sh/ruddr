import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../phone/team_test.dart' show openTeamSheet;
import '../support/captures.dart';
import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'projects_rail_test.dart' show footRow, showView;
import 'team_test.dart' show openStrip;

// Captures of L203, for the coordinator: each member's context at its strip
// row's end, on the desktop and in the phone's team sheet, and the projects
// at the rail's foot as a window left them, unfolded, in the next window.

void main() {
  testWidgets(
    "Given field_notebook's chats and their teams, in the light theme, "
    "when Contagens's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openStrip(
        tester,
        ProjectState.contagens.id,
        backend: FakeBackend(chats: ProjectState.chats),
      );

      final size = await captureWindow(tester, 'strip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's chats and their teams on the phone, in the light theme, "
    "when Contagens's team sheet opens and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await openTeamSheet(
        tester,
        row: 'Contagens · field_notebook',
        chats: ProjectState.chats,
      );

      final size = await captureWindow(tester, 'strip.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the shell page's chats, in the light theme, the projects at the rail's foot unfolded in the last window, "
    'when the window starts again on Projects and is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final kept = KeptRailChoices();
      await showDesktopKept(tester, FakeBackend(chats: ChatState.atRest), kept);
      await showView(tester, 'Projects');
      await tester.tap(footRow('Larch'));
      await settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await showDesktopKept(tester, FakeBackend(chats: ChatState.atRest), kept);
      await showView(tester, 'Projects');

      final size = await captureWindow(tester, 'unfolded.light');

      expect(size, desktopDrawing);
    },
  );
}
