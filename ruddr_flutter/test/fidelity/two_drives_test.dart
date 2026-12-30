import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'machine_test.dart' show page24Backend;

// Captures of Disk on a PC with two drives, as page 140 draws it
// (design/machine/drives.html; A695): the drive closest to full on the tile
// (`#disk-a`), the other once it's the fuller (`#disk-fills`), and the phone's
// sheet (`#phone-pa`).

void main() {
  testWidgets(
    "Given This PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 40%, in the light theme, "
    'when you click Disk and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(DrivesDrawn.roomy, DrivesDrawn.disk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(tester, 'machine-two-drives.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 40%, in the dark theme, "
    'when you click Disk and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(DrivesDrawn.roomy, DrivesDrawn.disk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(tester, 'machine-two-drives.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 87% of it in use, and Windows on C:, 40%, in the light theme, "
    'when you click Disk and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(DrivesDrawn.filled, DrivesDrawn.filledDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(
        tester,
        'machine-two-drives-fills.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 87% of it in use, and Windows on C:, 40%, in the dark theme, "
    'when you click Disk and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(DrivesDrawn.filled, DrivesDrawn.filledDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(tester, 'machine-two-drives-fills.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the phone, its PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 40%, in the light theme, "
    "when you tap Home's foot and Disk, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        page24Backend(DrivesDrawn.roomy, DrivesDrawn.disk),
      );
      await openMachineSheet(tester);
      await tapInMachine(tester, find.text('Disk'));

      final size = await captureWindow(tester, 'phone-two-drives.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone, its PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 40%, in the dark theme, "
    "when you tap Home's foot and Disk, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        page24Backend(DrivesDrawn.roomy, DrivesDrawn.disk),
      );
      await openMachineSheet(tester);
      await tapInMachine(tester, find.text('Disk'));

      final size = await captureWindow(tester, 'phone-two-drives.dark');

      expect(size, phoneDrawing);
    },
  );
}
