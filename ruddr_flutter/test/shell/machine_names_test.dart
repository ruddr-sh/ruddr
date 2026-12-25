import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show findGlyph;
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/threads.dart' show restOn;

// What the window's foot and Machine call the machine and its disk (L628;
// platform.md, *macOS*): each by its own name, and Windows and C: only
// where Windows runs WSL.

void main() {
  group("Given the window on this PC, Windows 11 with WSL,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachineDrawn.pc));

    testWidgets('when the pointer rests on CPU, '
        'then its tip says CPU: Windows, 23% in use.', (tester) async {
      await showDesktop(tester, backend);

      await restOn(tester, barFigure(Glyphs.cpu));

      expect(
        tipSays(barFigure(Glyphs.cpu), 'CPU: Windows, 23% in use'),
        findsOneWidget,
      );
    });

    testWidgets('when the pointer rests on Disk, '
        'then its tip says Disk: C:, 89% in use, 106 GB free of 1000 GB.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await restOn(tester, barFigure(Glyphs.disk));

      expect(
        tipSays(
          barFigure(Glyphs.disk),
          'Disk: C:, 89% in use, 106 GB free of 1000 GB',
        ),
        findsOneWidget,
      );
    });
  });

  group("Given the window on This Mac, macOS 27,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachineDrawn.mac));

    testWidgets('when the pointer rests on CPU, '
        'then its tip says CPU: 12% in use.', (tester) async {
      await showDesktop(tester, backend);

      await restOn(tester, barFigure(Glyphs.cpu));

      expect(tipSays(barFigure(Glyphs.cpu), 'CPU: 12% in use'), findsOneWidget);
    });

    testWidgets(
      'when the pointer rests on Disk, '
      'then its tip says Disk: Macintosh HD, 57% in use, 430 GB free of 1000 GB.',
      (tester) async {
        await showDesktop(tester, backend);

        await restOn(tester, barFigure(Glyphs.disk));

        expect(
          tipSays(
            barFigure(Glyphs.disk),
            'Disk: Macintosh HD, 57% in use, 430 GB free of 1000 GB',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group("Given the window on a Linux machine, Ubuntu 24.04,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachineDrawn.linux));

    testWidgets('when the pointer rests on CPU, '
        'then its tip says CPU: 12% in use.', (tester) async {
      await showDesktop(tester, backend);

      await restOn(tester, barFigure(Glyphs.cpu));

      expect(tipSays(barFigure(Glyphs.cpu), 'CPU: 12% in use'), findsOneWidget);
    });

    testWidgets('when the pointer rests on Disk, '
        'then its tip says Disk: /, 57% in use, 430 GB free of 1000 GB.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await restOn(tester, barFigure(Glyphs.disk));

      expect(
        tipSays(
          barFigure(Glyphs.disk),
          'Disk: /, 57% in use, 430 GB free of 1000 GB',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given the window on a Linux machine, Ubuntu 24.04, its disk measured, "
    'when you click Disk, '
    'then the rest of its disk reads Other, with Ubuntu as its fact.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.linux,
          disk: MachineDrawn.macDisk,
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(machineWordsFrom(tester, 'OTHER'), [
        'OTHER',
        '532 GB',
        'Other',
        '532 GB',
        'Ubuntu',
      ]);
    },
  );

  testWidgets(
    "Given the window on this PC with WSL, Windows' figures stopped before its system was read, its disk measured, "
    'when you click Disk, '
    'then the rest of C: still reads Windows.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.stopped,
          disk: MachineDrawn.pcDisk,
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(machineWordsFrom(tester, 'OTHER').skip(2).take(3), [
        'Windows',
        '398 GB',
        'C:',
      ]);
    },
  );
}
