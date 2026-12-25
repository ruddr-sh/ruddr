import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show DiskReading;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show deliver, findGlyph;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart' show setReducedMotion;
import 'state_today_test.dart' show pressBack;

void main() {
  group(
    "Given the phone, This PC on design page 24, Windows 11 with WSL, six of the shell page's chats its agents, and its disk measured 14 minutes before,",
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

      testWidgets("when you tap Home's foot, "
          "then Machine's sheet opens on CPU's tile, the one picked first.", (
        tester,
      ) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        expect(pickedTile(tester), 'CPU');
      });

      testWidgets(
        "when you tap Home's foot, pick Disk, close the sheet and tap the foot again, "
        "then the sheet opens on Disk's tile, the one picked last.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);

          await openMachineSheet(tester);

          expect(pickedTile(tester), 'Disk');
        },
      );

      testWidgets("when you tap Home's foot, "
          'then its three tiles stand side by side, each as wide.', (
        tester,
      ) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        final cpu = tester.getRect(inMachinePanel(find.text('CPU')));
        final memory = tester.getRect(inMachinePanel(find.text('Memory')));
        final disk = tester.getRect(inMachinePanel(find.text('Disk')));
        expect([memory.top, disk.top], [cpu.top, cpu.top]);
        expect(
          memory.left - cpu.left,
          moreOrLessEquals(disk.left - memory.left, epsilon: 1),
        );
      });

      testWidgets("when you tap Home's foot and Memory, "
          'then the bracket under its big bar says WSL holds 41 GB.', (
        tester,
      ) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);

        await tapInMachine(tester, find.text('Memory'));

        expect(inMachinePanel(find.text('WSL holds 41 GB')), findsOneWidget);
      });

      testWidgets(
        "when you tap Home's foot and Memory, "
        "then two agents show by their chats' faces, Retry fix's and Search's, and 4 more under them with their 28 processes.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tapInMachine(tester, find.text('Memory'));

          expect(
            [
              for (final face in tester.widgetList<ChatAvatar>(
                inMachinePanel(find.byType(ChatAvatar)),
              ))
                face.chat.name,
            ],
            ['Retry fix', 'Search'],
          );
          expect(machineWordsBetween(tester, '4 more', 'RUDDR'), [
            '4 more',
            '28 processes',
            '4.9 GB',
          ]);
        },
      );

      testWidgets("when you tap Home's foot and Memory, "
          'then a row puts its fact under its name, from its start.', (
        tester,
      ) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);

        await tapInMachine(tester, find.text('Memory'));

        final name = tester.getRect(inMachinePanel(find.text('Retry fix')));
        final fact = tester.getRect(inMachinePanel(find.text('41 processes')));
        expect(fact.top, greaterThanOrEqualTo(name.bottom));
        expect(fact.left, name.left);
      });

      testWidgets("when you tap Home's foot, Memory and then 4 more, "
          'then the other four agents open under it.', (tester) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);
        await tapInMachine(tester, find.text('Memory'));

        await tapInMachine(tester, find.text('4 more'));

        expect(
          [
            for (final face in tester.widgetList<ChatAvatar>(
              inMachinePanel(find.byType(ChatAvatar)),
            ))
              face.chat.name,
          ],
          [
            'Retry fix',
            'Search',
            'Design pages',
            'Contagens',
            'Observações',
            'Triage',
          ],
        );
      });

      testWidgets(
        "when you tap Home's foot and Disk, "
        'then three projects show, the largest first, and 2 more under them, field_notebook and pebble_sync.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tapInMachine(tester, find.text('Disk'));

          expect(machineWordsBetween(tester, 'PROJECTS', 'RUDDR'), [
            'PROJECTS',
            '96.6 GB',
            'kestrel',
            '5 worktrees',
            '47.9 GB',
            'Basalt upkeep',
            '23.6 GB',
            'Larch',
            '14.2 GB',
            '2 more',
            'field_notebook, pebble_sync',
            '10.9 GB',
          ]);
        },
      );

      testWidgets("when you tap Home's foot, Disk and then kestrel, "
          'then kestrel opens in place, from its folder.', (tester) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);
        await tapInMachine(tester, find.text('Disk'));

        await tapInMachine(tester, find.text('kestrel'));

        expect(machineWordsBetween(tester, 'kestrel', 'Worktrees'), [
          'kestrel',
          '47.9 GB',
          'measured 14 min ago',
          'Its folder',
          '~/code/kestrel',
          '1.7 GB',
        ]);
      });

      testWidgets("when you tap Home's foot, Disk, kestrel and then ‹, "
          'then its projects show again, and kestrel closes.', (tester) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);
        await tapInMachine(tester, find.text('Disk'));
        await tapInMachine(tester, find.text('kestrel'));

        await tapInMachine(tester, findGlyph(Glyphs.back));

        expect(inMachinePanel(find.text('PROJECTS')), findsOneWidget);
        expect(inMachinePanel(find.text('Its folder')), findsNothing);
      });

      testWidgets(
        "when you tap Home's foot, Disk, kestrel and then Android's Back, "
        'then the sheet stays, its projects showing again, and kestrel closes (A225).',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));
          await tapInMachine(tester, find.text('kestrel'));

          await pressBack(tester);

          expect(
            (
              projects: inMachinePanel(find.text('PROJECTS')).evaluate().length,
              kestrel: inMachinePanel(
                find.text('Its folder'),
              ).evaluate().length,
            ),
            (projects: 1, kestrel: 0),
          );
        },
      );

      testWidgets(
        "when you tap Home's foot, Disk and then ↻, "
        'then the server is asked to measure the disk once, as Disk opens on its reading over ten minutes old, ↻ asking nothing more while that measure runs.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));

          await tapInMachine(tester, findGlyph(Glyphs.reload));

          expect(backend.diskMeasures, 1);
        },
      );

      testWidgets(
        "when you tap Home's foot and Disk, and a quarter of ↻'s round passes, "
        'then ↻ stands turned from where it started, as the measure Disk asked for runs.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tapInMachine(tester, find.text('Disk'));
          await tester.pump(Motion.full.turn ~/ 4);

          expect(
            turnOf(tester, inMachinePanel(findGlyph(Glyphs.reload))),
            isNot(closeTo(0, 1e-6)),
          );
        },
      );

      testWidgets(
        "when you tap Home's foot and Disk, and the reading of the measure Disk asked for comes, "
        'then ↻ stands where it started, and the title says measured just now.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));
          await tester.pump(Motion.full.turn ~/ 4);

          backend.disk = DiskReading(at: MachinePage.readAt);
          await deliver(tester);

          expect(
            (
              turn: turnOf(tester, inMachinePanel(findGlyph(Glyphs.reload))),
              justNow: tester.any(
                inMachinePanel(find.text('measured just now')),
              ),
            ),
            (turn: 0.0, justNow: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, the phone, and This PC on design page 24, its disk measured 14 minutes before, "
    "when you tap Home's foot and Disk, and a quarter of ↻'s round passes, "
    'then ↻ stands where it started while the measure Disk asked for runs.',
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
        machine: MachineDrawn.pc,
        disk: MachineDrawn.pcDisk,
      );
      await showPhone(tester, backend);
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));
      await tester.pump(Motion.full.turn ~/ 4);

      expect(
        (
          turn: turnOf(tester, inMachinePanel(findGlyph(Glyphs.reload))),
          asked: backend.diskMeasures,
        ),
        (turn: 0.0, asked: 1),
      );
    },
  );

  testWidgets(
    "Given the phone and This Mac on design page 24, macOS 27, three of the shell page's chats its agents, "
    "when you tap Home's foot and Memory, "
    'then no bracket stands under its big bar.',
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.mac,
          disk: MachineDrawn.macDisk,
        ),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Memory'));

      expect(inMachinePanel(find.textContaining('holds')), findsNothing);
    },
  );

  testWidgets(
    'Given the phone paired with this PC, Windows 11 with WSL, its disk measured, '
    "when you tap Home's foot and Disk, "
    'then the rest of its disk reads Windows, on C:, and Other in WSL.',
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        ),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      expect(machineWordsFrom(tester, 'OTHER').take(8), [
        'OTHER',
        '582 GB',
        'Windows',
        'C:',
        '398 GB',
        'Other in WSL',
        'WSL',
        '184 GB',
      ]);
    },
  );

  testWidgets('Given the phone paired with a Mac, macOS 27, its disk measured, '
      "when you tap Home's foot and Disk, "
      'then the rest of its disk reads Other, with macOS as its fact.', (
    tester,
  ) async {
    await showPhone(
      tester,
      FakeBackend(
        projects: Projects.all,
        machine: MachineDrawn.mac,
        disk: MachineDrawn.macDisk,
      ),
    );
    await openMachineSheet(tester);

    await tapInMachine(tester, find.text('Disk'));

    expect(machineWordsFrom(tester, 'OTHER').take(5), [
      'OTHER',
      '532 GB',
      'Other',
      'macOS',
      '532 GB',
    ]);
  });

  testWidgets(
    'Given the phone paired with a Linux machine, Ubuntu 24.04, its disk measured, '
    "when you tap Home's foot and Disk, "
    'then the rest of its disk reads Other, with Ubuntu as its fact.',
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.linux,
          disk: MachineDrawn.macDisk,
        ),
      );
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Disk'));

      expect(machineWordsFrom(tester, 'OTHER').take(5), [
        'OTHER',
        '532 GB',
        'Other',
        'Ubuntu',
        '532 GB',
      ]);
    },
  );

  testWidgets('Given the phone and no reading yet, '
      "when you tap Home's foot, "
      "then each tile's share reads –.", (tester) async {
    await showPhone(tester, FakeBackend());

    await openMachineSheet(tester);

    expect(machineWordsBetween(tester, 'CPU', "Where it's busy"), [
      'CPU',
      '–',
      'Memory',
      '–',
      'Disk',
      '–',
    ]);
  });
}
