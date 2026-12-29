import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/code_hold_test.dart' show dragOnTo, holdOn, lift;
import '../phone/note_lines_in_sight_test.dart' as phone show standsOf;
import '../support/code_cursor.dart' show clickWord, pressKeys;
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'note_lines_begun_test.dart' show dragGutterOnto;
import 'review_notes_test.dart' show ctrlClick, newNote;

// As a note opens on a review's lines, the line it's on stays where it is, in
// sight, with the note under it, wherever the pointer ended (L688): it's what
// you're about to write about. The picker's first change takes out line 12
// and puts in lines 12 and 13, its lines 10 and 11 as they were.

const line10 = '  Widget build(BuildContext context, WidgetRef ref) {';
const removed12 = '    return ModelList(models);';
const added12 = '    final picked = ref.watch(pickedProvider);';
const added13 = '    return ModelList(models, picked: picked);';

/// How far the new note's box stands under the line reading [text].
double noteUnder(WidgetTester tester, String text) =>
    tester.getRect(newNote).top - tester.getRect(codeLine(text)).bottom;

void main() {
  readsSemantics();

  group('Given the review of picker.dart given the window,', () {
    Future<void> openIt(WidgetTester tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
    }

    testWidgets(
      'when the gutter is dragged from the line taken out, 12, down to line 13, added, and let go, '
      'then the line taken out stands where it stood in every frame, the note under it.',
      (tester) async {
        await openIt(tester);
        final stood = tester.getTopLeft(codeLine(removed12)).dy;

        final mouse = await dragGutterOnto(
          tester,
          from: removed12,
          to: added13,
        );
        await mouse.up();
        await tester.pump();
        final tops = await topsOf(tester, codeLine(removed12));

        expect(tops, allAt(stood));
        expect(noteUnder(tester, removed12), greaterThanOrEqualTo(0));
      },
    );

    testWidgets(
      'when the gutter is dragged from line 13, added, up to line 12, added, and let go, '
      'then line 13 stands where it stood in every frame, the note under it.',
      (tester) async {
        await openIt(tester);
        final stood = tester.getTopLeft(codeLine(added13)).dy;

        final mouse = await dragGutterOnto(tester, from: added13, to: added12);
        await mouse.up();
        await tester.pump();
        final tops = await topsOf(tester, codeLine(added13));

        expect(tops, allAt(stood));
        expect(noteUnder(tester, added13), greaterThanOrEqualTo(0));
      },
    );

    testWidgets(
      'when line 13, added, is clicked, the up arrow goes to the line taken out over it, and c is pressed, '
      'then the line taken out stands where it stood in every frame, the note under it.',
      (tester) async {
        await openIt(tester);
        await clickWord(tester, reviewCode, added13, 'models');
        await pressKeys(tester, [
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowUp,
        ]);
        final stood = tester.getTopLeft(codeLine(removed12)).dy;

        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.pump();
        final tops = await topsOf(tester, codeLine(removed12));

        expect(tops, allAt(stood));
        expect(noteUnder(tester, removed12), greaterThanOrEqualTo(0));
      },
    );

    testWidgets(
      'when a note is open on line 10, and the gutter is dragged from the line taken out, 12, down to line 13, added, and let go, '
      'then the line taken out stands in sight, the note under it.',
      (tester) async {
        await openIt(tester);
        await ctrlClick(tester, line10);

        final mouse = await dragGutterOnto(
          tester,
          from: removed12,
          to: added13,
        );
        await mouse.up();
        await letPageSettle(tester);

        final line = tester.getRect(codeLine(removed12));
        expect(line.top, greaterThanOrEqualTo(tester.getRect(reviewCode).top));
        expect(noteUnder(tester, removed12), greaterThanOrEqualTo(0));
      },
    );
  });

  group('Given the review of picker.dart open on the phone,', () {
    Future<void> openIt(WidgetTester tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');
    }

    testWidgets(
      'when a finger held on the line taken out, 12, is dragged down to line 13, added, and lifted, '
      "then the line taken out stands in sight above the note's sheet.",
      (tester) async {
        await openIt(tester);

        final finger = await holdOn(tester, phoneText(removed12.trim()));
        await dragOnTo(tester, finger, phoneText(added13.trim()));
        await lift(tester, finger);

        expect(
          phone.standsOf(tester, phoneText(removed12.trim()), up: 0).lineAbove,
          isTrue,
        );
      },
    );

    testWidgets(
      'when a finger held on line 13, added, is dragged up to the line taken out and lifted, '
      "then line 13 stands in sight above the note's sheet.",
      (tester) async {
        await openIt(tester);

        final finger = await holdOn(tester, phoneText(added13.trim()));
        await dragOnTo(tester, finger, phoneText(removed12.trim()));
        await lift(tester, finger);

        expect(
          phone.standsOf(tester, phoneText(added13.trim()), up: 0).lineAbove,
          isTrue,
        );
      },
    );
  });
}
