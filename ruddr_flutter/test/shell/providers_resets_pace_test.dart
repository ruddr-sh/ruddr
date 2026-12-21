import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/buttons.dart' show paletteOf;
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/threads.dart' show restOn;

// Providers on the desktop, round 2 (design page 66, `#desk`;
// subscriptions.md and machine.md, *Providers*; A238): a combined bar says
// when it next resets and, as the pointer rests on its words, each
// subscription's reset; a pace mark that lasts says how much faster its
// window could go; a window with nothing left, or of a subscription that's
// out, has no pace; and the plan's chip has no border.

/// Claude's combined row's head in Providers.
final claudeHead = inProvidersPanel(find.text('Claude'));

/// How many pace marks stand on [bar], a window's bar in Providers.
int marksOn(WidgetTester tester, Finder bar) =>
    paceMarkOn(tester, bar).evaluate().length;

/// What draws the ground of Second's plan chip, and any line round it.
Iterable<BoxDecoration> chipDecorations(WidgetTester tester) => [
  for (final box in tester.widgetList<Container>(
    find.descendant(of: planChip, matching: find.byType(Container)),
  )) ...[
    if (box.decoration case final BoxDecoration ground) ground,
    if (box.foregroundDecoration case final BoxDecoration line) line,
  ],
];

