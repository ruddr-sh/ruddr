import 'package:flutter/widgets.dart' show Padding, Row, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/system.dart' show setReducedMotion;
import '../support/threads.dart' show iconNamed, restOn;

// Windows' figures once their PowerShell loop stopped (A193; platform.md,
// *Windows with WSL*: it "stops after a few failed tries and says why in
// the bar"): each figure reads – and says why in its tip, ↻ after Disk
// starts them again, and Machine says why on a line over its tiles, with
// its own ↻; both fold away as the figures come again (S270; motion.md).

/// The Machine panel's line saying Windows' figures stopped, and why.
Finder get stoppedLine =>
    inMachinePanel(find.textContaining("Windows' figures stopped updating"));

/// How wide the fold around what [finder] finds stands now.
double foldWidthOf(WidgetTester tester, Finder finder) => tester
    .getSize(find.ancestor(of: finder, matching: find.byType(Fold)).first)
    .width;

/// How wide what the fold around what [finder] finds holds is, whole: as
/// it stands once it has opened.
double wholeWidthOf(WidgetTester tester, Finder finder) {
  final fold = find.ancestor(of: finder, matching: find.byType(Fold)).first;
  final held = find.descendant(of: fold, matching: find.byType(Padding)).first;
  return tester.getSize(held).width;
}

/// What the status bar's figure behind [glyph] reads, as CPU's 23%.
String figureOn(WidgetTester tester, GlyphData glyph) {
  final item = find
      .ancestor(of: barFigure(glyph), matching: find.byType(Row))
      .first;
  return tester
      .widget<Text>(find.descendant(of: item, matching: find.byType(Text)))
      .data!;
}

/// How tall the fold around what [finder] finds stands now.
double foldHeightOf(WidgetTester tester, Finder finder) => tester
    .getSize(find.ancestor(of: finder, matching: find.byType(Fold)).first)
    .height;

/// Starts the app on [backend] in a desktop window, as [showDesktop] does,
/// and lets what its machine's first reading folds in on the bar end.
Future<void> showWhole(WidgetTester tester, FakeBackend backend) async {
  await showDesktop(tester, backend);
  await tester.pump(motionLimit);
}

