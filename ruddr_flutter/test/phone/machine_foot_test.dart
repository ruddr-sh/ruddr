import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';

/// Where the Machine panel draws the bar nearest [label]'s line.
Rect barBeside(WidgetTester tester, String label) {
  final line = tester.getRect(inMachinePanel(find.text(label))).center.dy;
  double away(Rect bar) => (bar.center.dy - line).abs();
  return tester
      .widgetList(inMachinePanel(find.byType(MachineBar)))
      .map((bar) => tester.getRect(find.byWidget(bar)))
      .reduce((a, b) => away(a) <= away(b) ? a : b);
}

void main() {
  group("Given the page's machine,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
    });

    testWidgets(
      'when Home opens, '
      "then its foot reads Claude's 39% and Codex's 28%, then CPU's 48%, RAM's 55% and Disk's 87%, with no resets or Fable.",
      (tester) async {
        await showPhone(tester, backend);

        expect(footWords(tester), ['39%', '28%', '48%', '55%', '87%']);
      },
    );

    testWidgets(
      'when Home opens, '
      "then Claude's and Codex's marks, then CPU's, RAM's and Disk's icons, stand in that order on its foot, each before its figure.",
      (tester) async {
        await showPhone(tester, backend);

        final marks = [
          for (final (glyph, figure) in [
            (Glyphs.claude, '39%'),
            (Glyphs.codex, '28%'),
            (Glyphs.cpu, '48%'),
            (Glyphs.ram, '55%'),
            (Glyphs.disk, '87%'),
          ])
            (
              tester.getRect(onFoot(findGlyph(glyph))).right,
              tester.getRect(onFoot(find.text(figure))).left,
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

    testWidgets('when you tap its foot, '
        'then the Machine panel rises as a sheet across the screen.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openMachineSheet(tester);

      final screen = tester.getRect(find.byType(Home));
      final sheet = tester.getRect(machinePanel);
      expect((sheet.left, sheet.right), (screen.left, screen.right));
      // To the screen's foot, as zoomed sizes add up to it (L128).
      expect(sheet.bottom, greaterThanOrEqualTo(screen.bottom - 1e-9));
    });

    testWidgets(
      'when you tap its foot, '
      "then the sheet reads Remaining's resets and Fable's own window, which the foot leaves out.",
      (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        final words = panelWords(tester);
        // Up to Pause all, at the sheet's foot.
        expect(
          words.sublist(
            words.indexOf('Remaining'),
            words.indexOf('Hold to pause all'),
          ),
          [
            'Remaining',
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
          ],
        );
      },
    );

    testWidgets(
      'when you tap its foot, '
      "then in the sheet each of Remaining's windows' words sit under its bar, from the bar's start.",
      (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        final codex = barBeside(tester, 'Codex');
        final words = tester.getRect(
          inMachinePanel(find.text('resets in 2d 16h')),
        );
        expect(words.top, greaterThan(codex.bottom));
        expect(words.left, moreOrLessEquals(codex.left));
      },
    );

    testWidgets(
      'when you tap its foot, '
      "then the sheet rises from the screen's foot within the motion limit.",
      (tester) async {
        await showPhone(tester, backend);

        await tester.tap(machineFoot);
        await tester.pump();
        await tester.pump(midMotion);
        final rising = tester.getRect(machinePanel).top;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(machinePanel).top;
        await tester.pump(motionLimit);
        final risen = tester.getRect(machinePanel).top;

        expect(
          rising,
          inExclusiveRange(risen, tester.getRect(find.byType(Home)).bottom),
        );
        expect(atLimit, risen);
      },
    );
  });

  testWidgets("Given the page's chats and machine, "
      'when Home opens, '
      "then its foot is under the list, at the screen's foot.", (tester) async {
    await showPhone(
      tester,
      FakeBackend(chats: ChatState.chats, machine: MachinePage.drawn),
    );

    final home = tester.getRect(find.byType(Home));
    final foot = tester.getRect(machineFoot);
    expect(foot.bottom, moreOrLessEquals(home.bottom));
    expect(tester.getRect(find.byType(ChatList)).top, lessThan(foot.top));
  });

  testWidgets('Given no reading yet, '
      'when Home opens, '
      'then its foot reads – for CPU, RAM, Disk, Claude and Codex.', (
    tester,
  ) async {
    await showPhone(tester, FakeBackend());

    expect(footWords(tester), ['–', '–', '–', '–', '–']);
  });
}
