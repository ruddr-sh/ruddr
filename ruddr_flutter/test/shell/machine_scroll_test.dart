import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../support/app.dart';
import '../support/bar_lines.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/side_lines.dart' show restMouse;

/// Where [finder] stands in the Machine panel.
Rect inPanel(WidgetTester tester, Finder finder) =>
    tester.getRect(inMachinePanel(finder));

/// Where [finder] stands in the Machine panel, for each of [finders].
List<Rect> placesInPanel(WidgetTester tester, List<Finder> finders) => [
  for (final finder in finders) inPanel(tester, finder),
];

/// Turns the mouse's wheel by [by] over Machine's rows, [under] below the
/// top of the first row [first], and lets its glide come to its end.
Future<void> wheelOverRows(
  WidgetTester tester, {
  required Finder first,
  required double by,
  double under = 4,
}) async {
  final row = inPanel(tester, first);
  await turnWheel(tester, Offset(row.center.dx, row.top + under), by);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The bracket under Machine's big bar, the span its VM holds.
final bracket = find.descendant(
  of: find.byType(MachineBigBar),
  matching: find.byType(DecoratedBox),
);

/// How far under the bracket's line [label] starts in the Machine panel.
double gapUnderBracket(WidgetTester tester, String label) =>
    inPanel(tester, find.text(label)).top - inPanel(tester, bracket).bottom;

/// The drawing's gap from the bracket's line to its label's (design page
/// 24's `.brk`): its span 4 under the bar and 7 tall, its line inside
/// that, and its label 9 under the span's top, so 9 - 7.
const drawnGap = 2.0;

void main() {
  group('Given This PC on design page 24 in a window 1280 by 480, '
      "and its rows taller than the room under Machine's tiles and bar,", () {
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
      'when you click RAM and turn the wheel down over its rows, '
      "then the rows move up under the tiles, Where it's held and the bar, which keep their place.",
      (tester) async {
        await showDesktop(tester, backend, window: const Size(1280, 480));
        await openMachinePanel(tester, findGlyph(Glyphs.ram));
        final still = [
          find.text('Memory'),
          find.text("Where it's held"),
          find.byType(MachineBigBar),
        ];
        final stood = placesInPanel(tester, still);
        final row = inPanel(tester, find.text('Server and hc')).top;

        await wheelOverRows(tester, first: find.text('AGENTS'), by: 100);

        expect(inPanel(tester, find.text('Server and hc')).top, lessThan(row));
        expect(placesInPanel(tester, still), stood);
      },
    );

    testWidgets('when you click RAM, '
        'then Machine draws no scrollbar.', (tester) async {
      await showDesktop(tester, backend, window: const Size(1280, 480));

      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(inMachinePanel(find.byType(QuietScrollbar)), findsNothing);
    });

    testWidgets('when you click RAM, '
        'then no line shows over its rows, none of them under the bar.', (
      tester,
    ) async {
      await showDesktop(tester, backend, window: const Size(1280, 480));

      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(lineShown(tester, barLinesIn(machinePanel)), 0);
    });

    testWidgets('when you click RAM and turn the wheel down over its rows, '
        'then a line shows over them, under the bar they go under.', (
      tester,
    ) async {
      await showDesktop(tester, backend, window: const Size(1280, 480));
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      await wheelOverRows(tester, first: find.text('AGENTS'), by: 100);
      await settle(tester);

      expect(lineShown(tester, barLinesIn(machinePanel)), 1);
    });

    testWidgets(
      'when you click Disk, kestrel and Worktrees, and turn the wheel down over its rows, '
      'then they move up under ‹, kestrel and its total, which keep their place.',
      (tester) async {
        await showDesktop(tester, backend, window: const Size(1280, 480));
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await tapInMachine(tester, find.text('kestrel'));
        await tapInMachine(tester, find.text('Worktrees'));
        final still = [
          findGlyph(Glyphs.back),
          find.text('kestrel'),
          find.text('47.9 GB'),
        ];
        final stood = placesInPanel(tester, still);
        final row = inPanel(tester, find.text('Sessions')).top;

        await wheelOverRows(tester, first: find.text('Its folder'), by: 100);

        expect(inPanel(tester, find.text('Sessions')).top, lessThan(row));
        expect(placesInPanel(tester, still), stood);
      },
    );
  });

  group("Given This PC on design page 24 in the drawing's window,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
        machine: MachineDrawn.pc,
        disk: MachineDrawn.pcDisk,
      );
    });

    testWidgets('when you click CPU and turn the wheel down over its rows, '
        'then its rows stay where they are, all of them in the room.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      final row = inPanel(tester, find.text('Server and hc')).top;

      await wheelOverRows(tester, first: find.text('AGENTS'), by: 100);

      expect(inPanel(tester, find.text('Server and hc')).top, row);
    });

    testWidgets(
      'when you click RAM, '
      "then WSL holds 41 GB starts the drawing's gap under the bracket's line.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(
          gapUnderBracket(tester, 'WSL holds 41 GB'),
          closeTo(drawnGap, .5),
        );
      },
    );

    testWidgets(
      'when you click Disk, '
      "then WSL's disk holds 496 GB starts the drawing's gap under the bracket's line.",
      (tester) async {
        await showDesktop(tester, backend);

        await openMachinePanel(tester, findGlyph(Glyphs.disk));

        expect(
          gapUnderBracket(tester, "WSL's disk holds 496 GB"),
          closeTo(drawnGap, .5),
        );
      },
    );
  });

  testWidgets(
    "Given This PC's Memory in a window 1280 by 600, its rows taller than their room, "
    "when the pointer rests on Retry fix's row, "
    "then the row's ground stands whole, past the list's sides.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        ),
        window: const Size(1280, 600),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      final row = inMachinePanel(find.text('Retry fix'));

      await restMouse(tester, tester.getCenter(row));
      await settle(tester);

      final list = tester.state<ScrollableState>(
        find.ancestor(of: row, matching: find.byType(Scrollable)).first,
      );
      final ground = groundUnder(tester, row, panel: machinePanel);
      final drawn = tester.getRect(ground);
      expect(
        (
          scrolls: list.position.maxScrollExtent > 0,
          shows: uncutOf(tester, ground).intersect(drawn),
        ),
        (scrolls: true, shows: drawn),
      );
    },
  );

  testWidgets("Given This PC's Memory with its 2 more opened, "
      "when the pointer rests on Triage's row under it, "
      "then the row's ground stands whole, past the list's sides.", (
    tester,
  ) async {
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
    await tapInMachine(tester, find.text('2 more'));
    final row = inMachinePanel(find.text(ChatState.triage.name));

    await restMouse(tester, tester.getCenter(row));
    await settle(tester);

    final ground = groundUnder(tester, row, panel: machinePanel);
    final drawn = tester.getRect(ground);
    expect(uncutOf(tester, ground).intersect(drawn), drawn);
  });
}
