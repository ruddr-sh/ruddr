import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabMark;
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// This PC with WSL, its RAM 80 GB, Retry fix's agent holding [retryFix]
/// GB of it and Search's [search] GB, or no agent of Search's with none.
Machine agentsHolding({required int retryFix, required int? search}) => Machine(
  ramTotal: 80 * MachineDrawn.gb,
  ramUsed: (retryFix + (search ?? 0)) * MachineDrawn.gb,
  os: 'Windows 11',
  vm: 'WSL',
  holders: [
    MachineHolder(
      group: MachineGroup.work,
      kind: HolderKind.agent,
      inVm: true,
      chat: ChatState.retryFix.id,
      memory: retryFix * MachineDrawn.gb,
    ),
    if (search != null)
      MachineHolder(
        group: MachineGroup.work,
        kind: HolderKind.agent,
        inVm: true,
        chat: ChatState.search.id,
        memory: search * MachineDrawn.gb,
      ),
  ],
);

/// Design page 24's This PC, but the agent of chat [left] out.
Machine pcWithout(ChatId left) {
  final pc = MachineDrawn.pc;
  return Machine(
    cpu: pc.cpu,
    ramTotal: pc.ramTotal,
    ramUsed: pc.ramUsed,
    wslHolds: pc.wslHolds,
    remaining: pc.remaining,
    host: pc.host,
    os: pc.os,
    vm: pc.vm,
    holders: [
      for (final holder in pc.holders!)
        if (holder.chat != left) holder,
    ],
  );
}

/// herdr alone on Disk, with a worktree for each of [names], each 4 GB,
/// and its lands and reviews.
DiskReading herdrWorktrees(List<String> names) => DiskReading(
  at: MachineDrawn.measuredAt,
  projects: [
    ProjectDisk(
      project: Projects.herdr.id,
      folder: 2 * MachineDrawn.gb,
      worktrees: [
        for (final name in names)
          WorktreeDisk(
            path: '/home/you/code/$name',
            size: 4 * MachineDrawn.gb,
          ),
      ],
      checkouts: MachineDrawn.gb,
      checkoutCount: 2,
    ),
  ],
);

/// How far below the tiles' raised ground [finder] stands in the Machine
/// panel, which keeps its foot over the status bar as its height changes.
double belowTiles(WidgetTester tester, Finder finder) =>
    tester.getRect(inMachinePanel(finder)).top -
    tester.getRect(inMachinePanel(find.byType(TabMark))).bottom;

/// The rows "2 more" opens to, as the Fold under it holds them.
Finder get openedUnderMore => inMachinePanel(
  find.ancestor(of: find.text('Triage'), matching: find.byType(Fold)),
);

