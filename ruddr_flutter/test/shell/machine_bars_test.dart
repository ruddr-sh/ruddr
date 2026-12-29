import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/fixtures.dart';
import '../support/app.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';

// Machine's bars say what their figures say (L656): each is filled to its
// tile's figure, whatever part of it was read, and the part that wasn't is
// drawn as the rest of what's in use.

const gb = MachineDrawn.gb;

/// The parts of [tile]'s own bar, among Machine's three tiles.
List<BarPart> tileBar(WidgetTester tester, MachineTile tile) => tester
    .widgetList<StackedBar>(
      inMachinePanel(
        find.descendant(
          of: find.byType(Tabs<MachineTile>),
          matching: find.byType(StackedBar),
        ),
      ),
    )
    .elementAt(tile.index)
    .parts;

/// The parts of the big bar under the tiles, of the tile picked.
List<BarPart> bigBar(WidgetTester tester) => tester
    .widget<MachineBigBar>(inMachinePanel(find.byType(MachineBigBar)))
    .parts;

/// How far [parts] fill their bar, from 0 to 1.
double filled(Iterable<BarPart> parts) =>
    parts.fold(0, (sum, part) => sum + part.share);

/// [share], as near as a bar's parts add up to it.
Matcher about(double share) => moreOrLessEquals(share, epsilon: .0001);

void main() {
  group(
    "Given This PC's C: with 150 of its 1900 GB free, WSL using 514 GB of it and WSL's disk image not found,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: const Machine(
            diskTotal: 1900 * gb,
            diskFree: 150 * gb,
            diskName: 'C:',
            os: 'Windows 11',
            vm: 'WSL',
          ),
          disk: DiskReading(
            at: MachineDrawn.measuredAt,
            ruddr: 1 * gb,
            vmOther: 513 * gb,
          ),
        );
      });

      testWidgets(
        'when you click Disk, '
        "then its tile's bar and the big one are filled to the 1750 GB in use.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(filled(tileBar(tester, MachineTile.disk)), about(1750 / 1900));
          expect(filled(bigBar(tester)), about(1750 / 1900));
        },
      );

      testWidgets(
        'when you click Disk, '
        "then what isn't known of the big bar is drawn as other, past what WSL uses.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          final parts = bigBar(tester);
          expect(filled(parts.where((part) => part.inVm)), about(514 / 1900));
          expect(parts.last.group, MachineGroup.other);
          expect(parts.last.inVm, isFalse);
          expect(parts.last.share, about((1750 - 514) / 1900));
        },
      );

      testWidgets(
        "when you open Disk in the phone's sheet, "
        "then its tile's bar and the big one are filled to the 1750 GB in use.",
        (tester) async {
          await showPhone(tester, backend);

          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));

          expect(filled(tileBar(tester, MachineTile.disk)), about(1750 / 1900));
          expect(filled(bigBar(tester)), about(1750 / 1900));
        },
      );
    },
  );

  testWidgets(
    "Given This PC's C: with 106 of its 1000 GB free, its disk not measured yet, "
    'when you click Disk, '
    "then its tile's bar and the big one are filled to the 894 GB in use, all of it other.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: const Machine(
            diskTotal: 1000 * gb,
            diskFree: 106 * gb,
            os: 'Windows 11',
            vm: 'WSL',
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      const all = [BarPart(MachineGroup.other, 894 / 1000)];
      expect(tileBar(tester, MachineTile.disk), all);
      expect(bigBar(tester), all);
    },
  );

  testWidgets(
    'Given This Mac with 600 of its 1000 GB free, 570 GB in use when its disk was last measured, '
    'when you click Disk, '
    'then the big bar is filled to the 400 GB in use now.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: const Machine(
            diskTotal: 1000 * gb,
            diskFree: 600 * gb,
            os: 'macOS 27',
          ),
          disk: DiskReading(
            at: MachineDrawn.measuredAt,
            ruddr: 20 * gb,
            other: 550 * gb,
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(filled(bigBar(tester)), about(400 / 1000));
    },
  );

  group(
    "Given This PC's CPU 23% busy and 42 of its 80 GB of RAM in use, but who holds what wasn't read,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: const Machine(
            cpu: 23,
            ramTotal: 80 * gb,
            ramUsed: 42 * gb,
            os: 'Windows 11',
            vm: 'WSL',
          ),
        );
      });

      testWidgets(
        'when you click CPU, '
        "then its tile's bar and the big one are filled to 23%, all of it other.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          const all = [BarPart(MachineGroup.other, .23)];
          expect(tileBar(tester, MachineTile.cpu), all);
          expect(bigBar(tester), all);
        },
      );

      testWidgets(
        'when you click RAM, '
        "then its tile's bar and the big one are filled to 42 of 80 GB, all of it other.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          const all = [BarPart(MachineGroup.other, 42 / 80)];
          expect(tileBar(tester, MachineTile.memory), all);
          expect(bigBar(tester), all);
        },
      );
    },
  );

  testWidgets(
    "Given This PC with 42 of its 80 GB of RAM in use, an agent holding 10 GB and WSL's cache 24 GB, Windows' apps not read, "
    'when you click RAM, '
    "then the big bar's parts in use fill it to 42 GB, and the cache's 24 GB stand beside them.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          machine: Machine(
            ramTotal: 80 * gb,
            ramUsed: 42 * gb,
            wslHolds: 34 * gb,
            os: 'Windows 11',
            vm: 'WSL',
            holders: [
              MachineDrawn.agent(
                ChatState.retryFix.id,
                memory: 10,
                cpu: 6,
                processes: 41,
              ),
              const MachineHolder(
                group: MachineGroup.other,
                kind: HolderKind.other,
              ),
              const MachineHolder(
                group: MachineGroup.held,
                kind: HolderKind.cache,
                inVm: true,
                memory: 24 * gb,
              ),
            ],
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final parts = bigBar(tester);
      final (held, used) = (
        parts.where((part) => part.group == MachineGroup.held),
        parts.where((part) => part.group != MachineGroup.held),
      );
      expect(filled(used), about(42 / 80));
      expect(filled(held), about(24 / 80));
    },
  );
}
