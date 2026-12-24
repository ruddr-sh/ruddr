import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../shell/face_rings_test.dart' show leaveWindow, pcAtWork;
import 'machine_test.dart' show page24Backend, showSearchWithMachine;

// Captures of Providers and This PC as page 66 draws them
// (design/machine/panels.html; A239): Codex's resets saying when the first
// expires, on the desktop (`#desk`) and under the count on the phone
// (`#phone`), and This PC's ↻ turning while the disk is measured
// (`#disk`).

void main() {
  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, and Codex's 2 resets, the first expiring Thu 18:00, in the light theme, "
    'when Providers opens with every agent from Shift+click on Claude, as page 66 draws it, and the window is captured, '
    "then the capture shows Codex's resets reading 2 available · first expires Thu 18:00.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(
        tester,
        codexResetsExpiring(
          PlansDrawn.machineWith(),
          DateTime(2026, 11, 12, 18),
        ),
      );

      await shiftClickProviders(tester, claudeMark);
      await captureWindow(tester, 'providers-resets-expire.light');

      expect(
        inProvidersPanel(find.text('2 available · first expires Thu 18:00')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, and Codex's 2 resets, the first expiring Thu 18:00, in the dark theme, "
    'when Providers opens with every agent from Shift+click on Claude, as page 66 draws it, and the window is captured, '
    "then the capture shows Codex's resets reading 2 available · first expires Thu 18:00.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(
        tester,
        codexResetsExpiring(
          PlansDrawn.machineWith(),
          DateTime(2026, 11, 12, 18),
        ),
      );

      await shiftClickProviders(tester, claudeMark);
      await captureWindow(tester, 'providers-resets-expire.dark');

      expect(
        inProvidersPanel(find.text('2 available · first expires Thu 18:00')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given This PC's Providers sheet with Claude's subscriptions after the move, and Codex's 2 resets, the first expiring Thu 18:00, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        page24Backend(
          codexResetsExpiring(
            PlansDrawn.machineWith(),
            DateTime(2026, 11, 12, 18),
          ),
          MachineDrawn.pcDisk,
        ),
      );
      await openProvidersSheet(tester);

      final size = await captureWindow(
        tester,
        'phone-providers-resets-expire.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers sheet with Claude's subscriptions after the move, and Codex's 2 resets, the first expiring Thu 18:00, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        page24Backend(
          codexResetsExpiring(
            PlansDrawn.machineWith(),
            DateTime(2026, 11, 12, 18),
          ),
          MachineDrawn.pcDisk,
        ),
      );
      await openProvidersSheet(tester);

      final size = await captureWindow(
        tester,
        'phone-providers-resets-expire.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Disk, its disk measured 14 minutes before, in the light theme, "
    'when you click ↻, and the window is captured while the disk is measured, '
    'then the capture shows ↻ turned from where it started.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      await tapInMachine(tester, findGlyph(Glyphs.reload));
      await captureWindow(tester, 'machine-disk-turning.light');

      expect(
        turnOf(tester, inMachinePanel(findGlyph(Glyphs.reload))),
        isNot(closeTo(0, 1e-6)),
      );
    },
  );

  testWidgets(
    "Given This PC's Machine on Disk, its disk measured 14 minutes before, in the dark theme, "
    'when you click ↻, and the window is captured while the disk is measured, '
    'then the capture shows ↻ turned from where it started.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      await tapInMachine(tester, findGlyph(Glyphs.reload));
      await captureWindow(tester, 'machine-disk-turning.dark');

      expect(
        turnOf(tester, inMachinePanel(findGlyph(Glyphs.reload))),
        isNot(closeTo(0, 1e-6)),
      );
    },
  );

  testWidgets(
    'Given This PC on Memory in a window 1280 by 600, too short for its rows, its agents at work and the window away, in the light theme, '
    'when the window is captured, '
    'then the capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final frame = FakeFrame();
      await showDesktop(
        tester,
        pcAtWork(),
        window: const Size(1280, 600),
        frame: frame,
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await leaveWindow(tester, frame);

      final size = await captureWindow(tester, 'machine-memory-away.light');

      expect(size, const Size(1280, 600));
    },
  );

  testWidgets(
    'Given This PC on Memory in a window 1280 by 600, too short for its rows, its agents at work and the window away, in the dark theme, '
    'when the window is captured, '
    'then the capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final frame = FakeFrame();
      await showDesktop(
        tester,
        pcAtWork(),
        window: const Size(1280, 600),
        frame: frame,
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await leaveWindow(tester, frame);

      final size = await captureWindow(tester, 'machine-memory-away.dark');

      expect(size, const Size(1280, 600));
    },
  );
}
