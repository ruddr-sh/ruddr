import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewLineRow, ReviewPhoneLine;

import '../phone/code_hold_test.dart' show dragOnTo, holdOn, lift;
import '../support/code_cursor.dart' show clickWord, pressKeys;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_notes_test.dart' show newNote, numberOf;

// A note on lines you drag over holds the line you began on, whichever way
// you drag, at that line's end of the change (L683; review.md): begun on a
// line a change added, the lines as they are now; on one it took out, the
// lines as they were. The picker's first change takes out line 12 and puts
// in lines 12 and 13, its lines 10, 11 and 14 as they were.

const line10 = '  Widget build(BuildContext context, WidgetRef ref) {';
const removed12 = '    return ModelList(models);';
const added12 = '    final picked = ref.watch(pickedProvider);';
const added13 = '    return ModelList(models, picked: picked);';
const line44 = '    _keep(model);';

/// The first line of picker_test.dart, under the picker in All changes.
const testLine1 = 'void main() {';

/// The lines the code [code] finds shades as a note's, down it: each by its
/// number and its sign, `12 +` for one added and `12 −` for one taken out.
List<String> litIn(WidgetTester tester, Finder code) => [
  for (final row in tester.widgetList(
    find.descendant(
      of: code,
      matching: find.byWidgetPredicate(
        (widget) => widget is ReviewLineRow || widget is ReviewPhoneLine,
      ),
    ),
  ))
    if (row
        case ReviewLineRow(taken: _?, row: final each) ||
            ReviewPhoneLine(taken: _?, row: final each))
      switch (each.line.kind) {
        ReviewLineKind.added => '${each.line.newLine} +',
        ReviewLineKind.removed => '${each.line.oldLine} −',
        ReviewLineKind.context => '${each.line.newLine}',
      },
];

/// What a new note says it's on.
Finder noteOn(String lines) => find.text('On “$lines”');

/// Drags the mouse over the gutter from the line reading [from] to the one
/// reading [to], and keeps it down there.
Future<TestGesture> dragGutterOnto(
  WidgetTester tester, {
  required String from,
  required String to,
}) async {
  final mouse = await tester.startGesture(
    numberOf(tester, from),
    kind: PointerDeviceKind.mouse,
  );
  await mouse.moveTo(numberOf(tester, to));
  await tester.pump();
  return mouse;
}

