import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/threads.dart' show iconNamed;

// Windows' figures once their PowerShell loop stopped, on the phone (A193):
// Machine's sheet says why over its tiles, and starts them again, as the
// panel does on the desktop; Home's foot reads – for each, as for any
// figure the server doesn't have.

/// The Machine sheet's line saying Windows' figures stopped, and why.
Finder get stoppedLine =>
    inMachinePanel(find.textContaining("Windows' figures stopped updating"));

void main() {
  group(
    "Given the phone, and this PC with Windows' figures stopped, as Windows' PowerShell isn't where WSL puts its drive,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(machine: MachineDrawn.stopped));

      testWidgets(
        'when it shows, '
        "then Home's foot reads – for CPU, Memory and Disk, with no Try again.",
        (tester) async {
          await showPhone(tester, backend);

          expect(
            (
              unread: onFoot(find.text('–')).evaluate().length,
              start: onFoot(iconNamed('Try again')).evaluate().length,
            ),
            (unread: 3, start: 0),
          );
        },
      );

      testWidgets(
        "when the foot's machine is tapped, "
        "then Machine's sheet says Windows' figures stopped updating, then why, over its tiles.",
        (tester) async {
          await showPhone(tester, backend);

          await openMachineSheet(tester);

          expect(
            (
              says: tester.widget<Text>(stoppedLine).textSpan!.toPlainText(),
              over:
                  tester.getRect(stoppedLine).bottom <=
                  tester.getRect(inMachinePanel(find.text('CPU'))).top,
            ),
            (
              says:
                  "Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
              over: true,
            ),
          );
        },
      );

      testWidgets(
        "when the foot's machine is tapped and the machine comes again with its figures, "
        "then the sheet's line is gone, its tiles reading CPU at 23%, Memory at 53% and Disk at 89%.",
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tellMachine(tester, backend, MachineDrawn.pc);
          await tester.pump(motionLimit);

          expect(
            (
              line: stoppedLine.evaluate().length,
              tiles: machineWordsBetween(
                tester,
                'CPU',
                "Where it's busy",
              ).join(' '),
            ),
            (line: 0, tiles: 'CPU 23% Memory 53% Disk 89%'),
          );
        },
      );

      testWidgets(
        "when the foot's machine and the sheet's Try again are tapped, "
        'then the server is asked to start them once.',
        (tester) async {
          await showPhone(tester, backend);
          await openMachineSheet(tester);

          await tester.tap(inMachinePanel(iconNamed('Try again')));
          await tester.pump();

          expect(backend.loopStarts, 1);
        },
      );
    },
  );
}
