import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/machine_parts_test.dart' show detailBackend;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Captures of design page 24's round 2 (design/machine/detail.html), for
// the coordinator to hold to its four states: an agent opened, the server
// opened, a group opened, and a worktree opened, each in both themes
// (L210).

/// Starts the app on the round's PC, with Ruddr's team its agents, and
/// opens Machine on Memory.
Future<void> showMemory(WidgetTester tester) async {
  await showDesktop(tester, detailBackend());
  await openMachinePanel(tester, findGlyph(Glyphs.ram));
}

/// Starts the app on the round's PC and opens Machine on Disk, at kestrel,
/// its worktrees open.
Future<void> showWorktrees(WidgetTester tester) async {
  await showDesktop(tester, detailBackend());
  await openMachinePanel(tester, findGlyph(Glyphs.disk));
  await tapInMachine(tester, find.text('kestrel'));
  await tapInMachine(tester, find.text('Worktrees'));
}

void main() {
  testWidgets(
    "Given This PC's Machine on Memory, app-implementer opened, as design page 24's round 2 #d-agent draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMemory(tester);
      await tapInMachine(tester, find.text('app-implementer'));

      final size = await captureWindow(tester, 'machine-detail-agent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, app-implementer opened, as design page 24's round 2 #d-agent draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMemory(tester);
      await tapInMachine(tester, find.text('app-implementer'));

      final size = await captureWindow(tester, 'machine-detail-agent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, Server and hc opened, as design page 24's round 2 #d-server draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMemory(tester);
      await tapInMachine(tester, find.text('Server and hc'));

      final size = await captureWindow(tester, 'machine-detail-server.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, Server and hc opened, as design page 24's round 2 #d-server draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMemory(tester);
      await tapInMachine(tester, find.text('Server and hc'));

      final size = await captureWindow(tester, 'machine-detail-server.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, 5 more opened, as design page 24's round 2 #d-more draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = detailBackend();
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('5 more'));

      final size = await captureWindow(tester, 'machine-detail-more.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, 5 more opened, as design page 24's round 2 #d-more draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = detailBackend();
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('5 more'));

      final size = await captureWindow(tester, 'machine-detail-more.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on kestrel, its worktrees and kestrel-cloud opened, as design page 24's round 2 #d-wt draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWorktrees(tester);
      await tapInMachine(tester, find.text('kestrel-cloud  cloud'));

      final size = await captureWindow(tester, 'machine-detail-wt.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on kestrel, its worktrees and kestrel-cloud opened, as design page 24's round 2 #d-wt draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showWorktrees(tester);
      await tapInMachine(tester, find.text('kestrel-cloud  cloud'));

      final size = await captureWindow(tester, 'machine-detail-wt.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, 5 more and platform-implementer opened under it, in the light theme, "
    "when the next reading has app-implementer's agent gone and the window is captured, "
    'then the capture is the size of a desktop drawing (L362).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = detailBackend();
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('5 more'));
      await tapInMachine(tester, find.text('platform-implementer'));
      await tellMachine(
        tester,
        backend,
        withoutAgentOf(MachineDetail.pc, MachineDetail.appImplementer.id),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'l362/machine-risen-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, 5 more and platform-implementer opened under it, in the dark theme, "
    "when the next reading has app-implementer's agent gone and the window is captured, "
    'then the capture is the size of a desktop drawing (L362).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = detailBackend();
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('5 more'));
      await tapInMachine(tester, find.text('platform-implementer'));
      await tellMachine(
        tester,
        backend,
        withoutAgentOf(MachineDetail.pc, MachineDetail.appImplementer.id),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'l362/machine-risen-open.dark');

      expect(size, desktopDrawing);
    },
  );
}
