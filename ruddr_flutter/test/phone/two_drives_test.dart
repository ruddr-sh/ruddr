import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show MachineGroup;
import 'package:ruddr_flutter/src/shell/machine_state.dart' show MachineTile;

import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/semantics.dart';
import '../shell/machine_bars_test.dart' show about, filled, tileBar;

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
