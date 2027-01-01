import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart';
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

/// The colour [text] is drawn in, in the Providers panel.
Color? colourInProviders(WidgetTester tester, String text) =>
    tester.widget<Text>(inProvidersPanel(find.text(text))).style?.color;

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

    // The 5 hours follow Claude's week while Providers shows their row (the
    // providers page's `#bar`, n4), where the shell page drew the week and
    // Fable's alone.
    testWidgets(
      'when the window opens, '
      "then the status bar reads Claude's 39% with 2d 18h, its 5 hours' 66% and Fable's 71% each after a dot, Codex's 28% with 2d 16h, then CPU's 48%, RAM's 55% and Disk's 87%, with no Remaining.",
      (tester) async {
        await showDesktop(tester, backend);

        expect(barWords(tester), [
          '39%',
          '2d 18h',
          '·',
          '66%',
          '5 h',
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
            (claudeMark, '39%'),
            (codexMark, '28%'),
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
          for (final text in ['48%', '55%', '87%', '39%', '66%', '71%', '28%'])
            colourOnBar(tester, text),
        ], everyElement(palette.ink));
        expect([
          for (final text in ['2d 18h', '5 h', 'Fable', '2d 16h'])
            colourOnBar(tester, text),
          for (final dot in tester.widgetList<Text>(onBar(find.text('·'))))
            dot.style?.color,
        ], everyElement(palette.ink3));
      },
    );

    testWidgets('when you hover RAM, '
        'then its tip reads Memory: 44 of 80 GB in use.', (tester) async {
      await showDesktop(tester, backend);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(onBar(find.text('55%'))));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.text('Memory: 44 of 80 GB in use'), findsOneWidget);
    });

    testWidgets(
      'when a new reading comes with CPU at 12% and the rest as it was, '
      'then the bar reads 12% where 48% was, with nothing moving.',
      (tester) async {
        await showDesktop(tester, backend);
        await settle(tester);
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
      "then the Providers panel opens over the status bar's left end, above it and inside the window.",
      (tester) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, codexMark);

        final bar = tester.getRect(statusBar);
        final panel = tester.getRect(providersPanel);
        expect(panel.bottom, lessThan(bar.top));
        expect(panel.left, bar.left);
        expect(
          tester.getRect(inProvidersPanel(find.text('Providers'))).left,
          greaterThan(bar.left),
        );
        expect(
          tester.getRect(inProvidersPanel(findGlyph(Glyphs.x))).right,
          lessThan(bar.center.dx),
        );
      },
    );

    testWidgets(
      'when you click CPU and then Claude, '
      "then the Providers panel stands over the status bar's left end alone, Claude's figure lit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        await openProvidersPanel(tester, claudeMark);
        await tester.pump(motionLimit);

        expect(
          (
            machine: tester.any(machinePanel),
            providers: tester.getRect(providersPanel).left,
          ),
          (machine: false, providers: tester.getRect(statusBar).left),
        );
        expect(litOnBar(tester), [claudeMark]);
      },
    );

    testWidgets(
      'when you click Claude and then CPU, '
      "then the Machine panel stands over the status bar's right end alone, CPU's figure lit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));
        await tester.pump(motionLimit);

        expect(
          (
            providers: tester.any(providersPanel),
            machine: tester.getRect(machinePanel).right,
          ),
          (providers: false, machine: tester.getRect(statusBar).right),
        );
        expect(litOnBar(tester), [Glyphs.cpu]);
      },
    );

    testWidgets(
      'when you click Claude and then Codex, '
      "then the Providers panel stays open, Codex's figure lit and Claude's no longer.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await openProvidersPanel(tester, codexMark);

        expect(providersPanel, findsOneWidget);
        expect(litOnBar(tester), [codexMark]);
      },
    );

    testWidgets(
      'when you click Codex and then Claude, '
      "then the Providers panel stays open, Claude's figure lit and Codex's no longer.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);

        await openProvidersPanel(tester, claudeMark);

        expect(providersPanel, findsOneWidget);
        expect(litOnBar(tester), [claudeMark]);
      },
    );

    testWidgets('when you click Claude, then Codex, then Codex again, '
        'then the Providers panel, open till then, closes, no figure lit.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await openProvidersPanel(tester, codexMark);
      final open = tester.any(providersPanel);

      await openProvidersPanel(tester, codexMark);

      expect((open, tester.any(providersPanel)), (true, false));
      expect(litOnBar(tester), isEmpty);
    });

    testWidgets(
      'when you click CPU and then RAM, '
      "then the Machine panel stays open on Memory, RAM's figure lit and CPU's no longer.",
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        await openMachinePanel(tester, barFigure(Glyphs.ram));

        expect(pickedTile(tester), 'Memory');
        expect(litOnBar(tester), [Glyphs.ram]);
      },
    );

    testWidgets('when you click CPU and then pick Disk in the Machine panel, '
        "then Disk's figure is lit and CPU's no longer.", (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await tapInMachine(tester, find.text('Disk'));

      expect(litOnBar(tester), [Glyphs.disk]);
    });

    testWidgets(
      'when you click CPU, '
      "then its tiles read CPU's 48% busy, Memory's 55% with 44 of 80 GB, and Disk's 87% with 124 GB free.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.cpu));

        final words = panelWords(tester);
        expect(
          words.sublist(words.indexOf('CPU'), words.indexOf("Where it's busy")),
          [
            'CPU',
            '48%',
            'busy',
            'Memory',
            '55%',
            '44 of 80 GB',
            'Disk',
            '87%',
            '124 GB free',
          ],
        );
      },
    );

    testWidgets(
      'when you Shift+click Claude, '
      "then the Providers panel reads Claude's five hours, its week and Fable's own, then Codex's week, each with its share left and when it resets, under each vendor read a minute ago.",
      (tester) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        expect(providersWords(tester), [
          'Providers',
          'Claude',
          'read 1 min ago',
          '5 h',
          '66% left',
          'resets in 2h 10m',
          'Week',
          '39% left',
          'resets in 2d 18h',
          'Fable',
          '71% left',
          'resets in 2d 18h',
          'Codex',
          'read 1 min ago',
          'Week',
          '28% left',
          'resets in 2d 16h',
        ]);
      },
    );

    testWidgets('when you click CPU, '
        'then the Machine panel reads no window of a vendor.', (tester) async {
      await showDesktop(tester, backend);

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      expect(
        panelWords(
          tester,
        ).where((words) => words.startsWith('resets in') || words == 'Claude'),
        isEmpty,
      );
    });

    testWidgets('when you click CPU, '
        "then Disk's percent is orange, and CPU's and Memory's green.", (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final palette = paletteOf(tester);
      expect(
        [
          for (final text in ['48%', '55%', '87%']) colourIn(tester, text),
        ],
        [palette.levelOk, palette.levelOk, palette.levelWarn],
      );
    });

    testWidgets(
      'when you Shift+click Claude, '
      "then both weeks' shares left are orange, and Fable's and the five hours' green.",
      (tester) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        final palette = paletteOf(tester);
        expect(
          [
            for (final text in ['66% left', '39% left', '71% left', '28% left'])
              colourInProviders(tester, text),
          ],
          [
            palette.levelOk,
            palette.levelWarn,
            palette.levelOk,
            palette.levelWarn,
          ],
        );
      },
    );

    testWidgets(
      'when you Shift+click Claude, '
      "then each window's bar fills as far as it reads, in its share's colour.",
      (tester) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        final palette = paletteOf(tester);
        expect(
          [
            for (final bar in tester.widgetList<MachineBar>(
              inProvidersPanel(find.byType(MachineBar)),
            ))
              (bar.share, bar.fill),
          ],
          [
            (66, palette.levelOk),
            (39, palette.levelWarn),
            (71, palette.levelOk),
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
      'when you click Claude, '
      "then from the first frame Providers stands at its full size under the bar's top edge, below where it comes to rest over the bar.",
      (tester) async {
        await showDesktop(tester, backend);

        await tester.tap(onBar(findGlyph(claudeMark)));
        await tester.pump();
        final first = tester.getRect(providersPanel);
        // A popover laid out from its control reads it again in each frame,
        // which the tester counts as motion: its rest is read past the
        // limit.
        await tester.pump(motionLimit);
        final rest = tester.getRect(providersPanel);

        final edge = tester.getRect(statusBar).top;
        expect(first.size, rest.size);
        expect(first.top, greaterThanOrEqualTo(edge - precisionErrorTolerance));
        expect(rest.bottom, lessThan(edge));
      },
    );

    testWidgets(
      'when you click Claude, '
      'then Providers rises frame by frame until it rests over the bar within the motion limit.',
      (tester) async {
        await showDesktop(tester, backend);

        await tester.tap(onBar(findGlyph(claudeMark)));
        await tester.pump();
        final tops = [
          tester.getRect(providersPanel).top,
          ...await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(providersPanel).top,
          ),
        ];
        await tester.pump(motionLimit);
        final rest = tester.getRect(providersPanel).top;

        expect(tops, orderedEquals([...tops]..sort((a, b) => b.compareTo(a))));
        expect(tops.first, greaterThan(rest));
        expect(tops.last, moreOrLessEquals(rest));
      },
    );

    testWidgets(
      'when you click Claude, '
      'then Providers is drawn at the opacity it rests at in each frame of its rise.',
      (tester) async {
        await showDesktop(tester, backend);

        await tester.tap(onBar(findGlyph(claudeMark)));
        await tester.pump();
        final opacities = [
          drawnOpacityOf(tester, providersPanel),
          ...await eachFrame(
            tester,
            motionLimit,
            () => drawnOpacityOf(tester, providersPanel),
          ),
        ];
        await tester.pump(motionLimit);
        final rest = drawnOpacityOf(tester, providersPanel);

        expect(opacities, everyElement(rest));
      },
    );

    testWidgets(
      'when you click Claude, '
      "then nothing of Providers is drawn under the bar's top edge on its way up.",
      (tester) async {
        await showDesktop(tester, backend);

        await tester.tap(onBar(findGlyph(claudeMark)));
        await tester.pump();
        final cuts = [
          uncutOf(tester, providersPanel).bottom,
          ...await eachFrame(
            tester,
            motionLimit,
            () => uncutOf(tester, providersPanel).bottom,
          ),
        ];

        expect(
          cuts,
          everyElement(
            lessThanOrEqualTo(
              tester.getRect(statusBar).top + precisionErrorTolerance,
            ),
          ),
        );
      },
    );

    testWidgets(
      'when you click Claude and then ✕, '
      "then Providers sinks into the bar at its full size and opacity, nothing of it drawn under the bar's top edge, and is gone within the motion limit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final open = tester.getRect(providersPanel);
        final openOpacity = drawnOpacityOf(tester, providersPanel);

        await tester.tap(inProvidersPanel(findGlyph(Glyphs.x)));
        await tester.pump();
        await tester.pump(midMotion);
        final sinking = tester.getRect(providersPanel);
        final sinkingOpacity = drawnOpacityOf(tester, providersPanel);
        final cut = uncutOf(tester, providersPanel).bottom;
        await tester.pump(motionLimit - midMotion);

        final edge = tester.getRect(statusBar).top;
        expect(sinking.size, open.size);
        expect(sinkingOpacity, openOpacity);
        expect(sinking.top, inExclusiveRange(open.top, edge));
        expect(cut, lessThanOrEqualTo(edge + precisionErrorTolerance));
        expect(providersPanel, findsNothing);
      },
    );

    testWidgets(
      'when you click Claude and then the window outside Providers, '
      "then Providers sinks into the bar at its full size and opacity, nothing of it drawn under the bar's top edge, and is gone within the motion limit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final open = tester.getRect(providersPanel);
        final openOpacity = drawnOpacityOf(tester, providersPanel);

        await tester.tapAt(open.topRight + const Offset(40, 0));
        await tester.pump();
        await tester.pump(midMotion);
        final sinking = tester.getRect(providersPanel);
        final sinkingOpacity = drawnOpacityOf(tester, providersPanel);
        final cut = uncutOf(tester, providersPanel).bottom;
        await tester.pump(motionLimit - midMotion);

        final edge = tester.getRect(statusBar).top;
        expect(sinking.size, open.size);
        expect(sinkingOpacity, openOpacity);
        expect(sinking.top, inExclusiveRange(open.top, edge));
        expect(cut, lessThanOrEqualTo(edge + precisionErrorTolerance));
        expect(providersPanel, findsNothing);
      },
    );

    testWidgets(
      'when you click CPU and then press Escape, '
      "then This PC sinks into the bar at its full size and opacity, nothing of it drawn under the bar's top edge, and is gone within the motion limit.",
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.cpu));
        final open = tester.getRect(machinePanel);
        final openOpacity = drawnOpacityOf(tester, machinePanel);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final sinking = tester.getRect(machinePanel);
        final sinkingOpacity = drawnOpacityOf(tester, machinePanel);
        final cut = uncutOf(tester, machinePanel).bottom;
        await tester.pump(motionLimit - midMotion);

        final edge = tester.getRect(statusBar).top;
        expect(sinking.size, open.size);
        expect(sinkingOpacity, openOpacity);
        expect(sinking.top, inExclusiveRange(open.top, edge));
        expect(cut, lessThanOrEqualTo(edge + precisionErrorTolerance));
        expect(machinePanel, findsNothing);
      },
    );

    testWidgets(
      'when you click Claude and then Disk, '
      'then midway Providers stands lower than it stood open and This PC lower than it comes to rest, each at its full size.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final providersOpen = tester.getRect(providersPanel);

        await tester.tap(onBar(findGlyph(Glyphs.disk)));
        await tester.pump();
        await tester.pump(midMotion);
        final providers = tester.getRect(providersPanel);
        final machine = tester.getRect(machinePanel);
        await tester.pump(motionLimit);
        final machineRest = tester.getRect(machinePanel);

        expect(
          (providers: providers.size, machine: machine.size),
          (providers: providersOpen.size, machine: machineRest.size),
        );
        expect(
          (
            providers: providers.top > providersOpen.top,
            machine: machine.top > machineRest.top,
          ),
          (providers: true, machine: true),
        );
      },
    );
  });

  testWidgets(
    "Given the page's machine and reduced motion, "
    'when you click CPU, '
    'then This PC stands whole in its place over the bar from the first frame.',
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));

      await tester.tap(onBar(findGlyph(Glyphs.cpu)));
      await tester.pump();
      final first = tester.getRect(machinePanel);
      await tester.pump(motionLimit);

      expect(first, tester.getRect(machinePanel));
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

    testWidgets('when you click CPU, '
        "then the Machine panel's three tiles read – on empty bars.", (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      expect(inMachinePanel(find.text('–')), findsNWidgets(3));
      expect([
        for (final bar in tester.widgetList<StackedBar>(
          inMachinePanel(find.byType(StackedBar)),
        ))
          bar.parts,
      ], everyElement(isEmpty));
    });

    testWidgets(
      'when you Shift+click Claude, '
      "then each agent says it has no reading yet, with no window's row, as the server sent none.",
      (tester) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        expect(providersWords(tester), [
          'Providers',
          'Claude',
          'no reading yet',
          'Codex',
          'no reading yet',
        ]);
        expect(inProvidersPanel(find.byType(MachineBar)), findsNothing);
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

  testWidgets(
    "Given the page's machine in a desktop window 600 px wide, "
    'when the window opens, '
    "then the status bar's right end stands whole inside it, to Pause all, with nothing overflowing (L365).",
    (tester) async {
      setWindowSize(tester, const Size(600, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(machine: MachinePage.drawn),
        clock: drawingClock(MachinePage.readAt),
      );
      await deliver(tester);

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(onBar(find.text('Pause all'))).right,
        lessThanOrEqualTo(tester.getRect(statusBar).right),
      );
    },
  );
}