void main() {
  group(
    "Given this PC with Windows' figures stopped, as Windows' PowerShell isn't where WSL puts its drive,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(machine: MachineDrawn.stopped));

      testWidgets('when the window shows, '
          'then Try again stands on the bar after Disk.', (tester) async {
        await showWhole(tester, backend);

        expect(
          tester.getTopLeft(onBar(iconNamed('Try again'))).dx,
          greaterThanOrEqualTo(tester.getTopRight(barFigure(Glyphs.disk)).dx),
        );
      });

      testWidgets('when the pointer rests on CPU, '
          "then its tip says Windows' figures stopped updating, then why.", (
        tester,
      ) async {
        await showWhole(tester, backend);

        await restOn(tester, barFigure(Glyphs.cpu));

        expect(
          tipSays(
            barFigure(Glyphs.cpu),
            "CPU: Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Try again is clicked on the bar, '
          'then the server is asked to start them once.', (tester) async {
        await showWhole(tester, backend);

        await tester.tap(onBar(iconNamed('Try again')));
        await tester.pump();

        expect(backend.loopStarts, 1);
      });

      testWidgets(
        'when CPU is clicked, '
        "then Machine says Windows' figures stopped updating, then why, between its head and its tiles.",
        (tester) async {
          await showWhole(tester, backend);

          await openMachinePanel(tester, barFigure(Glyphs.cpu));

          final line = tester.getRect(stoppedLine);
          expect(
            (
              says: tester.widget<Text>(stoppedLine).textSpan!.toPlainText(),
              under:
                  line.top >=
                  tester.getRect(inMachinePanel(iconNamed('Close'))).bottom,
              over:
                  line.bottom <=
                  tester.getRect(inMachinePanel(find.text('CPU'))).top,
            ),
            (
              says:
                  "Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
              under: true,
              over: true,
            ),
          );
        },
      );

      testWidgets("when CPU and Machine's Try again are clicked, "
          'then the server is asked to start them once.', (tester) async {
        await showWhole(tester, backend);
        await openMachinePanel(tester, barFigure(Glyphs.cpu));

        await tester.tap(inMachinePanel(iconNamed('Try again')));
        await tester.pump();

        expect(backend.loopStarts, 1);
      });

      testWidgets(
        'when the machine comes again with its figures, '
        'then the bar reads CPU at 23%, RAM at 53% and Disk at 89%, with no Try again.',
        (tester) async {
          await showWhole(tester, backend);

          await tellMachine(tester, backend, MachineDrawn.pc);
          await tester.pump(motionLimit);

          expect(
            (
              cpu: figureOn(tester, Glyphs.cpu),
              ram: figureOn(tester, Glyphs.ram),
              disk: figureOn(tester, Glyphs.disk),
              start: onBar(iconNamed('Try again')).evaluate().length,
            ),
            (cpu: '23%', ram: '53%', disk: '89%', start: 0),
          );
        },
      );

      testWidgets(
        'when CPU is clicked and the machine comes again with its figures, '
        "then Machine's line is gone, its tiles reading CPU at 23%, Memory at 53% and Disk at 89%.",
        (tester) async {
          await showWhole(tester, backend);
          await openMachinePanel(tester, barFigure(Glyphs.cpu));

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
            (
              line: 0,
              tiles: 'CPU 23% busy Memory 53% 42 of 80 GB Disk 89% 106 GB free',
            ),
          );
        },
      );

      testWidgets(
        'when CPU is clicked, the machine comes again with its figures and half a change of state passes, '
        "then Machine's line stands partly folded away.",
        (tester) async {
          await showWhole(tester, backend);
          await openMachinePanel(tester, barFigure(Glyphs.cpu));
          final open = foldHeightOf(tester, stoppedLine);

          await tellMachine(tester, backend, MachineDrawn.pc);
          await tester.pump(midMotion);

          expect(foldHeightOf(tester, stoppedLine), inExclusiveRange(0, open));
        },
      );
    },
  );

  group("Given this PC with Windows' figures read,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachineDrawn.pc));

    testWidgets("when the machine comes with Windows' figures stopped, "
        'then the bar reads CPU, RAM and Disk as –, none kept from before.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await tellMachine(tester, backend, MachineDrawn.stopped);
      await tester.pump(motionLimit);

      expect(
        (
          cpu: figureOn(tester, Glyphs.cpu),
          ram: figureOn(tester, Glyphs.ram),
          disk: figureOn(tester, Glyphs.disk),
        ),
        (cpu: '–', ram: '–', disk: '–'),
      );
    });

    testWidgets(
      "when the machine comes with Windows' figures stopped and half a change of state passes, "
      'then Try again stands on the bar partly folded in.',
      (tester) async {
        await showDesktop(tester, backend);

        await tellMachine(tester, backend, MachineDrawn.stopped);
        await tester.pump(midMotion);
        final folding = foldWidthOf(tester, onBar(iconNamed('Try again')));
        await tester.pump(motionLimit);

        expect(
          folding,
          inExclusiveRange(
            0,
            foldWidthOf(tester, onBar(iconNamed('Try again'))),
          ),
        );
      },
    );

    testWidgets(
      "when motion is reduced and the machine comes with Windows' figures stopped, "
      'then Try again stands on the bar whole in the next frame.',
      (tester) async {
        setReducedMotion(tester);
        await showDesktop(tester, backend);

        await tellMachine(tester, backend, MachineDrawn.stopped);

        final start = onBar(iconNamed('Try again'));
        expect(
          (
            width: foldWidthOf(tester, start),
            moving: tester.hasRunningAnimations,
          ),
          (width: wholeWidthOf(tester, start), moving: false),
        );
      },
    );
  });
}
