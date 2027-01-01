import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show findGlyph;
import '../support/disk_trouble.dart' show DiskState, tellDisk;
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/semantics.dart';
import '../support/threads.dart' show restOn;
import 'machine_bars_test.dart' show about, filled, tileBar;

// Disk on a PC with two drives, WSL's disk on one and Windows on another
// (machine.md, *Machine*; two-drives/p1 A): each has its bar, and the one
// figure of the status bar and of Disk's tile is of the drive closest to full.

const gb = DrivesDrawn.gb;

/// The window on [machine], its drives going where [disk] says.
FakeBackend onDrives(Machine machine, {DiskReading? disk}) => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  machine: machine,
  disk: disk ?? DrivesDrawn.disk,
);

/// How much of its drive the bar of the one called [name] fills, by the groups
/// it's drawn in, 0 to 1.
Map<MachineGroup, double> filledOf(WidgetTester tester, String name) {
  final shares = <MachineGroup, double>{};
  final parts = tester.widget<DriveBar>(driveBar(name)).parts;
  for (final BarPart(:group, :share) in parts) {
    shares[group] = (shares[group] ?? 0) + share;
  }
  return shares;
}

void main() {
  readsSemantics();

  group(
    "Given This PC with WSL's disk on L:, its 496 GB 25% of it, and Windows on C:, 40% of it in use,",
    () {
      late FakeBackend backend;

      setUp(() => backend = onDrives(DrivesDrawn.roomy));

      testWidgets('when the window opens, '
          "then the status bar's Disk reads C:'s 40%.", (tester) async {
        await showDesktop(tester, backend);

        expect(barWords(tester).last, '40%');
      });

      testWidgets('when the pointer rests on Disk, '
          'then its tip says Disk: C:, 40% in use, 602 GB free of 1000 GB.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await restOn(tester, barFigure(Glyphs.disk));

        expect(
          tipSays(
            barFigure(Glyphs.disk),
            'Disk: C:, 40% in use, 602 GB free of 1000 GB',
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when the window opens, '
        "then a screen reader hears the status bar's Disk as its tip has it.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            onBar(
              find.bySemanticsLabel(
                'Disk: C:, 40% in use, 602 GB free of 1000 GB',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you click Disk, '
          "then its tile reads C:'s 40%, by its name, and what's free on it.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(diskTileWords(tester), ['Disk', '40%', 'C: · 602 GB free']);
      });

      testWidgets('when you click Disk, '
          "then its tile's bar is C:'s, all of it other.", (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        final parts = tileBar(tester, MachineTile.disk);
        expect([for (final part in parts) part.group], [MachineGroup.other]);
        expect(filled(parts), about(398 / 1000));
      });

      testWidgets(
        'when you click Disk, '
        "then L: comes first, with what WSL's disk holds, its share and what's free, and C: after it, with Windows, and its own.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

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
        'when you click Disk, '
        "then L:'s bar has your projects, Ruddr, the rest of WSL and what its disk holds free, to the 496 GB in use.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          final shares = filledOf(tester, 'L:');
          expect(shares.keys, unorderedEquals(MachineGroup.values));
          expect(
            shares.values.fold<double>(0, (sum, share) => sum + share),
            about(496 / 2000),
          );
        },
      );

      testWidgets('when you click Disk, '
          "then C:'s bar is filled to the 398 GB in use, all of it other.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(filledOf(tester, 'C:'), {MachineGroup.other: about(398 / 1000)});
      });

      testWidgets(
        'when you click Disk, '
        'then Windows stands in Other by C:, and the rest of WSL by L:, with nothing else on L:.',
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(machineWordsBetween(tester, 'OTHER', 'HELD, FREE'), [
            'OTHER',
            '582 GB',
            'Windows',
            '398 GB',
            'C:',
            'Other in WSL',
            '184 GB',
            'L:',
          ]);
        },
      );

      testWidgets(
        'when you click Disk, '
        "then a screen reader hears each drive as one, its name first: L:, what WSL's disk holds, 25% and 1.5 TB free, and C:, Windows, 40% and 602 GB free.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(
            screenReaderLabels(),
            containsAllInOrder([
              "L:\nWSL's disk holds 496 GB\n25%\n1.5 TB free",
              'C:\nWindows\n40%\n602 GB free',
            ]),
          );
        },
      );

      testWidgets('when you click Disk and L: fills to 87%, '
          "then the tile turns to L:, its 87% in the warning's ink.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        await tellMachine(tester, backend, DrivesDrawn.filled);

        expect(diskTileWords(tester), ['Disk', '87%', 'L: · 260 GB free']);
        expect(
          diskTileInk(tester, '87%'),
          Palette.of(tester.element(statusBar)).levelWarn,
        );
      });

      testWidgets('when you click Disk and L: fills to 87%, '
          "then the tile's bar turns to L:'s, with your projects in it.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        await tellMachine(tester, backend, DrivesDrawn.filled);

        final parts = tileBar(tester, MachineTile.disk);
        expect([
          for (final part in parts) part.group,
        ], contains(MachineGroup.work));
        expect(filled(parts), about(1740 / 2000));
      });

      testWidgets('when L: fills to 87%, '
          "then the status bar's Disk turns to its 87%.", (tester) async {
        await showDesktop(tester, backend);

        await tellMachine(tester, backend, DrivesDrawn.filled);

        expect(barWords(tester).last, '87%');
      });

      testWidgets(
        "when you click Disk and L: takes no writes, C: still the fuller, "
        "then the tile stays on C:, with its own free space, in its own ink.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          await tellDisk(tester, backend, DiskState.refuses);

          final palette = Palette.of(tester.element(statusBar));
          expect(diskTileWords(tester), ['Disk', '40%', 'C: · 602 GB free']);
          expect(diskTileInk(tester, '40%'), palette.levelOk);
          expect(diskTileInk(tester, 'C: · 602 GB free'), palette.ink3);
        },
      );

      testWidgets(
        'when a reading after it has one drive, C: for both, and you click Disk, '
        'then it has one bar, C:, with its bracket under it, and L: is nowhere.',
        (tester) async {
          await showDesktop(tester, backend);
          await tellMachine(tester, backend, MachineDrawn.pc);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(inMachinePanel(find.byType(MachineBigBar)), findsOneWidget);
          expect(inMachinePanel(find.byType(DriveBar)), findsNothing);
          expect(inMachinePanel(find.textContaining('L:')), findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 87% of it in use, and Windows on C:, 40%, "
    'when you click Disk, '
    "then over the bars L:'s share is in the warning's ink, and C:'s in the plain one.",
    (tester) async {
      await showDesktop(
        tester,
        onDrives(DrivesDrawn.filled, disk: DrivesDrawn.filledDisk),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final palette = Palette.of(tester.element(statusBar));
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
    "Given This PC with WSL's disk on L:, 25% of it in use, and Windows on C:, 95%, "
    'when you click Disk, '
    "then the tile and C:'s own share read 95% in red.",
    (tester) async {
      await showDesktop(
        tester,
        onDrives(
          DrivesDrawn.withWork(
            used: 496 * gb,
            windows: const MachineDrive(
              name: 'C:',
              total: 1000 * gb,
              free: 50 * gb,
            ),
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final bad = Palette.of(tester.element(statusBar)).levelBad;
      expect(diskTileWords(tester), ['Disk', '95%', 'C: · 50 GB free']);
      expect(
        [
          diskTileInk(tester, '95%'),
          tester
              .widget<Text>(
                find.descendant(of: driveBar('C:'), matching: find.text('95%')),
              )
              .style
              ?.color,
        ],
        [bad, bad],
      );
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 796 of its 2000 GB in use, and Windows on C:, 398 of its 1000 GB, the same share, "
    'when you click Disk, '
    'then the tile reads L:, the one your work is on.',
    (tester) async {
      await showDesktop(
        tester,
        onDrives(DrivesDrawn.withWork(used: 796 * gb, holds: 496 * gb)),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(diskTileWords(tester), ['Disk', '40%', 'L: · 1.2 TB free']);
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 39.6% of it in use, and Windows on C:, 40.4%, both read as 40%, "
    'when you click Disk, '
    'then the tile reads C:, the closest to full.',
    (tester) async {
      await showDesktop(
        tester,
        onDrives(
          DrivesDrawn.withWork(
            used: 792 * gb,
            holds: 496 * gb,
            windows: const MachineDrive(
              name: 'C:',
              total: 1000 * gb,
              free: 596 * gb,
            ),
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(diskTileWords(tester), ['Disk', '40%', 'C: · 596 GB free']);
    },
  );

  group(
    "Given This PC with WSL's disk on L:, 87% of it in use, and Windows on C:, 40%, Machine open on Disk,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = onDrives(
          DrivesDrawn.filled,
          disk: DrivesDrawn.filledDisk,
        ),
      );

      testWidgets(
        "when L: can't be read any more, "
        'then its share and its bar go, its name and that WSL is on it staying.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          await tellMachine(tester, backend, DrivesDrawn.unread);

          expect(machineWordsBetween(tester, 'L:', 'C:'), ['L:', "WSL's disk"]);
          expect(
            find.descendant(
              of: driveBar('L:'),
              matching: find.byType(StackedBar),
            ),
            findsNothing,
          );
        },
      );

      testWidgets("when L: can't be read any more, "
          'then the tile turns to C:.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        await tellMachine(tester, backend, DrivesDrawn.unread);

        expect(diskTileWords(tester), ['Disk', '40%', 'C: · 602 GB free']);
      });
    },
  );

  testWidgets(
    'Given This PC with one drive, C:, its disk measured, Machine open on Disk, '
    "when the server says that WSL's disk is on L: now, no walk of it yet, "
    "then Windows is counted once, by C:, and nothing of it is said to be on L:.",
    (tester) async {
      final backend = onDrives(MachineDrawn.pc, disk: MachineDrawn.pcDisk);
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      await tellMachine(tester, backend, DrivesDrawn.roomy);

      expect(machineWordsBetween(tester, 'OTHER', 'HELD, FREE'), [
        'OTHER',
        '582 GB',
        'Windows',
        '398 GB',
        'C:',
        'Other in WSL',
        '184 GB',
        'L:',
      ]);
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 12 GB of something else beside it, Machine open on Disk, "
    "when the server says that WSL's disk is on C: again, no walk of it yet, "
    "then Windows' part reads –, and none of L:'s stands for it.",
    (tester) async {
      final backend = onDrives(
        DrivesDrawn.withWork(used: 508 * gb, holds: 496 * gb),
        disk: DrivesDrawn.diskWith(beside: 12 * gb),
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      await tellMachine(tester, backend, MachineDrawn.pc);
      // The row that goes folds away first.
      await tester.pump(motionLimit);

      expect(machineWordsBetween(tester, 'OTHER', 'HELD, FREE'), [
        'OTHER',
        '184 GB',
        'Windows',
        '–',
        'C:',
        'Other in WSL',
        '184 GB',
        'WSL',
      ]);
    },
  );

  group(
    "Given This PC with WSL's disk on L:, whose size can't be read, and Windows on C:, 40% of it in use,",
    () {
      late FakeBackend backend;

      setUp(() => backend = onDrives(DrivesDrawn.unread));

      testWidgets(
        'when you click Disk, '
        "then L: has its name and that WSL's disk is on it, with no share and no bar.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(machineWordsBetween(tester, 'L:', 'C:'), ['L:', "WSL's disk"]);
          expect(
            find.descendant(
              of: driveBar('L:'),
              matching: find.byType(StackedBar),
            ),
            findsNothing,
          );
        },
      );

      testWidgets('when you click Disk, '
          'then the tile reads C:, the one that is read.', (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(diskTileWords(tester), ['Disk', '40%', 'C: · 602 GB free']);
      });
    },
  );

  testWidgets(
    "Given This PC with WSL's disk on L:, 12 GB of something else beside it, and Windows on C:, "
    'when you click Disk, '
    'then Other on L: has a row of its own, counted in Other.',
    (tester) async {
      await showDesktop(
        tester,
        onDrives(
          DrivesDrawn.withWork(used: 508 * gb, holds: 496 * gb),
          disk: DrivesDrawn.diskWith(beside: 12 * gb),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(machineWordsBetween(tester, 'OTHER', 'HELD, FREE'), [
        'OTHER',
        '594 GB',
        'Windows',
        '398 GB',
        'C:',
        'Other in WSL',
        '184 GB',
        'L:',
        'Other on L:',
        '12.0 GB',
      ]);
    },
  );

  testWidgets('Given This Mac, macOS 27, its one drive 57% in use, '
      "when you click Disk, "
      'then it has one bar, and its tile no drive by name.', (tester) async {
    await showDesktop(
      tester,
      onDrives(MachineDrawn.mac, disk: MachineDrawn.macDisk),
    );

    await openMachinePanel(tester, findGlyph(Glyphs.disk));

    expect(
      (
        bars: inMachinePanel(find.byType(MachineBigBar)).evaluate().length,
        ofTwo: inMachinePanel(find.byType(DriveBar)).evaluate().length,
        tile: diskTileWords(tester).join(' '),
      ),
      (bars: 1, ofTwo: 0, tile: 'Disk 57% 430 GB free'),
    );
  });

  testWidgets('Given a Linux machine, Ubuntu 24.04, its one drive 57% in use, '
      "when you click Disk, "
      'then it has one bar, and its tile no drive by name.', (tester) async {
    await showDesktop(
      tester,
      onDrives(MachineDrawn.linux, disk: MachineDrawn.macDisk),
    );

    await openMachinePanel(tester, findGlyph(Glyphs.disk));

    expect(
      (
        bars: inMachinePanel(find.byType(MachineBigBar)).evaluate().length,
        ofTwo: inMachinePanel(find.byType(DriveBar)).evaluate().length,
        tile: diskTileWords(tester).join(' '),
      ),
      (bars: 1, ofTwo: 0, tile: 'Disk 57% 430 GB free'),
    );
  });
}