void main() {
  group(
    "Given This PC on design page 24, Windows 11 with WSL, six of the shell page's chats its agents, and its disk measured 14 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        );
      });

      testWidgets(
        'when you click Disk, close Machine with its ✕ and click CPU, '
        "then Machine opens on CPU's tile, saying below where it's busy.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, findGlyph(Glyphs.x));

          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          expect(pickedTile(tester), 'CPU');
          expect(inMachinePanel(find.text("Where it's busy")), findsOneWidget);
        },
      );

      testWidgets(
        'when you click RAM, '
        "then Machine opens on Memory's tile, saying below where it's held.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          expect(pickedTile(tester), 'Memory');
          expect(inMachinePanel(find.text("Where it's held")), findsOneWidget);
        },
      );

      testWidgets('when you click Disk, '
          "then Machine opens on Disk's tile, saying below where it's kept.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(pickedTile(tester), 'Disk');
        expect(inMachinePanel(find.text("Where it's kept")), findsOneWidget);
      });

      testWidgets('when you click CPU, '
          'then its head names This PC, and its system Windows 11 · WSL.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        expect(panelWords(tester).take(2), ['This PC', 'Windows 11 · WSL']);
      });

      testWidgets(
        'when you click CPU and then the Memory tile, '
        "then within one frame the list below says where it's held, and no longer where it's busy.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          await tester.tap(inMachinePanel(find.text('Memory')));
          await tester.pump();

          expect(inMachinePanel(find.text("Where it's held")), findsOneWidget);
          expect(inMachinePanel(find.text("Where it's busy")), findsNothing);
        },
      );

      testWidgets(
        'when you click RAM, '
        "then the bracket under its big bar says WSL holds 41 GB, under WSL's span at the bar's start.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          final bar = tester.getRect(
            inMachinePanel(find.byType(MachineBigBar)),
          );
          final says = tester.getRect(
            inMachinePanel(find.text('WSL holds 41 GB')),
          );
          expect(says.center.dx, inExclusiveRange(bar.left, bar.center.dx));
          expect(says.top, greaterThan(bar.top));
        },
      );

      testWidgets('when you click Disk, '
          "then the bracket under its big bar says WSL's disk holds 496 GB.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(
          inMachinePanel(find.text("WSL's disk holds 496 GB")),
          findsOneWidget,
        );
      });

      testWidgets(
        'when you click RAM, '
        "then where it's held reads its four largest agents and 2 more, Ruddr's app, pages and server, Windows' apps and the rest of WSL, and WSL's cache, each with its figure and fact.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          expect(machineWordsBetween(tester, 'AGENTS', 'REMAINING'), [
            'AGENTS',
            '15.0 GB',
            'Retry fix',
            '6.2 GB',
            '41 processes',
            'Search',
            '3.9 GB',
            '23 processes',
            'Design pages',
            '1.6 GB',
            '9 processes',
            'Contagens',
            '1.3 GB',
            '7 processes',
            '2 more',
            '2.0 GB',
            '12 processes',
            'RUDDR',
            '1.3 GB',
            'The app',
            '400 MB',
            'Windows',
            'Its pages',
            '500 MB',
            '7 web views',
            'Server and hc',
            '440 MB',
            'WSL',
            'OTHER',
            '25.8 GB',
            'Windows apps',
            '24.5 GB',
            'Windows',
            'Other in WSL',
            '1.3 GB',
            'WSL',
            'HELD, UNUSED',
            '24.3 GB',
            "WSL's cache",
            '24.3 GB',
            'held by WSL',
          ]);
        },
      );

      testWidgets(
        'when you click CPU, '
        "then where it's busy puts the app and its pages on one row, in percent of the machine, and has no cache.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          expect(machineWordsBetween(tester, 'RUDDR', 'REMAINING'), [
            'RUDDR',
            '2%',
            'The app and its pages',
            '1%',
            'Windows',
            'Server and hc',
            '1%',
            'WSL',
            'OTHER',
            '6%',
            'Windows apps',
            '5%',
            'Windows',
            'Other in WSL',
            '1%',
            'WSL',
          ]);
        },
      );

      testWidgets(
        'when you click RAM, '
        "then each of the four agents' rows shows its chat's face on its name's line, Retry fix's first.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          final faces = tester
              .widgetList<ChatAvatar>(inMachinePanel(find.byType(ChatAvatar)))
              .toList();
          expect(
            [for (final face in faces) face.chat.name],
            ['Retry fix', 'Search', 'Design pages', 'Contagens'],
          );
          expect(
            tester.getCenter(find.byWidget(faces.first)).dy,
            moreOrLessEquals(
              tester.getCenter(inMachinePanel(find.text('Retry fix'))).dy,
              epsilon: 1,
            ),
          );
        },
      );

      testWidgets('when you click RAM and then 2 more, '
          "then Observações's and Triage's rows open under it.", (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tapInMachine(tester, find.text('2 more'));

        final more = tester.getRect(inMachinePanel(find.text('2 more')));
        expect(
          tester.getRect(inMachinePanel(find.text('Observações'))).top,
          greaterThan(more.bottom),
        );
        expect(
          tester.getRect(inMachinePanel(find.text('Triage'))).top,
          greaterThan(more.bottom),
        );
      });

      testWidgets('when you click RAM and then 2 more, '
          'then its rows start opening downward from it.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tester.tap(inMachinePanel(find.text('2 more')));
        await tester.pump();
        await tester.pump(midMotion);
        final opening = tester.getSize(openedUnderMore).height;
        await settle(tester);
        final opened = tester.getSize(openedUnderMore).height;

        expect(opening, inExclusiveRange(0, opened));
      });

      testWidgets('when you click RAM and then 2 more, '
          "then its rows are open within motion.md's limit.", (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tester.tap(inMachinePanel(find.text('2 more')));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets(
        'when you click Disk, '
        "then where it's kept reads its projects, the largest first, Ruddr's data, Windows and the rest of WSL, and what WSL's disk holds free, each with its figure and fact, and when it was measured.",
        (tester) async {
          await showDesktop(tester, backend);

          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          expect(machineWordsBetween(tester, "Where it's kept", 'REMAINING'), [
            "Where it's kept",
            'measured 14 min ago',
            "WSL's disk holds 496 GB",
            'PROJECTS',
            '96.6 GB',
            'herdr',
            '47.9 GB',
            '5 worktrees',
            'Basalt upkeep',
            '23.6 GB',
            'Larch',
            '14.2 GB',
            'field_notebook',
            '6.8 GB',
            'pebble_sync',
            '4.1 GB',
            'RUDDR',
            '210 MB',
            'Its data',
            '210 MB',
            'chats, pages, images',
            'OTHER',
            '582 GB',
            'Windows',
            '398 GB',
            'C:',
            'Other in WSL',
            '184 GB',
            'WSL',
            'HELD, FREE',
            '213 GB',
            "Free in WSL's disk",
            '213 GB',
            "until it's compacted",
          ]);
        },
      );

      testWidgets(
        'when you click Disk and then herdr, '
        'then herdr opens in place: all it holds, and its folder, its worktrees, its lands and reviews, its scratchpads and its sessions.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          await tapInMachine(tester, find.text('herdr'));

          expect(machineWordsBetween(tester, 'herdr', 'REMAINING'), [
            'herdr',
            '47.9 GB',
            'measured 14 min ago',
            'Its folder',
            '1.7 GB',
            '~/code/herdr',
            'Worktrees',
            '29.2 GB',
            '5 worktrees',
            'Lands and reviews',
            '1.8 GB',
            '7 checkouts',
            'Scratchpads',
            '7.7 GB',
            '3 folders',
            'Sessions',
            '7.5 GB',
            'Claude and Codex',
          ]);
        },
      );

      testWidgets(
        'when you click Disk, herdr and then Worktrees, '
        'then each worktree opens under it with its branch, the largest first, s136-wt detached.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, find.text('herdr'));

          await tapInMachine(tester, find.text('Worktrees'));

          expect(
            machineWordsBetween(
              tester,
              'herdr-cloud  cloud',
              'Lands and reviews',
            ),
            [
              'herdr-cloud  cloud',
              '14.8 GB',
              'command-phone  phone',
              '7.3 GB',
              'command-light  light',
              '6.0 GB',
              'herdr-platform  platform',
              '900 MB',
              's136-wt  detached',
              '260 MB',
            ],
          );
        },
      );

      testWidgets('when you click Disk, herdr and then ‹, '
          'then its projects show again, and herdr closes.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await tapInMachine(tester, find.text('herdr'));

        await tapInMachine(tester, findGlyph(Glyphs.back));

        expect(inMachinePanel(find.text('PROJECTS')), findsOneWidget);
        expect(inMachinePanel(find.text('Its folder')), findsNothing);
      });

      testWidgets('when you click Disk and then ↻, '
          'then the server is asked to measure the disk.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        await tapInMachine(tester, findGlyph(Glyphs.reload));

        expect(backend.diskMeasures, 1);
      });

      testWidgets(
        "when you click CPU and then Disk's tile, "
        'then the server is asked to measure the disk, its reading over ten minutes old.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          await tapInMachine(tester, find.text('Disk'));

          expect(backend.diskMeasures, 1);
        },
      );

      testWidgets(
        "when you click CPU and then Memory's tile, "
        "then the tiles' raised ground starts sliding from CPU's tile toward Memory's.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.cpu));
          final from = tester.getRect(inMachinePanel(find.byType(TabMark)));

          await tester.tap(inMachinePanel(find.text('Memory')));
          await tester.pump();
          await tester.pump(midMotion);
          final sliding = tester.getRect(inMachinePanel(find.byType(TabMark)));
          await tester.pump(motionLimit);
          final to = tester.getRect(inMachinePanel(find.byType(TabMark)));

          expect(sliding.left, inExclusiveRange(from.left, to.left));
        },
      );

      testWidgets(
        "when you click CPU and then Memory's tile, "
        "then the tiles' raised ground stands under Memory within motion.md's limit.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.cpu));

          await tester.tap(inMachinePanel(find.text('Memory')));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(pickedTile(tester), 'Memory');
        },
      );

      testWidgets(
        'when you click Disk and then herdr, '
        "then herdr's view starts rising into place as its projects fade out.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          await tester.tap(inMachinePanel(find.text('herdr')));
          await tester.pump();
          await tester.pump(midMotion);
          final rising = belowTiles(tester, find.text('Its folder'));
          final leaving = inMachinePanel(
            find.text('PROJECTS'),
          ).evaluate().length;
          await tester.pump(motionLimit);
          final risen = belowTiles(tester, find.text('Its folder'));

          expect(rising, greaterThan(risen));
          expect(leaving, 1);
        },
      );

      testWidgets('when you click Disk and then herdr, '
          "then herdr's view alone shows within motion.md's limit.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        await tester.tap(inMachinePanel(find.text('herdr')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(inMachinePanel(find.text('PROJECTS')), findsNothing);
        expect(inMachinePanel(find.text('Its folder')), findsOneWidget);
      });

      testWidgets(
        'when you click Disk, herdr and then ‹, '
        'then its projects start coming down into place as herdr fades out.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, find.text('herdr'));

          await tester.tap(inMachinePanel(findGlyph(Glyphs.back)));
          await tester.pump();
          await tester.pump(midMotion);
          final coming = belowTiles(tester, find.text('PROJECTS'));
          final leaving = inMachinePanel(
            find.text('Its folder'),
          ).evaluate().length;
          await tester.pump(motionLimit);
          final come = belowTiles(tester, find.text('PROJECTS'));

          expect(coming, lessThan(come));
          expect(leaving, 1);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and This PC on design page 24, its six agents among the shell page's chats, "
    "when you click CPU and then Memory's tile, "
    "then one frame moves the tiles' raised ground under Memory.",
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(
        tester,
        FakeBackend(chats: ChatState.atRest, machine: MachineDrawn.pc),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await tester.tap(inMachinePanel(find.text('Memory')));
      await tester.pump();

      expect(pickedTile(tester), 'Memory');
    },
  );

  testWidgets(
    "Given reduced motion and This PC on design page 24, its disk measured 14 minutes before, "
    'when you click Disk and then herdr, '
    "then one frame shows herdr's view alone.",
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        ),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      await tester.tap(inMachinePanel(find.text('herdr')));
      await tester.pump();

      expect(inMachinePanel(find.text('PROJECTS')), findsNothing);
      expect(inMachinePanel(find.text('Its folder')), findsOneWidget);
    },
  );

  group(
    "Given This PC with WSL, Retry fix's agent alone holding 2 GB of its 80 GB, and Machine open on CPU's tile,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          machine: agentsHolding(retryFix: 2, search: null),
        );
      });

      testWidgets('when you click RAM on the status bar, '
          "then Machine stays open, on Memory's tile.", (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, barFigure(Glyphs.cpu));

        await tester.tap(barFigure(Glyphs.ram));
        await settle(tester);

        expect(machinePanel, findsOneWidget);
        expect(pickedTile(tester), 'Memory');
      });

      testWidgets('when you click RAM on the status bar and then RAM again, '
          'then Machine closes.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, barFigure(Glyphs.cpu));

        await tester.tap(barFigure(Glyphs.ram));
        await settle(tester);
        await tester.tap(barFigure(Glyphs.ram));
        await settle(tester);

        expect(machinePanel, findsNothing);
      });

      testWidgets('when you click RAM on the status bar, '
          "then one frame later the panel's height is gliding.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, barFigure(Glyphs.cpu));

        await tester.tap(barFigure(Glyphs.ram));
        await tester.pump();

        expect(moving(tester), isTrue);
      });

      testWidgets(
        'when you click RAM on the status bar, '
        "then halfway the panel's height lies between CPU's and Memory's taller one.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, barFigure(Glyphs.cpu));
          final onCpu = tester.getRect(machinePanel).height;

          await tester.tap(barFigure(Glyphs.ram));
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getRect(machinePanel).height;
          await settle(tester);
          final onMemory = tester.getRect(machinePanel).height;

          expect(halfway, inExclusiveRange(onCpu, onMemory));
        },
      );

      testWidgets(
        'when you click RAM on the status bar, '
        "then halfway and once it settles the panel's foot stands where it stood on CPU.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, barFigure(Glyphs.cpu));
          final onCpu = tester.getRect(machinePanel).bottom;

          await tester.tap(barFigure(Glyphs.ram));
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getRect(machinePanel).bottom;
          await settle(tester);
          final onMemory = tester.getRect(machinePanel).bottom;

          expect(halfway, moreOrLessEquals(onCpu));
          expect(onMemory, moreOrLessEquals(onCpu));
        },
      );

      testWidgets(
        'when you click RAM on the status bar, '
        "then the panel's height settles at Memory's within motion.md's limit.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, barFigure(Glyphs.cpu));

          await tester.tap(barFigure(Glyphs.ram));
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, This PC with WSL, Retry fix's agent alone holding 2 GB of its 80 GB, and Machine open on CPU's tile, "
    'when you click RAM on the status bar, '
    "then one frame takes the panel to Memory's height, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          machine: agentsHolding(retryFix: 2, search: null),
        ),
      );
      await openMachinePanel(tester, barFigure(Glyphs.cpu));
      final onCpu = tester.getRect(machinePanel);

      await tester.tap(barFigure(Glyphs.ram));
      await tester.pump();
      final first = tester.getRect(machinePanel);
      final moves = moving(tester);
      await tester.pump(motionLimit);

      expect(first.height, isNot(onCpu.height));
      expect(first, tester.getRect(machinePanel));
      expect(moves, isFalse);
    },
  );

  testWidgets(
    "Given This PC's CPU busy with Search's implementer, a member whose chat its first prompt titles Implement the empty state, "
    'when you click CPU, '
    "then where it's busy names its row implementer.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: TeamState.chats,
          machine: Machine(
            cpu: 9,
            os: 'Windows 11',
            vm: 'WSL',
            holders: [
              MachineDrawn.agent(
                TeamState.implementer.id,
                memory: 1.2,
                cpu: 5,
                processes: 7,
              ),
            ],
          ),
        ),
      );

      await openMachinePanel(tester, barFigure(Glyphs.cpu));

      expect(
        machineWordsBetween(tester, "Where it's busy", 'REMAINING'),
        contains('implementer'),
      );
      expect(
        inMachinePanel(find.textContaining('Implement the empty state')),
        findsNothing,
      );
    },
  );

  group("Given This PC's disk measured five minutes before,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        machine: MachineDrawn.pc,
        disk: DiskReading(
          at: MachinePage.readAt.subtract(const Duration(minutes: 5)),
          other: 600 * MachineDrawn.gb,
        ),
      );
    });

    testWidgets("when you click CPU, and Disk's tile six minutes later, "
        'then the server is asked to measure the disk.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      await tester.pump(const Duration(minutes: 6));

      await tapInMachine(tester, find.text('Disk'));

      expect(backend.diskMeasures, 1);
    });

    testWidgets("when you click CPU and then Disk's tile, "
        'then the disk is measured no sooner than its hour.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await tapInMachine(tester, find.text('Disk'));

      expect(backend.diskMeasures, 0);
    });
  });

  group("Given This PC on Memory, Retry fix's agent alone holding 2 GB,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        machine: agentsHolding(retryFix: 2, search: null),
      );
    });

    testWidgets("when the next reading has Search's agent too, holding 1 GB, "
        "then Search's row starts opening in place as Remaining glides down.", (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      final stood = belowTiles(tester, find.text('REMAINING'));

      await tellMachine(tester, backend, agentsHolding(retryFix: 2, search: 1));
      await tester.pump(midMotion);
      final gliding = belowTiles(tester, find.text('REMAINING'));
      await tester.pump(motionLimit);
      final glided = belowTiles(tester, find.text('REMAINING'));

      expect(gliding, inExclusiveRange(stood, glided));
    });

    testWidgets(
      "when the next reading has Search's agent too, holding 1 GB, "
      "then Search's row stands open under Retry fix's within motion.md's limit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tellMachine(
          tester,
          backend,
          agentsHolding(retryFix: 2, search: 1),
        );
        await tester.pump(motionLimit);

        expect(machineWordsBetween(tester, 'Retry fix', 'REMAINING'), [
          'Retry fix',
          '2.0 GB',
          'Search',
          '1.0 GB',
        ]);
      },
    );
  });

  testWidgets(
    "Given reduced motion and This PC on Memory, Retry fix's agent alone holding 2 GB, "
    "when the next reading has Search's agent too, holding 1 GB, "
    "then one frame opens Search's row whole, Remaining where it ends.",
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: agentsHolding(retryFix: 2, search: null),
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      await tellMachine(tester, backend, agentsHolding(retryFix: 2, search: 1));
      final first = belowTiles(tester, find.text('REMAINING'));
      await tester.pump(motionLimit);

      expect(first, belowTiles(tester, find.text('REMAINING')));
      expect(inMachinePanel(find.text('Search')), findsOneWidget);
    },
  );

  group(
    "Given This PC on Memory, Retry fix's agent holding 2 GB and Search's 1 GB,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          machine: agentsHolding(retryFix: 2, search: 1),
        );
      });

      testWidgets(
        "when the next reading has Search's at 3 GB, "
        "then Search's row stays under Retry fix's, its figure changing in place.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          final stood = tester.getTopLeft(inMachinePanel(find.text('Search')));

          await tellMachine(
            tester,
            backend,
            agentsHolding(retryFix: 2, search: 3),
          );

          expect(tester.getTopLeft(inMachinePanel(find.text('Search'))), stood);
          expect(machineWordsBetween(tester, 'Search', 'REMAINING'), [
            'Search',
            '3.0 GB',
          ]);
        },
      );

      testWidgets(
        "when the next reading has Search's agent gone, "
        "then Search's row starts folding away in place as Remaining glides up.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          final stood = belowTiles(tester, find.text('REMAINING'));

          await tellMachine(
            tester,
            backend,
            agentsHolding(retryFix: 2, search: null),
          );
          await tester.pump(midMotion);
          final gliding = belowTiles(tester, find.text('REMAINING'));
          await tester.pump(motionLimit);
          final glided = belowTiles(tester, find.text('REMAINING'));

          expect(gliding, inExclusiveRange(glided, stood));
        },
      );

      testWidgets("when the next reading has Search's agent gone, "
          "then Search's row is gone within motion.md's limit.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tellMachine(
          tester,
          backend,
          agentsHolding(retryFix: 2, search: null),
        );
        await tester.pump(motionLimit);

        expect(inMachinePanel(find.text('Search')), findsNothing);
      });

      testWidgets(
        "when the next reading has Search's at 3 GB, and Machine closes and opens on Memory again, "
        "then Search's row stands above Retry fix's.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          await tellMachine(
            tester,
            backend,
            agentsHolding(retryFix: 2, search: 3),
          );
          await tapInMachine(tester, findGlyph(Glyphs.x));

          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          expect(
            tester.getTopLeft(inMachinePanel(find.text('Search'))).dy,
            lessThan(
              tester.getTopLeft(inMachinePanel(find.text('Retry fix'))).dy,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given This PC on Memory, five of design page 24's agents, all but Triage's, and 1 more open under the first four, "
    "when the next reading has Triage's agent too, "
    "then Triage's row starts opening in place under 2 more as Ruddr's glide down.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: pcWithout(ChatState.triage.id),
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('1 more'));
      final stood = belowTiles(tester, find.text('RUDDR'));

      await tellMachine(tester, backend, MachineDrawn.pc);
      await tester.pump(midMotion);
      final gliding = belowTiles(tester, find.text('RUDDR'));
      await tester.pump(motionLimit);
      final glided = belowTiles(tester, find.text('RUDDR'));

      expect(gliding, inExclusiveRange(stood, glided));
    },
  );

  testWidgets(
    "Given herdr's Worktrees open on Disk, its one worktree herdr-cloud, "
    "when the next reading has command-phone's worktree too, "
    "then command-phone's row starts opening in place as Lands and reviews glides down.",
    (tester) async {
      final backend = FakeBackend(
        projects: Projects.all,
        machine: MachineDrawn.pc,
        disk: herdrWorktrees(['herdr-cloud']),
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.disk));
      await tapInMachine(tester, find.text('herdr'));
      await tapInMachine(tester, find.text('Worktrees'));
      final stood = belowTiles(tester, find.text('Lands and reviews'));

      backend.disk = herdrWorktrees(['herdr-cloud', 'command-phone']);
      await deliver(tester);
      await tester.pump(midMotion);
      final gliding = belowTiles(tester, find.text('Lands and reviews'));
      await tester.pump(motionLimit);
      final glided = belowTiles(tester, find.text('Lands and reviews'));

      expect(gliding, inExclusiveRange(stood, glided));
    },
  );

  testWidgets(
    "Given This PC's Remaining with Claude's week and Fable's and Codex's week, "
    "when the next reading has Claude's five hours too, "
    "then Claude's 5 h row starts opening in place as Codex's glides down.",
    (tester) async {
      final backend = FakeBackend(
        machine: Machine(
          cpu: 48,
          remaining: [
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      final stood = belowTiles(tester, find.text('Codex'));

      await tellMachine(
        tester,
        backend,
        Machine(
          cpu: 48,
          remaining: [
            MachinePage.claudeFiveHours,
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      await tester.pump(midMotion);
      final gliding = belowTiles(tester, find.text('Codex'));
      await tester.pump(motionLimit);
      final glided = belowTiles(tester, find.text('Codex'));

      expect(gliding, inExclusiveRange(stood, glided));
    },
  );

  testWidgets(
    'Given two projects both named api, in /work/one/api and /work/two/api, each measured, '
    'when you click Disk, '
    'then each has its own row, with its own figure.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          projects: const [
            Project(
              id: ProjectId(71),
              name: 'api',
              folder: '/work/one/api',
              palette: ProjectPalette.blue,
            ),
            Project(
              id: ProjectId(72),
              name: 'api',
              folder: '/work/two/api',
              palette: ProjectPalette.teal,
            ),
          ],
          machine: MachineDrawn.mac,
          disk: DiskReading(
            at: MachinePage.readAt,
            projects: [
              ProjectDisk(
                project: const ProjectId(71),
                folder: 3 * MachineDrawn.gb,
              ),
              ProjectDisk(
                project: const ProjectId(72),
                folder: 2 * MachineDrawn.gb,
              ),
            ],
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      expect(machineWordsBetween(tester, 'PROJECTS', 'RUDDR'), [
        'PROJECTS',
        '5.0 GB',
        'api',
        '3.0 GB',
        'api',
        '2.0 GB',
      ]);
    },
  );

  testWidgets(
    "Given This PC with WSL holding 41 of its 80 GB, but who holds what wasn't read, "
    'when you click RAM, '
    "then the bracket under Memory's big bar says so, spanning what WSL holds.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: const Machine(
            ramTotal: 80 * MachineDrawn.gb,
            ramUsed: 42 * MachineDrawn.gb,
            wslHolds: 41 * MachineDrawn.gb,
            os: 'Windows 11',
            vm: 'WSL',
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final bar = tester.getRect(
        inMachinePanel(
          find.descendant(
            of: find.byType(MachineBigBar),
            matching: find.byType(StackedBar),
          ),
        ),
      );
      expect(
        tester.getCenter(inMachinePanel(find.text('WSL holds 41 GB'))).dx,
        moreOrLessEquals(bar.left + bar.width * 41 / 80 / 2, epsilon: 1),
      );
    },
  );

  testWidgets(
    "Given reduced motion and This PC on design page 24, its six agents among the shell page's chats, "
    'when you click RAM and then 2 more, '
    'then one frame opens its rows whole.',
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        ),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      await tester.tap(inMachinePanel(find.text('2 more')));
      await tester.pump();
      final first = tester.getSize(openedUnderMore).height;
      // A popover laid out from its control reads it again in each frame,
      // which the tester counts as motion: its rows are read past the
      // limit instead.
      await tester.pump(motionLimit);

      expect(first, tester.getSize(openedUnderMore).height);
      expect(first, greaterThan(0));
    },
  );

  group(
    "Given This Mac on design page 24, macOS 27, three of the shell page's chats its agents, and its disk measured 14 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.mac,
          disk: MachineDrawn.macDisk,
        );
      });

      testWidgets('when you click RAM, '
          'then its head names This Mac, and its system macOS 27.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(panelWords(tester).take(2), ['This Mac', 'macOS 27']);
      });

      testWidgets('when you click RAM, '
          'then no bracket stands under its big bar, and nothing is held.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(inMachinePanel(find.textContaining('holds')), findsNothing);
        expect(
          [
            for (final part
                in tester
                    .widget<MachineBigBar>(
                      inMachinePanel(find.byType(MachineBigBar)),
                    )
                    .parts)
              part.group,
          ],
          [MachineGroup.work, MachineGroup.ruddr, MachineGroup.other],
        );
      });

      testWidgets('when you click Disk, '
          'then the rest of its disk reads Other, with macOS as its fact.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(machineWordsBetween(tester, 'OTHER', 'REMAINING'), [
          'OTHER',
          '532 GB',
          'Other',
          '532 GB',
          'macOS',
        ]);
      });
    },
  );

  testWidgets(
    "Given This PC with its server and hc in WSL, their memory not read, "
    'when you click RAM, '
    'then Server and hc reads –.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: Machine(
            ramTotal: 80 * MachineDrawn.gb,
            ramUsed: 42 * MachineDrawn.gb,
            os: 'Windows 11',
            vm: 'WSL',
            holders: const [
              MachineHolder(
                group: MachineGroup.ruddr,
                kind: HolderKind.server,
                inVm: true,
                processes: 3,
              ),
            ],
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(machineWordsBetween(tester, 'Server and hc', 'REMAINING'), [
        'Server and hc',
        '–',
        'WSL',
      ]);
    },
  );
}