/// Opens All changes in the review's list.
Future<void> openAllChanges(WidgetTester tester) async {
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('All changes')));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group('Given the review of picker.dart given the window,', () {
    Future<void> openIt(WidgetTester tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
    }

    testWidgets(
      'when the gutter is dragged from line 13, added, up to the line taken out, '
      'then lines 12 and 13 as added are lit as it goes, and the note is on them.',
      (tester) async {
        await openIt(tester);

        final mouse = await dragGutterOnto(
          tester,
          from: added13,
          to: removed12,
        );
        final lit = litIn(tester, reviewCode);
        await mouse.up();
        await letPageSettle(tester);

        expect(lit, ['12 +', '13 +']);
        expect(litIn(tester, reviewCode), lit);
        expect(
          find.descendant(of: newNote, matching: noteOn('picker.dart 12–13')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when the gutter is dragged from the line taken out, 12, up to line 10, '
      'then lines 10 to 12 as they were are lit as it goes, and the note is on them.',
      (tester) async {
        await openIt(tester);

        final mouse = await dragGutterOnto(tester, from: removed12, to: line10);
        final lit = litIn(tester, reviewCode);
        await mouse.up();
        await letPageSettle(tester);

        expect(lit, ['10', '11', '12 −']);
        expect(litIn(tester, reviewCode), lit);
        expect(
          find.descendant(of: newNote, matching: noteOn('picker.dart 10–12')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when the gutter is dragged from the line taken out, 12, down to line 13, added, '
      'then the line taken out alone is lit as it goes, and the note is on it.',
      (tester) async {
        await openIt(tester);

        final mouse = await dragGutterOnto(
          tester,
          from: removed12,
          to: added13,
        );
        final lit = litIn(tester, reviewCode);
        await mouse.up();
        await letPageSettle(tester);

        expect(lit, ['12 −']);
        expect(litIn(tester, reviewCode), lit);
        expect(
          find.descendant(of: newNote, matching: noteOn('picker.dart 12')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when line 13, added, is clicked, Shift and the up arrow select on to the line taken out, and c is pressed, '
      'then the note is on lines 12 and 13 as added.',
      (tester) async {
        await openIt(tester);

        await clickWord(tester, reviewCode, added13, 'models');
        await pressKeys(tester, [
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowUp,
        ], held: LogicalKeyboardKey.shiftLeft);
        await pressKeys(tester, [LogicalKeyboardKey.keyC]);
        await letPageSettle(tester);

        expect(litIn(tester, reviewCode), ['12 +', '13 +']);
        expect(
          find.descendant(of: newNote, matching: noteOn('picker.dart 12–13')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when the gutter is dragged in All changes from picker_test.dart's first line up to picker.dart's line 44, "
      "then picker_test.dart's first line alone is lit as it goes, and the note is on it.",
      (tester) async {
        await openIt(tester);
        await openAllChanges(tester);

        final mouse = await dragGutterOnto(tester, from: testLine1, to: line44);
        final lit = litIn(tester, reviewCode);
        await mouse.up();
        await letPageSettle(tester);

        expect(lit, ['1 +']);
        expect(
          find.descendant(of: newNote, matching: noteOn('picker_test.dart 1')),
          findsOneWidget,
        );
      },
    );
  });

  group('Given the review of picker.dart open on the phone,', () {
    Future<void> openIt(WidgetTester tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');
    }

    testWidgets(
      'when a finger held on line 13, added, is dragged up to the line taken out and lifted, '
      'then lines 12 and 13 as added are lit as it goes, and the note is on them.',
      (tester) async {
        await openIt(tester);

        final finger = await holdOn(tester, phoneText(added13.trim()));
        await dragOnTo(tester, finger, phoneText(removed12.trim()));
        final lit = litIn(tester, phoneCode);
        await lift(tester, finger);

        expect(lit, ['12 +', '13 +']);
        expect(inReviewSheet(noteOn('picker.dart 12–13')), findsOneWidget);
      },
    );

    testWidgets(
      'when a finger held on the line taken out, 12, is dragged up to line 10 and lifted, '
      'then lines 10 to 12 as they were are lit as it goes, and the note is on them.',
      (tester) async {
        await openIt(tester);

        final finger = await holdOn(tester, phoneText(removed12.trim()));
        await dragOnTo(tester, finger, phoneText(line10.trim()));
        final lit = litIn(tester, phoneCode);
        await lift(tester, finger);

        expect(lit, ['10', '11', '12 −']);
        expect(inReviewSheet(noteOn('picker.dart 10–12')), findsOneWidget);
      },
    );

    testWidgets(
      'when a finger held on the line taken out, 12, is dragged down to line 13, added, and lifted, '
      'then the line taken out alone is lit as it goes, and the note is on it.',
      (tester) async {
        await openIt(tester);

        final finger = await holdOn(tester, phoneText(removed12.trim()));
        await dragOnTo(tester, finger, phoneText(added13.trim()));
        final lit = litIn(tester, phoneCode);
        await lift(tester, finger);

        expect(lit, ['12 −']);
        expect(inReviewSheet(noteOn('picker.dart 12')), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Given All changes of the review open on the phone, '
    "when a finger held on picker_test.dart's first line is dragged up to picker.dart's line 44 and lifted, "
    "then picker_test.dart's first line alone is lit as it goes, and the note is on it.",
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openAllChanges(tester);

      final finger = await holdOn(tester, phoneText(testLine1));
      await dragOnTo(tester, finger, phoneText(line44.trim()));
      final lit = litIn(tester, phoneCode);
      await lift(tester, finger);

      expect(lit, ['1 +']);
      expect(inReviewSheet(noteOn('picker_test.dart 1')), findsOneWidget);
    },
  );
}
