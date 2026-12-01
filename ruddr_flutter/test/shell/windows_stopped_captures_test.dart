import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of Windows' figures once their PowerShell loop stopped (A193),
// for the coordinator to hold to platform.md's *Windows with WSL*: the bar's
// figures reading –, ↻ after Disk, and Machine's line over its tiles saying
// why, on the desktop and in the phone's sheet.

/// The shell page's chats at rest, and this PC with Windows' figures
/// stopped.
FakeBackend stoppedBackend() =>
    FakeBackend(chats: ChatState.atRest, machine: MachineDrawn.stopped);

void main() {
  testWidgets(
    "Given this PC with Windows' figures stopped, in the light theme, "
    'when CPU is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, stoppedBackend());
      await tester.pump(motionLimit);
      await openMachinePanel(tester, barFigure(Glyphs.cpu));

      final size = await captureWindow(tester, 'windows-stopped.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given this PC with Windows' figures stopped, in the dark theme, "
      'when CPU is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, stoppedBackend());
    await tester.pump(motionLimit);
    await openMachinePanel(tester, barFigure(Glyphs.cpu));

    final size = await captureWindow(tester, 'windows-stopped.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the phone, and this PC with Windows' figures stopped, in the light theme, "
    "when the foot's machine is tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(tester, stoppedBackend());
      await openMachineSheet(tester);

      final size = await captureWindow(tester, 'windows-stopped-phone.light');

      expect(size, phoneDrawing);
    },
  );
}