void main() {
  group(
    "Given design page 66's Second out: Main on Ultra with 93% of its week left and new chats on it, and Second on Max out of its week until Sun 02:31,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith(PlansDrawn.secondOutOnly),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then its week reads 62% left, resetting in 1d 12h as Second comes back, and Fable's 66% left, Second's part out with its week, as it reports no Fable week of its own, resetting in 1d 12h as Second comes back with it (A378), no row saying in all.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '62% left',
            'resets in 1d 12h',
            'Fable · week',
            '66% left',
            'resets in 1d 12h',
            'Main · 8 chats',
            'Second · none until Sun 02:31',
          ]);
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on its week's words, "
        "then their tip names each one's reset, Second's week Sun 02:31 then Main's Mon 12:31.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final words = textOnRow(
            tester,
            windowName('Week', first: true),
            'resets in 1d 12h',
          );

          await restOn(tester, words);

          expect(
            tipSays(words, "Second's week resets Sun 02:31 · Main's Mon 12:31"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then its week's one pace mark stands within Main's 10 parts in 15, the part not out, at the share of Main's week left by Second's return Sun 02:31, the soonest reset (L385).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = tester.getRect(barBeside(tester, '62% left'));
          final mark = tester.getCenter(
            paceMarkOn(tester, barBeside(tester, '62% left')),
          );
          final mainGone = PlansDrawn.readAt.difference(
            PlansDrawn.mainResets.subtract(
              const Duration(minutes: ProvidersDrawn.week),
            ),
          );
          final toSecondBack = PlansDrawn.secondResets.difference(
            PlansDrawn.now,
          );
          final pace =
              10 /
              15 *
              toSecondBack.inMinutes /
              (mainGone.inMinutes + toSecondBack.inMinutes);
          expect(
            mark.dx,
            moreOrLessEquals(bar.left + bar.width * pace, epsilon: .5),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on its week's pace mark, "
        "then its tip says the week lasts past its reset at this pace, with room for 36 times it by Second's return, the soonest, and names no subscription (L385).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mark = paceMarkOn(tester, barBeside(tester, '62% left'));

          await restOn(tester, mark);

          expect(
            tipSays(
              mark,
              'At this pace it lasts past its reset, with room for 36× this pace',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then Fable's bar, none of Main's used and Second's part out with its week (A378), has no pace mark (L385).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(marksOn(tester, barBeside(tester, '66% left')), 0);
        },
      );

      testWidgets(
        'when you click Claude and its head, '
        "then neither of Second's windows has a pace mark, while Main's week has its own.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(
            (
              mainWeek: marksOn(tester, barBeside(tester, '93% left')),
              secondHours: marksOn(
                tester,
                barBeside(tester, 'resets in 4h 33m'),
              ),
              secondWeek: marksOn(tester, barBeside(tester, '0% left')),
            ),
            (mainWeek: 1, secondHours: 0, secondWeek: 0),
          );
        },
      );

      testWidgets(
        "when you click Claude and its head, and rest the pointer on Main's week's pace mark, "
        'then its tip says it lasts past its reset at this pace, with room for 19 times it.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final mark = paceMarkOn(tester, barBeside(tester, '93% left'));

          await restOn(tester, mark);

          expect(
            tipSays(
              mark,
              'At this pace it lasts past its reset, with room for 19× this pace',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you click Claude and its head, '
          "then Second's plan chip stands there, with no line round it.", (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(
          (
            chips: planChip.evaluate().length,
            lines: [
              for (final decoration in chipDecorations(tester))
                ?decoration.border,
            ].length,
          ),
          (chips: 1, lines: 0),
        );
      });

      testWidgets(
        "when you click Claude and its head, and rest the pointer on Second's plan chip, "
        "then the chip's ground shows, the raised hover's.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);

          await restOn(tester, planChip);

          expect(
            [
              for (final decoration in chipDecorations(tester))
                ?decoration.color,
            ],
            [paletteOf(tester, planChip).hoverRaised],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Main on Ultra with 63% of its week left, 4 days and 2 hours into it, and new chats on it, and Second on Max out of its week until Sun 02:31, '
    "when you click Claude and its head, and rest the pointer on Main's week's pace mark, "
    'then its tip says it lasts past its reset at this pace, with room for 2.4 times it.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 37),
            PlansDrawn.secondOut,
          ]),
        ),
      );
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, claudeHead);
      final mark = paceMarkOn(tester, barBeside(tester, '63% left'));

      await restOn(tester, mark);

      expect(
        tipSays(
          mark,
          'At this pace it lasts past its reset, with room for 2.4× this pace',
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given design page 66's both out: Main out of its week until Mon 12:31 with new chats still starting on it, and Second on Max out of its own until Sun 02:31,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith(PlansDrawn.bothOut),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then its week reads 0% left, resetting in 1d 12h as Second comes back, and Fable's 0% left, resetting in 1d 12h too, as Second comes back with its part (A378), each saying when they're back.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '0% left',
            'resets in 1d 12h',
            'Fable · week',
            '0% left',
            'resets in 1d 12h',
            'Main · none until Mon 12:31',
            'Second · none until Sun 02:31',
          ]);
        },
      );

      testWidgets(
        'when you Shift+click Claude, '
        "then no pace mark stands on Claude's bars, Codex's week keeping its own.",
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          expect(
            (
              all: paceMarksInProviders(tester),
              codex: marksOn(tester, barBeside(tester, '68% left')),
            ),
            (all: 1, codex: 1),
          );
        },
      );

      testWidgets(
        'when you Shift+click Claude and its head, '
        "then no pace mark stands on any of Main's or Second's windows, Codex's week keeping its own.",
        (tester) async {
          await showDesktop(tester, backend);
          await shiftClickProviders(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(
            (
              all: paceMarksInProviders(tester),
              codex: marksOn(tester, barBeside(tester, '68% left')),
            ),
            (all: 1, codex: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Main, Claude's one subscription, out of its week until Mon 12:31 with Fable's own all left, "
    'when you Shift+click Claude, '
    "then no pace mark stands on Claude's windows, Fable's either, Codex's week keeping its own.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(machine: PlansDrawn.mainAloneOut()),
      );

      await shiftClickProviders(tester, claudeMark);

      expect(
        (
          all: paceMarksInProviders(tester),
          codex: marksOn(tester, barBeside(tester, '68% left')),
        ),
        (all: 1, codex: 1),
      );
    },
  );
}
