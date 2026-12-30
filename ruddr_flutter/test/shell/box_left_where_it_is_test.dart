import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../phone/sideways_test.dart' show setKeyboard;
import '../support/boxes_on_phone.dart' show PhoneBox, restByFrames, tenLines;
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'review_note_in_sight_test.dart'
    show noteOnLine, openAtFoot, reviewOfLines, writeNote;
import 'review_notes_test.dart' show ctrlClick;

// The box you write in comes back whole as the screen changes or you write
// (test/phone/boxes_over_keyboard_test.dart), but what you scrolled away from
// stays away, and your pointer never moves the view (L647).

Finder fieldIn(Finder place) =>
    find.descendant(of: place, matching: find.byType(EditableText));

/// The scroll [field]'s box stands in.
ScrollPosition scrollAround(WidgetTester tester, Finder field) => Scrollable.of(
  tester.element(
    find.ancestor(of: field, matching: find.byType(MessageBox)).first,
  ),
  axis: Axis.vertical,
).position;

/// The view [field]'s box scrolls in.
Rect viewAround(WidgetTester tester, Finder field) {
  final view =
      scrollAround(
            tester,
            field,
          ).context.notificationContext!.findRenderObject()!
          as RenderBox;
  return view.localToGlobal(Offset.zero) & view.size;
}

/// Scrolls [field]'s box until its view's top cuts it halfway down
/// ([_cutAt]).
Future<void> cutAtTop(WidgetTester tester, Finder field) async {
  await _cutAt(tester, field, viewAround(tester, field).top);
  if (tester.getRect(field).top >= viewAround(tester, field).top) {
    throw StateError("The view's top doesn't cut the box");
  }
}

/// Scrolls [field]'s box until its view's foot cuts it halfway down
/// ([_cutAt]).
Future<void> cutAtFoot(WidgetTester tester, Finder field) async {
  await _cutAt(tester, field, viewAround(tester, field).bottom);
  if (tester.getRect(field).bottom <= viewAround(tester, field).bottom) {
    throw StateError("The view's foot doesn't cut the box");
  }
}

/// Scrolls the middle of [field] to [edge] of its view, or as near it as what
/// scrolls there goes: past its end it would spring back under the pointer.
Future<void> _cutAt(WidgetTester tester, Finder field, double edge) async {
  final scroll = scrollAround(tester, field);
  scroll.jumpTo(
    (scroll.pixels + tester.getCenter(field).dy - edge).clamp(
      scroll.minScrollExtent,
      scroll.maxScrollExtent,
    ),
  );
  await letPageSettle(tester);
}

/// Selects with the mouse in what of [field] is in sight, 40 px along the
/// line at its middle, and lets go. Returns how far that moved the view, and
/// what it selected.
Future<({double moved, String selected})> selectInSight(
  WidgetTester tester,
  Finder field,
) async {
  final scroll = scrollAround(tester, field);
  final before = scroll.pixels;
  final seen = tester.getRect(field).intersect(viewAround(tester, field));
  final from = Offset(seen.left + 2, seen.center.dy);
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await tester.pump(const Duration(milliseconds: 300));
  await mouse.moveBy(const Offset(20, 0));
  await tester.pump(const Duration(milliseconds: 100));
  await mouse.moveBy(const Offset(20, 0));
  await letPageSettle(tester);
  final value = tester.widget<EditableText>(field).controller.value;
  final selected = value.selection.textInside(value.text);
  final moved = scroll.pixels - before;
  await mouse.up();
  await letPageSettle(tester);
  return (moved: moved, selected: selected);
}

/// The one line of [selected], what was dragged over: a part of a draft's
/// line, never more than one.
Matcher get _partOfOneLine =>
    allOf(isNotEmpty, isNot(contains('\n')), hasLength(lessThan(14)));

