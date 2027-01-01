import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show MachineGroup;
import 'package:ruddr_flutter/src/shell/machine_state.dart' show MachineTile;
import 'package:ruddr_flutter/src/shell/stacked_bar.dart'
    show DriveBar, MachineBigBar;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/fixtures.dart';
import '../support/machine.dart' hide filledOf;
import '../support/machine_fixtures.dart';
import '../support/semantics.dart';
import '../shell/machine_bars_test.dart' show about, filled, tileBar;
import '../shell/two_drives_test.dart' show filledOf, gb, onDrives;

// Disk on the phone, on a PC with two drives (machine.md, *Machine*; design
// page 140's `#phone-pa`): the foot and the tile read the drive closest to full,
// the tile by its name, over the two drives' bars.

void main() {
  readsSemantics();

  group(
    "Given the phone, its PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 40%,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: DrivesDrawn.roomy,
          disk: DrivesDrawn.disk,
        ),
      );

      testWidgets('when Home opens, '
          "then its foot's Disk reads C:'s 40%.", (tester) async {
        await showPhone(tester, backend);

        expect(footWords(tester).last, '40%');
      });

      testWidgets('when Home opens, '
          "then a screen reader hears its foot's Disk by C:.", (tester) async {
        await showPhone(tester, backend);

        expect(
          tester.getSemantics(find.bySemanticsLabel('Machine')).value,
          'CPU 23%, Memory 53%, Disk C: 40%',
        );
      });

      testWidgets("when you tap Home's foot, "
          "then Disk's tile has C: beside its 40%.", (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        expect(diskTileWords(tester), ['Disk', '40%', 'C:']);
      });

      testWidgets("when you tap Home's foot, "
          "then Disk's tile has C:'s bar, all of it other.", (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        final parts = tileBar(tester, MachineTile.disk);
        expect([for (final part in parts) part.group], [MachineGroup.other]);
        expect(filled(parts), about(398 / 1000));
      });

      testWidgets(
        "when you tap Home's foot and Disk, "
        "then L: and C: each have their bar's words, the one your work is on first.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tapInMachine(tester, find.text('Disk'));

          expect(machineWordsBetween(tester, "Where it's kept", 'PROJECTS'), [
            "Where it's kept",
            'measured 14 min ago',
            'L:',
            "WSL's disk holds 496 GB",
            '25%',
            '1.5 TB free',
            'C:',
            'Windows',
            '40%',
            '602 GB free',
          ]);
        },
      );

      testWidgets(
        "when you tap Home's foot and Disk, "
        "then L:'s bar is filled to the 496 GB in use on it, and C:'s to its 398.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tapInMachine(tester, find.text('Disk'));

          double share(String drive) =>
              filledOf(tester, drive).values.fold(0, (sum, each) => sum + each);
          expect(share('L:'), about(496 / 2000));
          expect(share('C:'), about(398 / 1000));
        },
      );
    },
  );

  testWidgets(
    "Given the phone, its PC with WSL's disk on L:, 87% of it in use, and Windows on C:, 40%, "
    "when you tap Home's foot and Disk, "
    "then over the bars L:'s share is in the warning's ink, and C:'s in the plain one.",
    (tester) async {
      await showPhone(
        tester,
        onDrives(DrivesDrawn.filled, disk: DrivesDrawn.filledDisk),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      final palette = Palette.of(tester.element(machinePanel));
      expect(
        (
          work: driveShareInk(tester, 'L:', '87%'),
          windows: driveShareInk(tester, 'C:', '40%'),
        ),
        (work: palette.levelWarn, windows: palette.ink2),
      );
    },
  );

  testWidgets(
    "Given the phone, its PC with WSL's disk on L:, 12 GB of something else beside it, and Windows on C:, "
    "when you tap Home's foot and Disk, "
    'then Other on L: has a row of its own, counted in Other.',
    (tester) async {
      await showPhone(
        tester,
        onDrives(
          DrivesDrawn.withWork(used: 508 * gb, holds: 496 * gb),
          disk: DrivesDrawn.diskWith(beside: 12 * gb),
        ),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      expect(machineWordsFrom(tester, 'OTHER').take(10), [
        'OTHER',
        '594 GB',
        'Windows',
        'C:',
        '398 GB',
        'Other in WSL',
        'L:',
        '184 GB',
        'Other on L:',
        '12.0 GB',
      ]);
    },
  );

  testWidgets(
    'Given the phone paired with a Mac, macOS 27, its one drive 57% in use, '
    "when you tap Home's foot and Disk, "
    'then it has one bar, and its tile no drive by name.',
    (tester) async {
      await showPhone(
        tester,
        onDrives(MachineDrawn.mac, disk: MachineDrawn.macDisk),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      expect(
        (
          bars: inMachinePanel(find.byType(MachineBigBar)).evaluate().length,
          ofTwo: inMachinePanel(find.byType(DriveBar)).evaluate().length,
          tile: diskTileWords(tester).join(' '),
        ),
        (bars: 1, ofTwo: 0, tile: 'Disk 57%'),
      );
    },
  );

  testWidgets(
    'Given the phone paired with a Linux machine, Ubuntu 24.04, its one drive 57% in use, '
    "when you tap Home's foot and Disk, "
    'then it has one bar, and its tile no drive by name.',
    (tester) async {
      await showPhone(
        tester,
        onDrives(MachineDrawn.linux, disk: MachineDrawn.macDisk),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      expect(
        (
          bars: inMachinePanel(find.byType(MachineBigBar)).evaluate().length,
          ofTwo: inMachinePanel(find.byType(DriveBar)).evaluate().length,
          tile: diskTileWords(tester).join(' '),
        ),
        (bars: 1, ofTwo: 0, tile: 'Disk 57%'),
      );
    },
  );

  group("Given the phone, its PC with one drive, C:, 89% of it in use,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
        machine: MachineDrawn.pc,
        disk: MachineDrawn.pcDisk,
      ),
    );

    testWidgets("when you tap Home's foot, "
        "then Disk's tile keeps its 89% alone.", (tester) async {
      await showPhone(tester, backend);

      await openMachineSheet(tester);

      expect(diskTileWords(tester), ['Disk', '89%']);
    });

    testWidgets('when Home opens, '
        "then a screen reader hears its foot's Disk with no drive's name.", (
      tester,
    ) async {
      await showPhone(tester, backend);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Machine')).value,
        'CPU 23%, Memory 53%, Disk 89%',
      );
    });
  });
}
