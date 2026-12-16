import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/machine_parts_test.dart' show detailBackend;
import '../support/machine.dart';

// L210 on the phone: the Machine panel's sheet opens its rows to their
// parts with a tap, as the window's panel does with a click (design page
// 24's round 2; machine.md, *A row opens in place to its parts*), each
// part's fact under its name.

void main() {
  group(
    "Given the phone, This PC on design page 24's round 2, Ruddr's team its agents, each with its parts, and its disk measured 14 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = detailBackend();
      });

      testWidgets(
        "when the machine's sheet opens and you tap Memory and then app-implementer, "
        'then its parts stand under it, its own process first, each with what it runs and its figure.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Memory'));

          await tapInMachine(tester, find.text('app-implementer'));

          expect(machineWordsBetween(tester, 'app-implementer', '7 more'), [
            'app-implementer',
            '23 processes',
            '3.9 GB',
            'Main agent process',
            'Claude, Opus',
            '350 MB',
            'Tests',
            'A131 · flutter test',
            '3.1 GB',
            'Agent tools',
            'git, dart and 15 more',
            '450 MB',
          ]);
        },
      );

      testWidgets(
        "when the machine's sheet opens and you tap Memory, app-implementer and then Ruddr Coordinator, "
        "then Ruddr Coordinator's parts stand under it, and app-implementer's are gone.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Memory'));
          await tapInMachine(tester, find.text('app-implementer'));

          await tapInMachine(tester, find.text('Ruddr Coordinator'));

          expect(machineWordsBetween(tester, 'Ruddr Coordinator', '7 more'), [
            'Ruddr Coordinator',
            '41 processes',
            '6.2 GB',
            'Main agent process',
            'Claude, Opus',
            '410 MB',
            'Tests',
            'S163 · dart test',
            '4.9 GB',
            'Language servers',
            'dart language-server',
            '614 MB',
            'Agent tools',
            'git and bash',
            '307 MB',
            'app-implementer',
            '23 processes',
            '3.9 GB',
          ]);
        },
      );

      testWidgets(
        "when the machine's sheet opens and you tap Memory and then 7 more, "
        'then its row keeps its name alone, its agents standing under it with their figures.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Memory'));

          await tapInMachine(tester, find.text('7 more'));

          expect(machineWordsBetween(tester, '7 more', 'server-implementer'), [
            '7 more',
            'light-implementer',
            '9 processes',
            '1.6 GB',
          ]);
        },
      );

      testWidgets("when the machine's sheet opens, "
          "then Server and hc's row has its chevron.", (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        expect(chevronsOn(tester, 'Server and hc'), findsOneWidget);
      });

      testWidgets(
        "when the machine's sheet opens, "
        "then the app's and its pages' row, which has no parts, has no chevron.",
        (tester) async {
          await showPhone(tester, backend);

          await openMachineSheet(tester);

          expect(chevronsOn(tester, 'The app and its pages'), findsNothing);
        },
      );

      testWidgets(
        "when the machine's sheet opens and you tap Disk, kestrel, Worktrees and then kestrel-cloud, "
        'then its parts stand under it, each with the folders found.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);
          await tapInMachine(tester, find.text('Disk'));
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
              'used today',
              '34.1 GB',
              'Scratch',
              '.fidelity, 104 folders',
              '33.6 GB',
              'Tool caches',
              '.dart_tool',
              '102 MB',
              'Source',
              'tracked by git',
              '389 MB',
              'Untracked',
              'notes.md',
              '20 MB',
            ],
          );
        },
      );
    },
  );
}
