import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart'
    show Offset, Scrollable, ScrollableState, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/unit_card_test.dart'
    show cardsAround, lastWords, showsLastWords, withCardsAround;
import '../support/app.dart' show findGlyph;
import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart' show setReducedMotion;
import 'state_today_test.dart' show fullButton, openTodayOnPhone, pressBack;

// A unit's sheet on the phone (state.md, *A rest on a bar or a block*;
// L166): a tap on a unit's block opens its card as the phone's sheet, its
// title whole, as on the desktop. It tells its own unit's story (state.md,
// *Today and Next on the phone*; state-r3/p3 A, page 47's hist): its own
// steps, then its item, whose whole history a tap opens in the sheet, ‹
// and Back coming back (A225).

/// S318, Grok's account, up next under Grok replaces Cursor.
final grokAccount = StatePage.grokAccountUnit;

/// Its item's title.
const grokItem = 'Grok replaces Cursor';

/// Where what [finder] finds stands below the top of the unit's sheet.
double belowSheetTop(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder).dy - tester.getTopLeft(find.byType(UnitCard)).dy;

void main() {
  testWidgets(
    "Given Sync v2 with A110 up next in the implementer's order, upright on the phone, its state open, "
    'when you tap its block, '
    'then its sheet shows its title whole, to its last words, "$lastWords".',
    (tester) async {
      await openTodayOnPhone(tester, withCardsAround());

      await tapAndLetEnd(tester, nextBlockOf(cardsAround.title));

      expect(showsLastWords(tester, cardsAround.title, lastWords), isTrue);
    },
  );

  group(
    'Given Grok replaces Cursor with S316 passed, S317 at work and S318 queued under it, each step a line naming its unit, upright on the phone, its state open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(state: StatePage.grokItem);
      });

      testWidgets(
        "when you tap S318's block, "
        'then its sheet shows its one step, then its item by its title, under it (state-r3/p3 A).',
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));

          final step = onCard(
            find.text('S318 · queued for implementer', findRichText: true),
          );
          expect(stepsOnCard(tester), ['S318 · queued for implementer']);
          expect(
            tester.getTopLeft(itemRowOnCard(grokItem)).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(step).dy),
          );
        },
      );

      testWidgets(
        "when you tap S318's block and then its item's row, "
        "then the sheet shows the item's whole history, every unit's steps and its own words, the latest first (state-r3/p3 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));

          await tapAndLetEnd(tester, itemRowOnCard(grokItem));

          expect(stepsOnCard(tester), [
            'S317 · implementer works on it',
            'S316 · passed, round 2',
            'S316 · in review, round 2 · reviewer',
            'S316 · in review, round 1 · reviewer',
            'S318 · queued for implementer',
            'S317 · queued for implementer',
            'S316 · implementer works on it',
            'S316 · queued for implementer',
            "Hold the Cursor CLI's work: Grok's CLI replaces it",
          ]);
        },
      );

      testWidgets(
        "when you tap S318's block and then its item's row, "
        "then the item's history is headed by ‹ and the item's title, level, S318's title gone.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));

          await tapAndLetEnd(tester, itemRowOnCard(grokItem));

          final back = tester.getRect(onCard(findGlyph(Glyphs.back)));
          final title = tester.getRect(onCard(find.text(grokItem)));
          expect(
            (
              before: back.right <= title.left,
              level: (back.center.dy - title.center.dy).abs() < 1,
              unit: onCard(find.text(grokAccount.title)).evaluate().length,
            ),
            (before: true, level: true, unit: 0),
          );
        },
      );

      testWidgets(
        "when you tap S318's block and then its item's row, "
        "then the item's history starts rising into place as S318's view fades out.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          final passed = onCard(
            find.text('S316 · passed, round 2', findRichText: true),
          );

          await tester.tap(itemRowOnCard(grokItem));
          await tester.pump();
          await tester.pump(midMotion);
          final rising = belowSheetTop(tester, passed);
          final leaving = opacityOf(
            tester,
            onCard(find.text("First in the implementer's order")),
          );
          await letMotionEnd(tester);
          final risen = belowSheetTop(tester, passed);

          expect(
            (rising: rising > risen, fading: leaving > 0 && leaving < 1),
            (rising: true, fading: true),
          );
        },
      );

      testWidgets("when you tap S318's block, its item's row and then ‹, "
          "then the sheet shows S318's one step again, and its item's row.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend);
        await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
        await tapAndLetEnd(tester, itemRowOnCard(grokItem));

        await tapAndLetEnd(tester, onCard(findGlyph(Glyphs.back)));

        expect(stepsOnCard(tester), ['S318 · queued for implementer']);
        expect(itemRowOnCard(grokItem), findsOneWidget);
      });

      testWidgets(
        "when you tap S318's block, its item's row and then ‹, "
        "then S318's view starts coming down into place as the item's history fades out.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          await tapAndLetEnd(tester, itemRowOnCard(grokItem));
          final place = onCard(find.text("First in the implementer's order"));

          await tester.tap(onCard(findGlyph(Glyphs.back)));
          await tester.pump();
          await tester.pump(midMotion);
          final coming = belowSheetTop(tester, place);
          final leaving = opacityOf(
            tester,
            onCard(find.text('S316 · passed, round 2', findRichText: true)),
          );
          await letMotionEnd(tester);
          final come = belowSheetTop(tester, place);

          expect(
            (coming: coming < come, fading: leaving > 0 && leaving < 1),
            (coming: true, fading: true),
          );
        },
      );

      testWidgets(
        "when you tap S318's block, its item's row and then Android's Back, "
        "then the sheet stays, showing S318's one step again.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          await tapAndLetEnd(tester, itemRowOnCard(grokItem));

          await pressBack(tester);

          expect(find.byType(UnitCard), findsOneWidget);
          expect(stepsOnCard(tester), ['S318 · queued for implementer']);
        },
      );

      testWidgets(
        "when you tap S318's block, its item's row, then Android's Back twice, "
        'then the sheet closes.',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          await tapAndLetEnd(tester, itemRowOnCard(grokItem));

          await pressBack(tester);
          await pressBack(tester);

          expect(find.byType(UnitCard), findsNothing);
        },
      );

      testWidgets(
        "when you tap S318's block, its item's row, then Android's Back twice, the second as the item's history still fades out, "
        'then the sheet closes.',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          await tapAndLetEnd(tester, itemRowOnCard(grokItem));

          await tester.binding.handlePopRoute();
          // Back reaches the navigator once time passes, and the next frame
          // starts S318's view coming back in the item's place.
          await tester.pump(Duration.zero);
          await tester.pump();
          await pressBack(tester);

          expect(find.byType(UnitCard), findsNothing);
        },
      );
    },
  );

  group(
    "Given Grok replaces Cursor with S318's twelve rounds of review, its item's row past the sheet's fold, upright on the phone, its state open,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(state: StatePage.grokLong);
      });

      testWidgets(
        "when you tap S318's block, "
        "then its item's row follows its last step by less than twice the room between its steps.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          final before = tester.getRect(
            onCard(
              find.text(
                'S318 · in review, round 1 · reviewer',
                findRichText: true,
              ),
            ),
          );
          final last = tester.getRect(
            onCard(
              find.text('S318 · queued for implementer', findRichText: true),
            ),
          );
          final row = tester.getRect(itemRowOnCard(grokItem));

          expect(
            row.top - last.bottom < 2 * (last.top - before.bottom),
            isTrue,
          );
        },
      );

      testWidgets(
        "when you tap S318's block, scroll down to its item's row and tap it, "
        "then the item's history opens at its head, its ‹ in reach (A225).",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          final row = itemRowOnCard(grokItem);
          final pastFold = row.hitTestable().evaluate().isEmpty;
          await tester.ensureVisible(row);
          await tester.pump();

          await tapAndLetEnd(tester, row);

          expect(
            (
              pastFold: pastFold,
              back: onCard(
                findGlyph(Glyphs.back),
              ).hitTestable().evaluate().length,
            ),
            (pastFold: true, back: 1),
          );
        },
      );

      testWidgets(
        "when you tap S318's block, scroll down to its item's row and tap it, "
        "then S318's view fades out where it stood, its item's row still in its place (A225).",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
          final row = itemRowOnCard(grokItem);
          await tester.ensureVisible(row);
          await tester.pump();
          final stood = tester.getTopLeft(row).dy;

          await tester.tap(row);
          await tester.pump();
          await tester.pump(midMotion);
          final stands = tester.getTopLeft(row).dy;
          final leaving = opacityOf(tester, row);

          expect(
            (
              stays: (stands - stood).abs() < 1,
              fading: leaving > 0 && leaving < 1,
            ),
            (stays: true, fading: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Grok replaces Cursor with S318's twelve rounds of review, its item's row past the sheet's fold, upright on the phone with Remove animations on, its state open, "
    "when you tap S318's block, scroll down to its item's row and tap it, "
    "then the item's history's ‹ is in reach in the first frame it draws (A225).",
    (tester) async {
      setReducedMotion(tester);
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.grokLong),
      );
      await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
      final row = itemRowOnCard(grokItem);
      final pastFold = row.hitTestable().evaluate().isEmpty;
      await tester.ensureVisible(row);
      await tester.pump();

      await tester.tap(row);
      // Read as the first frame is drawn, before what follows it.
      late final int inReach;
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => inReach = onCard(
          findGlyph(Glyphs.back),
        ).hitTestable().evaluate().length,
      );
      await tester.pump();

      expect(
        (pastFold: pastFold, inReach: inReach),
        (pastFold: true, inReach: 1),
      );
    },
  );

  testWidgets(
    "Given Grok replaces Cursor with S318's twelve rounds of review, sideways on the phone, its state given the screen, "
    "when you tap S318's block, its item's row, fling up through the item's history and press Android's Back as it coasts, "
    "then S318's view comes back still, at its head (A225).",
    (tester) async {
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.grokLong),
        window: const Size(720, 320),
      );
      await tapAndLetEnd(tester, fullButton('Expand'));
      await tapAndLetEnd(tester, nextBlockOf(grokAccount.title));
      final row = itemRowOnCard(grokItem);
      await tester.ensureVisible(row);
      await tester.pump();
      await tapAndLetEnd(tester, row);
      final sheet = onCard(find.byType(Scrollable));
      final scroll = tester.state<ScrollableState>(sheet).position;

      await tester.fling(sheet, const Offset(0, -65), 750);
      await tester.pump(const Duration(milliseconds: 72));
      final coasting = scroll.isScrollingNotifier.value;
      await pressBack(tester);
      await tester.pumpAndSettle();

      expect(
        (
          coasting: coasting,
          unit: onCard(find.text(grokAccount.title)).evaluate().length,
          atHead: scroll.extentBefore,
        ),
        (coasting: true, unit: 1, atHead: 0),
      );
    },
  );
}
