import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show showDecision;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/keys.dart';
import '../support/threads.dart' show iconNamed, restOn;

/// The colour [text] is drawn in, in the Machine panel.
Color? colourIn(WidgetTester tester, String text) =>
    tester.widget<Text>(inMachinePanel(find.text(text))).style?.color;

/// The colour [text] is drawn in, in the status bar.
Color? colourOnBar(WidgetTester tester, String text) =>
    tester.widget<Text>(onBar(find.text(text))).style?.color;

/// The app's palette, as the status bar draws in it.
Palette paletteOf(WidgetTester tester) => Palette.of(tester.element(statusBar));

/// The test's window, in its own pixels.
Rect windowOf(WidgetTester tester) =>
    Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;

void main() {
  group("Given the page's machine,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
    });

    testWidgets(
      'when the window opens, '
      "then the status bar reads Claude's 39% with 2d 18h and Fable's 71% after a dot, Codex's 28% with 2d 16h, then CPU's 48%, RAM's 55% and Disk's 87%, with no Remaining.",
      (tester) async {
        await showDesktop(tester, backend);

        expect(barWords(tester), [
          '39%',
          '2d 18h',
          '·',
          '71%',
          'Fable',
          '28%',
          '2d 16h',
          '48%',
          '55%',
          '87%',
        ]);
      },
    );

    testWidgets(
      'when the window opens, '
      "then Claude's and Codex's marks, then CPU's, RAM's and Disk's icons, stand in that order, each before its figure.",
      (tester) async {
        await showDesktop(tester, backend);

        final marks = [
          for (final (glyph, figure) in [
            (Glyphs.claude, '39%'),
            (Glyphs.codex, '28%'),
            (Glyphs.cpu, '48%'),
            (Glyphs.ram, '55%'),
            (Glyphs.disk, '87%'),
          ])
            (
              tester.getRect(onBar(findGlyph(glyph))).right,
              tester.getRect(onBar(find.text(figure))).left,
            ),
        ];
        expect([
          for (final (mark, _) in marks) mark,
        ], orderedEquals([for (final (mark, _) in marks) mark]..sort()));
        expect([
          for (final (mark, figure) in marks) mark < figure,
        ], everyElement(isTrue));
      },
    );

    testWidgets(
      'when the window opens, '
      "then the vendors sit on the bar's left half, and CPU, RAM and Disk on its right half.",
      (tester) async {
        await showDesktop(tester, backend);

        final bar = tester.getRect(statusBar);
        expect(
          tester.getRect(onBar(find.text('2d 16h'))).right,
          lessThan(bar.center.dx),
        );
        expect(
          tester.getRect(onBar(findGlyph(Glyphs.cpu))).left,
          greaterThan(bar.center.dx),
        );
      },
    );

    testWidgets(
      'when the window opens, '
      "then the bar's figures are plain, though the panel colours Disk's and both weeks' orange: its percents in ink, its times and names in ink-3.",
      (tester) async {
        await showDesktop(tester, backend);

        final palette = paletteOf(tester);
        expect([
          for (final text in ['48%', '55%', '87%', '39%', '71%', '28%'])
            colourOnBar(tester, text),
        ], everyElement(palette.ink));
        expect([
          for (final text in ['2d 18h', '·', 'Fable', '2d 16h'])
            colourOnBar(tester, text),
        ], everyElement(palette.ink3));
      },
    );

    testWidgets('when you hover RAM, '
        'then its tip reads RAM: 44 of 80 GB really in use.', (tester) async {
      await showDesktop(tester, backend);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(onBar(find.text('55%'))));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.text('RAM: 44 of 80 GB really in use'), findsOneWidget);
    });

    testWidgets(
      'when a new reading comes with CPU at 12% and the rest as it was, '
      'then the bar reads 12% where 48% was, with nothing moving.',
      (tester) async {
        await showDesktop(tester, backend);
        final was = tester.getRect(onBar(find.text('48%')));

        await tellMachine(tester, backend, MachinePage.drawnWith(cpu: 12));

        expect(tester.getRect(onBar(find.text('12%'))).left, was.left);
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('when a minute passes, '
        "then Codex's reset reads 2d 15h.", (tester) async {
      await showDesktop(tester, backend);

      await tester.pump(const Duration(minutes: 1));

      expect(onBar(find.text('2d 15h')), findsOneWidget);
    });

    testWidgets(
      "when you click CPU and the pointer rests on the Machine panel's ✕, "
      'then its tip says Close.',
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));
        final close = inMachinePanel(iconNamed('Close'));

        await restOn(tester, close);

        expect(tipSays(close, 'Close'), findsOneWidget);
      },
    );

    testWidgets(
      'when you click CPU, '
      "then the Machine panel opens over the status bar's right end, above it and inside the window.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final bar = tester.getRect(statusBar);
        final panel = tester.getRect(machinePanel);
        expect(panel.bottom, lessThan(bar.top));
        expect(panel.right, bar.right);
        expect(
          tester.getRect(inMachinePanel(find.text('Machine'))).left,
          greaterThan(bar.center.dx),
        );
        expect(
          tester.getRect(inMachinePanel(findGlyph(Glyphs.x))).right,
          lessThan(bar.right),
        );
      },
    );

    testWidgets(
      'when you click Codex, '
      "then the Machine panel opens over the status bar's left end, above it and inside the window.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.codex));

        final bar = tester.getRect(statusBar);
        final panel = tester.getRect(machinePanel);
        expect(panel.bottom, lessThan(bar.top));
        expect(panel.left, bar.left);
        expect(
          tester.getRect(inMachinePanel(find.text('Machine'))).left,
          greaterThan(bar.left),
        );
        expect(
          tester.getRect(inMachinePanel(findGlyph(Glyphs.x))).right,
          lessThan(bar.center.dx),
        );
      },
    );

    testWidgets('when you click CPU and then Claude, '
        "then the Machine panel stands over the status bar's left end alone.", (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await openMachinePanel(tester, findGlyph(Glyphs.claude));
      await tester.pump(motionLimit);

      expect(machinePanel, findsOneWidget);
      expect(tester.getRect(machinePanel).left, tester.getRect(statusBar).left);
    });

    testWidgets(
      'when you click CPU, '
      "then This PC reads CPU's 48%, RAM's 55% with 44 of 80 GB in use, Windows' own 67% with what WSL holds and uses, and Disk's C: at 87% with 124 of 930 GB free.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final words = panelWords(tester);
        expect(
          words.sublist(words.indexOf('THIS PC'), words.indexOf('REMAINING')),
          [
            'THIS PC',
            'CPU',
            '48%',
            'RAM',
            '55%',
            '44 of 80 GB in use',
            'Windows',
            '67%',
            'WSL holds 22 GB, uses 13',
            'Disk',
            'C:',
            '87%',
            '124 of 930 GB free',
          ],
        );
      },
    );

    testWidgets(
      'when you click CPU, '
      "then Remaining reads Claude's week, Fable's own and its five hours, then Codex's week, each with its share left and when it resets.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final words = panelWords(tester);
        expect(words.sublist(words.indexOf('REMAINING')), [
          'REMAINING',
          'Claude',
          'week',
          '39%',
          'resets in 2d 18h',
          'Fable',
          '71%',
          'resets in 2d 18h',
          '5 h',
          '66%',
          'resets in 2h 10m',
          'Codex',
          'week',
          '28%',
          'resets in 2d 16h',
        ]);
      },
    );

    testWidgets(
      'when you click CPU, '
      "then Disk's and both weeks' percents are orange, the rest green, and Windows' own plain.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final palette = paletteOf(tester);
        expect(
          [
            for (final text in [
              '48%',
              '55%',
              '67%',
              '87%',
              '39%',
              '71%',
              '66%',
              '28%',
            ])
              colourIn(tester, text),
          ],
          [
            palette.levelOk,
            palette.levelOk,
            palette.ink,
            palette.levelWarn,
            palette.levelWarn,
            palette.levelOk,
            palette.levelOk,
            palette.levelWarn,
          ],
        );
      },
    );

    testWidgets(
      'when you click CPU, '
      "then each of the panel's bars fills as far as its figure reads, in its percent's colour, and Windows' own plain.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final palette = paletteOf(tester);
        expect(
          [
            for (final bar in tester.widgetList<MachineBar>(
              inMachinePanel(find.byType(MachineBar)),
            ))
              (bar.share, bar.fill),
          ],
          [
            (48, palette.levelOk),
            (55, palette.levelOk),
            (67, null),
            (87, palette.levelWarn),
            (39, palette.levelWarn),
            (71, palette.levelOk),
            (66, palette.levelOk),
            (28, palette.levelWarn),
          ],
        );
      },
    );

    testWidgets(
      'when you click CPU and a new reading comes with CPU at 75%, '
      'then the panel reads it at once, in red: 48% gone and 75% whole, with nothing fading.',
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        // A popover laid out from its control reads it again in each frame,
        // which the tester counts as motion: what changes is read instead.
        await tellMachine(tester, backend, const Machine(cpu: 75));

        expect(inMachinePanel(find.text('48%')), findsNothing);
        expect(opacityOf(tester, inMachinePanel(find.text('75%'))), 1);
        expect(colourIn(tester, '75%'), paletteOf(tester).levelBad);
      },
    );

    testWidgets('when you click CPU and then ✕, '
        'then the Machine panel closes.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await tester.tap(inMachinePanel(findGlyph(Glyphs.x)));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(machinePanel, findsNothing);
    });

    testWidgets('when you click CPU and then press Escape, '
        'then the Machine panel, open till then, closes.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      final open = tester.any(machinePanel);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);

      expect((open, tester.any(machinePanel)), (true, false));
    });

    testWidgets(
      'when you click CPU, '
      'then the Machine panel grows from its bottom right corner over the bar within the motion limit.',
      (tester) async {
        await showDesktop(tester, backend);

        // A popover laid out from its control reads it again in each frame,
        // which the tester counts as motion: its end is read past the
        // limit.
        await tester.tap(onBar(findGlyph(Glyphs.cpu)));
        await tester.pump();
        await tester.pump(midMotion);
        final growing = tester.getRect(machinePanel);
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(machinePanel);
        await tester.pump(motionLimit);
        final grown = tester.getRect(machinePanel);

        expect(growing.width, inExclusiveRange(0, grown.width));
        expect(growing.bottomRight, offsetMoreOrLessEquals(grown.bottomRight));
        expect(atLimit, grown);
      },
    );

    testWidgets(
      'when you click Claude, '
      'then the Machine panel grows from its bottom left corner over the bar within the motion limit.',
      (tester) async {
        await showDesktop(tester, backend);

        // A popover laid out from its control reads it again in each frame,
        // which the tester counts as motion: its end is read past the
        // limit.
        await tester.tap(onBar(findGlyph(Glyphs.claude)));
        await tester.pump();
        await tester.pump(midMotion);
        final growing = tester.getRect(machinePanel);
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(machinePanel);
        await tester.pump(motionLimit);
        final grown = tester.getRect(machinePanel);

        expect(growing.width, inExclusiveRange(0, grown.width));
        expect(growing.bottomLeft, offsetMoreOrLessEquals(grown.bottomLeft));
        expect(atLimit, grown);
      },
    );

    testWidgets(
      'when you click CPU and then ✕, '
      'then the Machine panel folds back into its bottom right corner within the motion limit.',
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));
        final open = tester.getRect(machinePanel);

        await tester.tap(inMachinePanel(findGlyph(Glyphs.x)));
        await tester.pump();
        await tester.pump(midMotion);
        final folding = tester.getRect(machinePanel);
        await tester.pump(motionLimit);

        expect(folding.width, inExclusiveRange(0, open.width));
        expect(folding.bottomRight, offsetMoreOrLessEquals(open.bottomRight));
        expect(machinePanel, findsNothing);
      },
    );

    testWidgets(
      'when you click Claude and then ✕, '
      'then the Machine panel folds back into its bottom left corner within the motion limit.',
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.claude));
        final open = tester.getRect(machinePanel);

        await tester.tap(inMachinePanel(findGlyph(Glyphs.x)));
        await tester.pump();
        await tester.pump(midMotion);
        final folding = tester.getRect(machinePanel);
        await tester.pump(motionLimit);

        expect(folding.width, inExclusiveRange(0, open.width));
        expect(folding.bottomLeft, offsetMoreOrLessEquals(open.bottomLeft));
        expect(machinePanel, findsNothing);
      },
    );
  });

  testWidgets("Given the page's machine and reduced motion, "
      'when you click CPU, '
      'then one frame opens the Machine panel whole.', (tester) async {
    setReducedMotion(tester);
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));

    await tester.tap(onBar(findGlyph(Glyphs.cpu)));
    await tester.pump();
    final first = tester.getRect(machinePanel);
    await tester.pump(motionLimit);

    expect(first, tester.getRect(machinePanel));
  });

  testWidgets(
    "Given the page's machine with WSL's disk image holding 486 GB of C: and its disk using 346 GB inside, "
    'when you click CPU, '
    "then a WSL row under Disk's C: reads the image's 52% of C:, plain, with what it holds and what its disk uses inside.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: MachinePage.drawnWith(
            cpu: 48,
            wslDiskHolds: 486 * MachinePage.gb,
            wslDiskUses: 346 * MachinePage.gb,
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final words = panelWords(tester);
      expect(words.sublist(words.indexOf('Disk'), words.indexOf('REMAINING')), [
        'Disk',
        'C:',
        '87%',
        '124 of 930 GB free',
        'WSL',
        '52%',
        'holds 486 GB, uses 346',
      ]);
      expect(colourIn(tester, '52%'), paletteOf(tester).ink);
    },
  );

  testWidgets(
    "Given the page's machine with WSL's disk image holding 486 GB of C: and no reading of its disk's use inside, "
    'when you click CPU, '
    "then This PC ends with Disk's C:, with no WSL row.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: MachinePage.drawnWith(
            cpu: 48,
            wslDiskHolds: 486 * MachinePage.gb,
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final words = panelWords(tester);
      expect(words.sublist(words.indexOf('Disk'), words.indexOf('REMAINING')), [
        'Disk',
        'C:',
        '87%',
        '124 of 930 GB free',
      ]);
    },
  );

  testWidgets(
    "Given the page's machine with WSL's disk using 346 GB inside and its image not found on C:, "
    'when you click CPU, '
    "then This PC ends with Disk's C:, with no WSL row.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: MachinePage.drawnWith(
            cpu: 48,
            wslDiskUses: 346 * MachinePage.gb,
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final words = panelWords(tester);
      expect(words.sublist(words.indexOf('Disk'), words.indexOf('REMAINING')), [
        'Disk',
        'C:',
        '87%',
        '124 of 930 GB free',
      ]);
    },
  );

  group('Given no reading yet,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend();
    });

    testWidgets('when the window opens, '
        'then the status bar reads – for CPU, RAM, Disk, Claude and Codex.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      expect(barWords(tester), ['–', '–', '–', '–', '–']);
    });

    testWidgets('when the window opens, '
        "then the status bar's mini bars are empty.", (tester) async {
      await showDesktop(tester, backend);

      expect(
        [
          for (final bar in tester.widgetList<MiniBar>(
            onBar(find.byType(MiniBar)),
          ))
            bar.share,
        ],
        [null, null, null, null, null],
      );
    });

    testWidgets(
      'when you click CPU, '
      "then the Machine panel's six figures, This PC's four and each vendor's week, read – on empty bars.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        expect(inMachinePanel(find.text('–')), findsNWidgets(6));
        expect(
          [
            for (final bar in tester.widgetList<MachineBar>(
              inMachinePanel(find.byType(MachineBar)),
            ))
              bar.share,
          ],
          [null, null, null, null, null, null],
        );
      },
    );
  });

  testWidgets(
    "Given Search open, with the page's machine, "
    'when the window opens, '
    "then the status bar spans the window's foot, under the rail and Search's composer.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
          machine: MachinePage.drawn,
        ),
      );
      await showChat(tester, ChatState.search.id);

      final window = windowOf(tester);
      final bar = tester.getRect(statusBar);
      expect(
        (bar.left, bar.right, bar.bottom),
        (window.left, window.right, window.bottom),
      );
      expect(tester.getRect(find.byType(Rail)).bottom, bar.top);
      expect(
        tester.getRect(find.byType(Composer)).bottom,
        lessThanOrEqualTo(bar.top),
      );
    },
  );

  testWidgets('Given P8 expanded over the window, '
      'when it has opened, '
      "then the status bar stays at the window's foot, under it.", (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p8.id,
      expanded: true,
    );

    final bar = tester.getRect(statusBar);
    expect(bar.bottom, windowOf(tester).bottom);
    expect(
      tester.getRect(find.byType(DecisionPane)).bottom,
      lessThanOrEqualTo(bar.top),
    );
  });

  testWidgets("Given the page's machine in a desktop window 600 px wide, "
      'when the window opens, '
      "then the status bar's end is cut off, with nothing overflowing.", (
    tester,
  ) async {
    setWindowSize(tester, const Size(600, 800));
    await pumpApp(
      tester,
      backend: FakeBackend(machine: MachinePage.drawn),
      clock: drawingClock(MachinePage.readAt),
    );
    await deliver(tester);

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(onBar(find.byType(MiniBar)).last).right,
      greaterThan(tester.getRect(statusBar).right),
    );
  });
}
