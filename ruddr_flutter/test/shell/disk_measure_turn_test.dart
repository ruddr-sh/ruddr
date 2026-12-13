import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// This PC's ↻ while the disk is measured (page 66's `#disk`; machine.md,
// *Where it's kept*; motion.md, *Nothing else moves*; A239): it turns
// while the server says a measure runs, from your click or one it started
// on its own, and stands where it started as the reading comes.

/// Disk's ↻ in the Machine panel.
final measure = inMachinePanel(findGlyph(Glyphs.reload));

void main() {
  group(
    "Given This PC on design page 24, its disk measured 14 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        );
      });

      testWidgets(
        'when you click Disk and then ↻, '
        'then ↻ stands turned from where it started, as the disk is measured.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          await tapInMachine(tester, measure);

          expect(turnOf(tester, measure), isNot(closeTo(0, 1e-6)));
        },
      );

      testWidgets('when you click Disk, ↻, and a quarter of its round passes, '
          'then ↻ has turned on from where it stood.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await tapInMachine(tester, measure);
        final stood = turnOf(tester, measure);

        await tester.pump(Motion.full.turn ~/ 4);

        expect(turnOf(tester, measure), isNot(closeTo(stood, 1e-6)));
      });

      testWidgets(
        "when you click Disk, ↻, and the disk's reading comes, "
        'then ↻ stands where it started, and the title says measured just now.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));
          await tapInMachine(tester, measure);

          backend.disk = DiskReading(at: MachinePage.readAt);
          await deliver(tester);

          expect(
            (
              turn: turnOf(tester, measure),
              justNow: tester.any(
                inMachinePanel(find.text('measured just now')),
              ),
            ),
            (turn: 0.0, justNow: true),
          );
        },
      );

      testWidgets('when you click Disk, ↻, and ↻ again while it turns, '
          'then the server is asked to measure the disk once.', (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await tapInMachine(tester, measure);

        await tapInMachine(tester, measure);

        expect(backend.diskMeasures, 1);
      });

      testWidgets(
        'when you click Disk and the server starts a measure on its own, '
        'then ↻ stands turned from where it started, with nothing asked of the server.',
        (tester) async {
          await showDesktop(tester, backend);
          await openMachinePanel(tester, findGlyph(Glyphs.disk));

          backend.measureDiskOnItsOwn();
          await deliver(tester);
          await tester.pump(Motion.full.turn ~/ 4);

          expect(
            (
              turned: turnOf(tester, measure) > 1e-6,
              asked: backend.diskMeasures,
            ),
            (turned: true, asked: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and This PC on design page 24, its disk measured 14 minutes before, '
    'when you click Disk, ↻, and a quarter of its round passes, '
    'then ↻ stands where it started while the disk is measured.',
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        projects: Projects.all,
        machine: MachineDrawn.pc,
        disk: MachineDrawn.pcDisk,
      );
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.disk));
      await tapInMachine(tester, measure);

      await tester.pump(Motion.full.turn ~/ 4);

      expect(
        (turn: turnOf(tester, measure), asked: backend.diskMeasures),
        (turn: 0.0, asked: 1),
      );
    },
  );

  testWidgets(
    'Given This PC on design page 24, its disk measured 43 seconds before, '
    'when you click Disk and it stays open 18 seconds, '
    'then its title says measured 1 min ago.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: DiskReading(
            at: MachinePage.readAt.subtract(const Duration(seconds: 43)),
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.disk));
      await tester.pump(const Duration(seconds: 18));

      expect(inMachinePanel(find.text('measured 1 min ago')), findsOneWidget);
    },
  );

  testWidgets('Given This PC on design page 24, its disk never measured, '
      'when you click Disk, the server measures it on its own, and then refuses to, each time the app watches it again, '
      "then Disk says it couldn't measure the disk, and why.", (tester) async {
    final backend = FakeBackend(
      projects: Projects.all,
      machine: MachineDrawn.pc,
    );
    await showDesktop(tester, backend);

    await openMachinePanel(tester, findGlyph(Glyphs.disk));
    backend.measureDiskOnItsOwn();
    await deliver(tester);
    backend.refuseDisk(const Refused('Disk access denied'));
    // The app watches it again a few times, each refused, before it says
    // it failed.
    for (var second = 0; second < 120; second++) {
      if (tester.any(inMachinePanel(find.text("Couldn't measure the disk")))) {
        break;
      }
      await tester.pump(const Duration(seconds: 1));
    }

    expect(
      (
        failed: tester.any(
          inMachinePanel(find.text("Couldn't measure the disk")),
        ),
        why: tester.any(inMachinePanel(find.text('Disk access denied'))),
      ),
      (failed: true, why: true),
    );
  });
}