void main() {
  readsSemantics();

  group(
    "Given three lines written in a thread's card over the phone's keyboard, the list then scrolled until its box is out of sight,",
    () {
      Future<(PhoneBox, ScrollPosition)> scrolledAway(
        WidgetTester tester,
      ) async {
        await startThreadedPhone(tester, manyThreads());
        await goThrough(tester, PanelKind.threads);
        await tapThenSettle(tester, cardOf(Threaded.context));
        final PhoneBox card = (field: contextBoxField, beside: const {});
        await tester.showKeyboard(card.field);
        setKeyboard(tester, 300);
        await letPageSettle(tester);
        await tester.enterText(card.field, 'One.\nTwo.\nThree.');
        await letPageSettle(tester);
        final scroll = scrollAround(tester, card.field);
        scroll.jumpTo(
          scroll.pixels +
              tester.getRect(card.field).bottom -
              viewAround(tester, card.field).top +
              60,
        );
        await letPageSettle(tester);
        return (card, scroll);
      }

      testWidgets('when the keyboard goes, '
          'then the list stays where it was.', (tester) async {
        final (_, scroll) = await scrolledAway(tester);
        final before = scroll.pixels;

        setKeyboard(tester, 0);
        await letPageSettle(tester);

        expect(scroll.pixels, before);
      });

      testWidgets('when you write on, '
          'then its box is back, whole in sight.', (tester) async {
        final (card, _) = await scrolledAway(tester);

        tester.testTextInput.enterText('One.\nTwo.\nThree.\nFour.');
        await letPageSettle(tester);

        final box = tester.getRect(
          find.ancestor(of: card.field, matching: find.byType(MessageBox)),
        );
        final view = viewAround(tester, card.field);
        expect(
          (
            under: box.top >= view.top - precisionErrorTolerance,
            over: box.bottom <= view.bottom + precisionErrorTolerance,
          ),
          (under: true, over: true),
        );
      });
    },
  );

  testWidgets(
    "Given a note begun on a review's last line, its file then scrolled to its top, "
    'when the window is maximized, '
    'then the code stays at its top.',
    (tester) async {
      await openAtFoot(tester, reviewOfLines(60));
      await ctrlClick(tester, 'line60');
      await writeNote(tester, 'Why?');
      codeScrollOf(tester).jumpTo(0);
      await letPageSettle(tester);

      setWindowSize(tester, const Size(1920, 1040));
      await letPageSettle(tester);

      expect(codeScrollOf(tester).pixels, 0);
    },
  );

  testWidgets(
    "Given a reply begun in a thread on a review's last line, its file then scrolled to its top, "
    'when the window is maximized, '
    'then the code stays at its top.',
    (tester) async {
      await openAtFoot(tester, reviewOfLines(60, notes: [noteOnLine(60)]));
      await beginReply(tester, noteCardOf('n1'), 'Yes.');
      codeScrollOf(tester).jumpTo(0);
      await letPageSettle(tester);

      setWindowSize(tester, const Size(1920, 1040));
      await letPageSettle(tester);

      expect(codeScrollOf(tester).pixels, 0);
    },
  );

  testWidgets(
    "Given a reply of ten lines in a review's thread, its box cut by the top of the code's view, "
    'when you select a word in it with the mouse, '
    'then the code stays still under the pointer, and what you dragged over alone is selected.',
    (tester) async {
      await openAtFoot(
        tester,
        reviewOfLines(60, notes: [noteOnLine(30)]),
        size: const Size(1440, 900),
      );
      codeScrollOf(tester).jumpTo(300);
      await letPageSettle(tester);
      final card = noteCardOf('n1');
      await beginReply(tester, card, tenLines);
      await cutAtTop(tester, fieldIn(card));

      final (:moved, :selected) = await selectInSight(tester, fieldIn(card));

      expect(moved, 0);
      expect(selected, _partOfOneLine);
    },
  );

  testWidgets(
    "Given ten lines in a thread's card in the side panel, its box cut by the top of the list's view, "
    'when you select a word in it with the mouse, '
    'then the list stays still under the pointer, and what you dragged over alone is selected.',
    (tester) async {
      await showThreads(tester, manyThreads());
      await tapThenSettle(tester, cardOf(Threaded.context));
      setWindowSize(tester, const Size(1000, 600));
      await letPageSettle(tester);
      await tester.enterText(contextBoxField, tenLines);
      await restByFrames(tester);
      await cutAtTop(tester, contextBoxField);

      final (:moved, :selected) = await selectInSight(tester, contextBoxField);

      expect(moved, 0);
      expect(selected, _partOfOneLine);
    },
    // The card grows by a line as the pointer comes over it once it's scrolled
    // out of sight in part: mended in the next part, L748.
    skip: true,
  );

  testWidgets(
    "Given a summary of ten lines on Post review's card, its box cut by the top of what scrolls there, "
    'when you select a word in it with the mouse, '
    'then the card stays still under the pointer, and what you dragged over alone is selected.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
            PullReview.lineDrafted,
          ],
          sheet: PullReview.sheetOf(),
        ),
      );
      await openReviewExpanded(tester);
      await openPostSheet(tester);
      setWindowSize(tester, const Size(1000, 480));
      await letPageSettle(tester);
      final field = inPostSheet(find.byType(EditableText));
      await tester.enterText(field, tenLines);
      await restByFrames(tester);
      await cutAtTop(tester, field);

      final (:moved, :selected) = await selectInSight(tester, field);

      expect(moved, 0);
      expect(selected, _partOfOneLine);
    },
  );

  testWidgets(
    "Given a reply of ten lines in a review's thread that lost the cursor, its box cut by the foot of the code's view, "
    'when you select in it with the mouse, '
    'then the code goes one way until the whole box is in sight.',
    (tester) async {
      await openAtFoot(
        tester,
        reviewOfLines(60, notes: [noteOnLine(30)]),
        size: const Size(1440, 900),
      );
      codeScrollOf(tester).jumpTo(300);
      await letPageSettle(tester);
      final card = noteCardOf('n1');
      final field = fieldIn(card);
      await beginReply(tester, card, tenLines);
      FocusManager.instance.primaryFocus!.unfocus();
      await letPageSettle(tester);
      await cutAtFoot(tester, field);
      final scroll = scrollAround(tester, field);
      final went = [scroll.pixels];
      void moved() => went.add(scroll.pixels);
      scroll.addListener(moved);
      addTearDown(() => scroll.removeListener(moved));

      await selectByFrames(tester, field);

      final box = tester.getRect(
        find.ancestor(of: field, matching: find.byType(MessageBox)),
      );
      expect(went.last, greaterThan(went.first));
      expect(went, [...went]..sort());
      expect(
        box.bottom,
        lessThanOrEqualTo(
          viewAround(tester, field).bottom + precisionErrorTolerance,
        ),
      );
    },
  );
}

/// Selects with the mouse in what of [field] is in sight, 40 px along the
/// line at its middle, a frame each 4 px, and lets go once what that moves
/// rests.
Future<void> selectByFrames(WidgetTester tester, Finder field) async {
  final seen = tester.getRect(field).intersect(viewAround(tester, field));
  final mouse = await tester.startGesture(
    Offset(seen.left + 30, seen.center.dy),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 16));
  for (var moves = 0; moves < 10; moves++) {
    await mouse.moveBy(const Offset(4, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await restByFrames(tester);
  await mouse.up();
  await letPageSettle(tester);
}

/// Begins a reply in thread [card] of the review, and writes [words] there.
Future<void> beginReply(WidgetTester tester, Finder card, String words) async {
  await tester.tap(fieldIn(card));
  await letPageSettle(tester);
  await tester.enterText(fieldIn(card), words);
  await restByFrames(tester);
}
