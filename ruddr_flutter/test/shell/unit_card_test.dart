import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show openToday;

// A unit's card on the desktop (state.md, *A rest on a bar or a block*;
// L166; the owner, 2026-11-19: "I don't have a way to see the title of the
// cards on the desktop, as hovering is also subject to cutting"): the card
// a rest shows holds its unit's title whole, over as many lines as it
// takes, with its kind after where it stands; it keeps its width and grows
// down, or opens over what it's of where there's no room under it.

/// A110, up next, its title longer than its block.
final cardsAround = StatePage.cardsAroundUnit;

/// The last words of A110's title.
const lastWords = "a page's margin";

/// Sync v2's state with A110 alone in the implementer's order.
FakeBackend withCardsAround() =>
    StatePage.backend(state: StatePage.today.copyWith(units: [cardsAround]));

/// Sync v2's state with A110 alone in its second implementer's order, its
/// lane under the implementer's, its second reviewer's the last.
FakeBackend withCardsLow() => StatePage.backend(
  state: StatePage.today.copyWith(
    units: [
      StateUnit(
        name: cardsAround.name,
        title: cardsAround.title,
        kind: cardsAround.kind,
        member: StatePage.implementer2.name,
        reviewer: cardsAround.reviewer,
        status: cardsAround.status,
        place: cardsAround.place,
        steps: cardsAround.steps,
      ),
    ],
  ),
  chats: StatePage.widerTeam,
);

/// How the card draws [title].
RenderParagraph titleOnCard(WidgetTester tester, String title) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: onCard(find.text(title)),
        matching: find.byType(RichText),
      ),
    );

/// How many lines the card's [title] takes.
int linesOf(WidgetTester tester, String title) => titleOnCard(tester, title)
    .getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: title.length),
    )
    .map((box) => box.top)
    .toSet()
    .length;

/// Whether the card's [title] shows its last [words], uncut, inside it.
bool showsLastWords(WidgetTester tester, String title, String words) {
  final paragraph = titleOnCard(tester, title);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: title.length - words.length,
      extentOffset: title.length,
    ),
  );
  final card = tester.getRect(find.byType(UnitCard));
  return !paragraph.didExceedMaxLines &&
      boxes.isNotEmpty &&
      boxes.every((box) {
        final rect = MatrixUtils.transformRect(
          paragraph.getTransformTo(null),
          box.toRect(),
        );
        return card.contains(rect.topLeft) && card.contains(rect.bottomRight);
      });
}

void main() {
  group(
    "Given Sync v2 with A110 up next in the implementer's order, its title longer than its block, its state open,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withCardsAround();
      });

      testWidgets(
        'when the mouse rests on its block, '
        'then its card shows its title whole, to its last words, "$lastWords".',
        (tester) async {
          await openToday(tester, backend);

          await restMouseOn(tester, nextBlockOf(cardsAround.title));

          expect(showsLastWords(tester, cardsAround.title, lastWords), isTrue);
        },
      );

      testWidgets('when the mouse rests on its block, '
          'then its card reads "Up next · a feature" under its title.', (
        tester,
      ) async {
        await openToday(tester, backend);

        await restMouseOn(tester, nextBlockOf(cardsAround.title));

        final stands = onCard(find.text('Up next · a feature'));
        expect(
          (
            reads: stands.evaluate().length,
            under:
                tester.getTopLeft(stands).dy >=
                tester.getBottomLeft(onCard(find.text(cardsAround.title))).dy,
          ),
          (reads: 1, under: true),
        );
      });
    },
  );

  group(
    "Given Sync v2 with two more members and A110 up next in its second implementer's order, its state open in a window 480 px tall,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withCardsLow();
      });

      testWidgets('when the mouse rests on its block, '
          'then its card opens over the block, its title whole.', (
        tester,
      ) async {
        await openToday(tester, backend, window: const Size(1280, 480));
        final block = nextBlockOf(cardsAround.title);

        await restMouseOn(tester, block);

        expect(
          (
            over:
                tester.getRect(find.byType(UnitCard)).bottom <=
                tester.getRect(block).top,
            whole: showsLastWords(tester, cardsAround.title, lastWords),
          ),
          (over: true, whole: true),
        );
      });

      testWidgets('when the mouse rests on its block for a hover\'s wait, '
          'then its card grows up from its foot, by the block.', (
        tester,
      ) async {
        await openToday(tester, backend, window: const Size(1280, 480));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(nextBlockOf(cardsAround.title)));
        await tester.pump(Motion.hoverDelay);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(find.byType(UnitCard));
        await letMotionEnd(tester);
        final grown = tester.getRect(find.byType(UnitCard));

        expect(
          (
            foot: (midway.bottom - grown.bottom).abs() < 1,
            growing: midway.height < grown.height,
          ),
          (foot: true, growing: true),
        );
      });
    },
  );

  testWidgets(
    'Given Grok replaces Cursor with S316 passed, S317 at work and S318 queued under it, each step a line naming its unit, its state open, '
    "when the mouse rests on S318's block, "
    'then its card shows no history, neither its step nor its item by its title (state-r3/p3 A).',
    (tester) async {
      await openToday(tester, StatePage.backend(state: StatePage.grokItem));

      await restMouseOn(tester, nextBlockOf(StatePage.grokAccountUnit.title));

      expect(
        (
          card: find.byType(UnitCard).evaluate().length,
          steps: onCard(find.byType(StateHistory)).evaluate().length,
          item: onCard(find.text('Grok replaces Cursor')).evaluate().length,
        ),
        (card: 1, steps: 0, item: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, "
    "when the mouse rests on Batch retries' block, "
    'then its card shows its title on one line.',
    (tester) async {
      await openToday(tester, StatePage.backend(state: StatePage.today));

      await restMouseOn(tester, nextBlockOf('Batch retries'));

      expect(linesOf(tester, 'Batch retries'), 1);
    },
  );
}
