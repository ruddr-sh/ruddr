import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// L210: a row of Machine opens in place to its parts (design page 24's
// round 2, design/machine/detail.html; machine.md, *A row opens in place
// to its parts*): an agent's, the server's, a worktree's and a project's
// folder's, one open at a time in a list; an opened "N more" drops its own
// figure and bar.

/// Ruddr's team as This PC's agents, its projects, and the round's PC
/// with where its disk goes.
FakeBackend detailBackend() => FakeBackend(
  chats: MachineDetail.chats,
  projects: Projects.all,
  machine: MachineDetail.pc,
  disk: MachineDetail.pcDisk,
);

/// The parts app-implementer's row opens to, as the Fold under it holds
/// them.
Finder get openedUnderAppImplementer => inMachinePanel(
  find.ancestor(
    of: find.text('Main agent process'),
    matching: find.byType(Fold),
  ),
);

void main() {
  group(
    "Given This PC on design page 24's round 2, Ruddr's team its agents, each with its parts, and its disk measured 14 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = detailBackend();
      });

      testWidgets(
        'when you click RAM and then app-implementer, '
        'then its parts stand under it, its own process first, each with its figure and what it runs.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          await tapInMachine(tester, find.text('app-implementer'));

          expect(
            machineWordsBetween(tester, 'app-implementer', 'light-implementer'),
            [
              'app-implementer',
              '3.9 GB',
              '23 processes',
              'Main agent process',
              '350 MB',
              'Claude, Opus',
              'Tests',
              '3.1 GB',
              'A131 · flutter test',
              'Agent tools',
              '450 MB',
              'git, dart and 15 more',
            ],
          );
        },
      );

      testWidgets(
        'when you click RAM, app-implementer and then light-implementer, '
        "then light-implementer's parts stand under it, and app-implementer's are gone.",
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          await tapInMachine(tester, find.text('app-implementer'));

          await tapInMachine(tester, find.text('light-implementer'));

          expect(
            machineWordsBetween(
              tester,
              'app-implementer',
              'server-implementer',
            ),
            [
              'app-implementer',
              '3.9 GB',
              '23 processes',
              'light-implementer',
              '1.6 GB',
              '9 processes',
              'Main agent process',
              '307 MB',
              'Claude, Opus',
              'Tests',
              '1.1 GB',
              'L210 · flutter test',
              'Agent tools',
              '205 MB',
              'git and dart',
            ],
          );
        },
      );

      testWidgets('when you click RAM and then app-implementer twice, '
          'then its parts are gone.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));
        await tapInMachine(tester, find.text('app-implementer'));

        await tapInMachine(tester, find.text('app-implementer'));

        expect(inMachinePanel(find.text('Main agent process')), findsNothing);
      });

      testWidgets('when you click RAM and then app-implementer, '
          'then its parts start opening downward from it.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tester.tap(inMachinePanel(find.text('app-implementer')));
        await tester.pump();
        await tester.pump(midMotion);
        final opening = tester.getSize(openedUnderAppImplementer).height;
        await settle(tester);
        final opened = tester.getSize(openedUnderAppImplementer).height;

        expect(opening, inExclusiveRange(0, opened));
      });

      testWidgets(
        'when you click RAM and then 5 more, '
        'then its row keeps its name alone, its agents standing under it with their figures.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          await tapInMachine(tester, find.text('5 more'));

          expect(machineWordsBetween(tester, '5 more', 'server-reviewer'), [
            '5 more',
            'platform-implementer',
            '614 MB',
            '4 processes',
          ]);
        },
      );

      testWidgets(
        "when you click RAM, 5 more and platform-implementer, and the next reading has app-implementer's agent gone, "
        'then platform-implementer stands in the four with its parts still under it (L362).',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          await tapInMachine(tester, find.text('5 more'));
          await tapInMachine(tester, find.text('platform-implementer'));

          await tellMachine(
            tester,
            backend,
            withoutAgentOf(MachineDetail.pc, MachineDetail.appImplementer.id),
          );
          await settle(tester);

          expect(
            machineWordsBetween(tester, 'platform-implementer', '4 more'),
            [
              'platform-implementer',
              '614 MB',
              '4 processes',
              'Main agent process',
              '410 MB',
              'Claude, Opus',
              'Agent tools',
              '205 MB',
              'git and dart',
            ],
          );
        },
      );

      testWidgets(
        "when you click RAM and app-implementer, the next reading has its agent gone and the one after has it back, and you click 5 more, "
        'then app-implementer stands under 5 more, after the others, with its parts still under it (L362).',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));
          await tapInMachine(tester, find.text('app-implementer'));
          await tellMachine(
            tester,
            backend,
            withoutAgentOf(MachineDetail.pc, MachineDetail.appImplementer.id),
          );
          await settle(tester);
          await tellMachine(tester, backend, MachineDetail.pc);
          await settle(tester);

          await tapInMachine(tester, find.text('5 more'));

          expect(machineWordsBetween(tester, 'server-implementer-2', 'RUDDR'), [
            'server-implementer-2',
            '307 MB',
            '2 processes',
            'app-implementer',
            '3.9 GB',
            '23 processes',
            'Main agent process',
            '350 MB',
            'Claude, Opus',
            'Tests',
            '3.1 GB',
            'A131 · flutter test',
            'Agent tools',
            '450 MB',
            'git, dart and 15 more',
          ]);
        },
      );

      testWidgets('when you click RAM, '
          "then Server and hc's row has its chevron.", (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(chevronsOn(tester, 'Server and hc'), findsOneWidget);
      });

      testWidgets('when you click RAM, '
          "then the app's row, which has no parts, has no chevron.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(chevronsOn(tester, 'The app'), findsNothing);
      });

      testWidgets(
        'when you click RAM and then Server and hc, '
        'then its main process, hc, its land check and its language servers stand under it, each with what it runs for.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.ram));

          await tapInMachine(tester, find.text('Server and hc'));

          expect(machineWordsBetween(tester, 'Server and hc', 'OTHER'), [
            'Server and hc',
            '4.6 GB',
            'WSL',
            'Main process',
            '1.0 GB',
            'ruddr-server',
            'Herdr-core (hc)',
            '17 MB',
            'hc serve',
            'Land checks',
            '3.0 GB',
            'L203 · flutter test',
            'Language servers',
            '600 MB',
            "S147's review",
          ]);
        },
      );

      testWidgets(
        'when you click Disk, kestrel, Worktrees and then kestrel-cloud, '
        'then its parts stand under it, each with the folders found.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, find.text('kestrel'));
          await tapInMachine(tester, find.text('Worktrees'));

          await tapInMachine(tester, find.text('kestrel-cloud  cloud'));

          expect(
            machineWordsBetween(
              tester,
              'kestrel-cloud  cloud',
              'command-phone  phone',
            ),
            [
              'kestrel-cloud  cloud',
              '34.1 GB',
              'used today',
              'Scratch',
              '33.6 GB',
              '.fidelity, 104 folders',
              'Tool caches',
              '102 MB',
              '.dart_tool',
              'Source',
              '389 MB',
              'tracked by git',
              'Untracked',
              '20 MB',
              'notes.md',
            ],
          );
        },
      );

      testWidgets('when you click Disk, kestrel and then Worktrees, '
          'then each worktree says when it was last used.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await tapInMachine(tester, find.text('kestrel'));

        await tapInMachine(tester, find.text('Worktrees'));

        expect(
          machineWordsBetween(
            tester,
            'command-phone  phone',
            'kestrel-platform  platform',
          ),
          [
            'command-phone  phone',
            '7.1 GB',
            'used 10 days ago',
            'command-light  light',
            '6.5 GB',
            'used today',
          ],
        );
      });

      testWidgets(
        'when you click Disk, kestrel, Worktrees and then its folder, '
        'then its folder opens to its parts, its git history among them, and the worktrees close.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, find.text('kestrel'));
          await tapInMachine(tester, find.text('Worktrees'));

          await tapInMachine(tester, find.text('Its folder'));

          expect(
            machineWordsBetween(tester, 'Its folder', 'Lands and reviews'),
            [
              'Its folder',
              '1.7 GB',
              '~/code/kestrel',
              'Tool caches',
              '410 MB',
              '.dart_tool',
              'Source',
              '410 MB',
              'tracked by git',
              'Git history',
              '922 MB',
              '.git',
              'Worktrees',
              '50.0 GB',
              '9 worktrees',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and This PC on design page 24's round 2, Ruddr's team its agents, each with its parts, "
    'when you click RAM and then app-implementer, '
    'then one frame opens its parts whole.',
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(tester, detailBackend());
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      await tester.tap(inMachinePanel(find.text('app-implementer')));
      await tester.pump();
      final first = tester.getSize(openedUnderAppImplementer).height;
      // A popover laid out from its control reads it again in each frame,
      // which the tester counts as motion: its rows are read past the
      // limit instead.
      await tester.pump(motionLimit);

      expect(first, tester.getSize(openedUnderAppImplementer).height);
      expect(first, greaterThan(0));
    },
  );
}
