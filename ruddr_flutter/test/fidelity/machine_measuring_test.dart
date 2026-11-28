import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/machine_measuring_face_test.dart' show waitForFace;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of Machine's Disk while its first measure is on its way, Ruddr's
// face whole where its list will stand (loading.md; L247): the phone's
// sheet and the desktop's panel, each in both themes.

/// This PC on design page 24, its disk not measured yet.
FakeBackend notMeasured() => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  machine: MachineDrawn.pc,
);

void main() {
  testWidgets('Given This PC, its disk not measured yet, in the light theme, '
      "when the phone's machine sheet opens on Disk, its face shows and the window is captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhone(tester, notMeasured());
    await openMachineSheet(tester);
    await tapInMachine(tester, find.text('Disk'));
    await waitForFace(tester);

    final size = await captureWindow(tester, 'phone-machine-measuring.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given This PC, its disk not measured yet, in the dark theme, '
      "when the phone's machine sheet opens on Disk, its face shows and the window is captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhone(tester, notMeasured());
    await openMachineSheet(tester);
    await tapInMachine(tester, find.text('Disk'));
    await waitForFace(tester);

    final size = await captureWindow(tester, 'phone-machine-measuring.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given This PC, its disk not measured yet, in the light theme, '
      'when Machine opens on Disk, its face shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, notMeasured());
    await openMachinePanel(tester, findGlyph(Glyphs.disk));
    await waitForFace(tester);

    final size = await captureWindow(tester, 'machine-measuring.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given This PC, its disk not measured yet, in the dark theme, '
      'when Machine opens on Disk, its face shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, notMeasured());
    await openMachinePanel(tester, findGlyph(Glyphs.disk));
    await waitForFace(tester);

    final size = await captureWindow(tester, 'machine-measuring.dark');

    expect(size, desktopDrawing);
  });
}
