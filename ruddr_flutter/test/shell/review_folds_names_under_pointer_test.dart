import 'package:flutter/painting.dart' show Offset, TextDecoration;
import 'package:flutter/widgets.dart' show Semantics, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, ReviewFileCode;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart' show mouseIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_fold_test.dart' show foldAt, linesOf, shownFrom, theFold;

// What the review's code does under the pointer (review.md, *Round 6*'s
// *Under the pointer*; page 93's #code-e and #code-f): a fold reads as the
// line that opens the scope it hides, muted, after its chevron, which opens
// it all, and shows its buttons only under the pointer, at its right end;
// a name under the pointer is underlined at once in its own colour, on a
// faint ground, its card opening once the pointer rests, as before. On the
// phone, which has no pointer, a fold's buttons stay in view.

/// The picker's 45 lines, its class opening on its line 9, given by their
/// blobs, and its language's symbols at the head as [code] has them.
FakeBackend pickerInClass({ReviewFileCode? code}) => ReviewPage.backend(
  review: switch (code) {
    final code? => ReviewPage.reviewOf().withCode(ReviewPage.picker, code),
    null => ReviewPage.reviewOf(),
  },
  files: {
    (ReviewPage.id, ReviewPage.picker, CodeSide.head): ReviewPage.pickerInClass,
  },
)..sendsTexts = true;

/// The picker's language reading its class, PickerView, as holding its
/// lines 9 to 45.
const pickerScopes = ReviewFileCode(headSymbols: ReviewPage.pickerScopes);

/// The fold above the picker's first change.
Finder get theFirstFold => foldAt(CodeFoldAt.above);

/// How many of the buttons of the fold [fold] finds are drawn at all.
int buttonsDrawn(WidgetTester tester, Finder fold) => [
  for (var at = 0; at < foldButtonsIn(fold).evaluate().length; at++)
    drawnOpacityOf(tester, foldButtonsIn(fold).at(at)),
].where((opacity) => opacity > 0).length;

/// How many of the buttons of the fold [fold] finds are drawn whole.
int buttonsWhole(WidgetTester tester, Finder fold) => [
  for (var at = 0; at < foldButtonsIn(fold).evaluate().length; at++)
    drawnOpacityOf(tester, foldButtonsIn(fold).at(at)),
].where((opacity) => opacity == 1).length;

/// What each button of the fold [fold] finds says, as screen readers find
/// it: "20 lines, down", "All 26 lines".
String buttonsSay(WidgetTester tester, Finder fold) => [
  for (final element in foldButtonsIn(fold).evaluate())
    (element.widget as Semantics).properties.label!,
].join(' / ');

/// The button of the fold [fold] finds that screen readers find as
/// [label].
Finder buttonSaying(Finder fold, String label) => find.descendant(
  of: fold,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        (widget.properties.button ?? false) &&
        widget.properties.label == label,
  ),
);

/// The theme's colours, as the review's code is drawn in.
Palette paletteIn(WidgetTester tester) =>
    Palette.of(tester.element(reviewCode));

/// The picker's line 12, whose watch its language says something of, and
/// its line 44, which neither change changes.
const line12 = '    final picked = ref.watch(pickedProvider);';
const line44 = '    _keep(model);';

void main() {
  setUpAll(startCodeThread);

  group(
    "Given the review given a full-HD window, the picker shown, its class opening on its line 9, class PickerView extends ConsumerWidget {, which its language reads as holding its lines 9 to 45, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerInClass(code: pickerScopes));

      testWidgets(
        'when the review opens, '
        'then the fold between its changes shows its chevron and reads as the line that opens the class, with none of its buttons drawn.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(
            (
              chevron: foldChevronIn(theFold).evaluate().length,
              reads: foldReadsAs(tester, theFold),
              drawn: buttonsDrawn(tester, theFold),
            ),
            (chevron: 1, reads: ReviewPage.pickerClassLine, drawn: 0),
          );
        },
      );

      testWidgets(
        'when the review opens, '
        "then the line the fold between its changes reads as starts where its lines' text does, in the fourth ink.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          final reads = find.descendant(
            of: theFold,
            matching: find.text(ReviewPage.pickerClassLine),
          );
          final apart =
              tester.getTopLeft(reads).dx -
              tester.getTopLeft(codeTextOf(ReviewPage.pickerInClass[9])).dx;
          expect(
            (
              aligned: apart.abs() < 0.01,
              ink: tester.widget<Text>(reads).style?.color,
            ),
            (aligned: true, ink: paletteIn(tester).ink4),
          );
        },
      );

      testWidgets(
        'when the review opens, '
        'then the fold above its first change, whose 9 lines no symbol holds whole, reads as how many lines it folds.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(foldReadsAs(tester, theFirstFold), '9 lines');
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes and its buttons settle, '
        'then they show whole, 20 lines down, 20 lines up and All 26 lines.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);

          expect(
            (
              say: buttonsSay(tester, theFold),
              whole: buttonsWhole(tester, theFold),
            ),
            (say: '20 lines, down / 20 lines, up / All 26 lines', whole: 3),
          );
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes and its buttons settle, '
        'then they stand at its right end, past the middle of its row and inside it.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);

          final row = tester.getRect(theFold);
          final buttons = [
            for (var at = 0; at < 3; at++)
              tester.getRect(foldButtonsIn(theFold).at(at)),
          ];
          expect(
            (
              pastMiddle: buttons.every((rect) => rect.left > row.center.dx),
              inside: buttons.every((rect) => rect.right <= row.right),
            ),
            (pastMiddle: true, inside: true),
          );
        },
      );

      testWidgets('when the pointer comes onto the fold between its changes, '
          'then its buttons fade in, a step each frame, from none to whole.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(theFold));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => drawnOpacityOf(tester, foldButtonsIn(theFold).first),
        );

        expect(seen, stepsEachFrameTo(1));
      });

      testWidgets(
        'when reduced motion is on and the pointer comes onto the fold between its changes, '
        'then the next frame draws its buttons whole.',
        (tester) async {
          setReducedMotion(tester);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await tester.pump();

          expect(buttonsWhole(tester, theFold), 3);
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes, its buttons settle, and it leaves the fold, '
        'then its buttons fade back until none is drawn.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await letPageSettle(tester);

          expect(buttonsDrawn(tester, theFold), 0);
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes and clicks its 20 lines down, '
        'then lines 15 to 34 stand under line 14.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);
          await mouse.moveTo(
            tester.getCenter(buttonSaying(theFold, '20 lines, down')),
          );
          await mouse.down(
            tester.getCenter(buttonSaying(theFold, '20 lines, down')),
          );
          await mouse.up();
          await letPageSettle(tester);

          expect(shownFrom(tester, '14   }', 21), [
            '14   }',
            ...linesOf(ReviewPage.pickerInClass, 15, 34),
          ]);
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes and clicks its 20 lines up, '
        'then lines 21 to 40 stand over line 41.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);
          await mouse.moveTo(
            tester.getCenter(buttonSaying(theFold, '20 lines, up')),
          );
          await mouse.down(
            tester.getCenter(buttonSaying(theFold, '20 lines, up')),
          );
          await mouse.up();
          await letPageSettle(tester);

          final shown = codeShown(tester);
          final at = shown.indexOf('41   void pick(Model model) {');
          expect(shown.sublist(at - 20, at + 1), [
            ...linesOf(ReviewPage.pickerInClass, 21, 40),
            '41   void pick(Model model) {',
          ]);
        },
      );

      testWidgets(
        'when the pointer comes onto the fold between its changes and clicks its All 26 lines, '
        'then lines 15 to 40 stand between lines 14 and 41, with no fold left between them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFold));
          await letPageSettle(tester);
          await mouse.moveTo(
            tester.getCenter(buttonSaying(theFold, 'All 26 lines')),
          );
          await mouse.down(
            tester.getCenter(buttonSaying(theFold, 'All 26 lines')),
          );
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (
              lines: shownFrom(tester, '14   }', 28).join('\n'),
              fold: theFold.evaluate().length,
            ),
            (
              lines: [
                '14   }',
                ...linesOf(ReviewPage.pickerInClass, 15, 40),
                '41   void pick(Model model) {',
              ].join('\n'),
              fold: 0,
            ),
          );
        },
      );

      testWidgets(
        "when the chevron of the fold between its changes is clicked, "
        'then lines 15 to 40 stand between lines 14 and 41, with no fold left between them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(foldChevronIn(theFold)));
          await mouse.down(tester.getCenter(foldChevronIn(theFold)));
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (
              lines: shownFrom(tester, '14   }', 28).join('\n'),
              fold: theFold.evaluate().length,
            ),
            (
              lines: [
                '14   }',
                ...linesOf(ReviewPage.pickerInClass, 15, 40),
                '41   void pick(Model model) {',
              ].join('\n'),
              fold: 0,
            ),
          );
        },
      );

      testWidgets(
        'when the pointer comes onto the fold above its first change, of 9 lines, and its button settles, '
        'then it shows one button, 9 lines up.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(theFirstFold));
          await letPageSettle(tester);

          expect(
            (
              say: buttonsSay(tester, theFirstFold),
              whole: buttonsWhole(tester, theFirstFold),
            ),
            (say: '9 lines, up', whole: 1),
          );
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its class opening on its line 9, class PickerView extends ConsumerWidget {, a server that gives its files' texts by their blobs, and its language's symbols not read yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerInClass());

      testWidgets(
        "when its language's symbols come, reading PickerView as holding its lines 9 to 45, "
        'then the fold between its changes, which read as how many lines it folds, reads as the line that opens the class.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final before = foldReadsAs(tester, theFold);

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, pickerScopes),
          );
          await letPageSettle(tester);

          expect(
            (before: before, after: foldReadsAs(tester, theFold)),
            (before: '26 lines', after: ReviewPage.pickerClassLine),
          );
        },
      );
    },
  );

  group(
    'Given the review given a full-HD window, the picker shown, its code read by its language, which says something of watch on line 12, and its line 44 calling _keep with model,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      testWidgets(
        'when the pointer comes onto _keep on line 44, '
        'then the next frame draws _keep underlined in its own colour, on a ground of its own.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(wordIn(tester, codeTextOf(line44), '_keep'));
          await tester.pump();

          final style = wordStyleOf(tester, codeTextOf(line44), '_keep');
          final own = codeColorOf(CodeKind.method, paletteIn(tester));
          expect(
            (
              decoration: style.decoration,
              ink: style.color,
              underline: style.decorationColor,
              ground: style.backgroundColor != null,
            ),
            (
              decoration: TextDecoration.underline,
              ink: own,
              underline: own,
              ground: true,
            ),
          );
        },
      );

      testWidgets(
        'when the pointer comes onto _keep on line 44, '
        'then model beside it on its line is neither underlined nor on a ground.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(wordIn(tester, codeTextOf(line44), '_keep'));
          await tester.pump();

          final model = wordStyleOf(tester, codeTextOf(line44), 'model');
          expect(
            (
              underlined:
                  model.decoration?.contains(TextDecoration.underline) ?? false,
              ground: model.backgroundColor,
            ),
            (underlined: false, ground: null),
          );
        },
      );

      testWidgets('when the pointer comes onto watch on line 12, '
          "then in the frame watch is underlined, its card hasn't opened.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(wordIn(tester, codeTextOf(line12), 'watch'));
        await tester.pump();

        expect(
          (
            underlined: wordStyleOf(
              tester,
              codeTextOf(line12),
              'watch',
            ).decoration,
            card: theHover.evaluate().length,
          ),
          (underlined: TextDecoration.underline, card: 0),
        );
      });

      testWidgets(
        'when the pointer comes onto _keep on line 44 and leaves the code, '
        'then _keep is underlined no more.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(wordIn(tester, codeTextOf(line44), '_keep'));
          await tester.pump();

          await mouse.moveTo(Offset.zero);
          await tester.pump();

          final keep = wordStyleOf(tester, codeTextOf(line44), '_keep');
          expect(
            keep.decoration?.contains(TextDecoration.underline) ?? false,
            isFalse,
          );
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its code read by its language, its line 44 calling _keep with model, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        )..sendsTexts = true,
      );

      testWidgets(
        'when Whole file is clicked and the pointer comes onto _keep on line 44, '
        'then the next frame draws _keep underlined in its own colour, on a ground of its own.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(wordIn(tester, codeTextOf(line44), '_keep'));
          await tester.pump();

          final style = wordStyleOf(tester, codeTextOf(line44), '_keep');
          final own = codeColorOf(CodeKind.method, paletteIn(tester));
          expect(
            (
              decoration: style.decoration,
              ink: style.color,
              underline: style.decorationColor,
              ground: style.backgroundColor != null,
            ),
            (
              decoration: TextDecoration.underline,
              ink: own,
              underline: own,
              ground: true,
            ),
          );
        },
      );
    },
  );

  group('Given the review on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when the picker opens, '
      'then the fold between its changes shows its buttons whole, 20 more down, 20 more up and All 26 lines, with no pointer on it.',
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'picker.dart');

        final fold = inPhoneCode(
          find.byWidgetPredicate(
            (widget) =>
                widget is ReviewFoldRow &&
                widget.fold is CodeFold &&
                (widget.fold as CodeFold).at == CodeFoldAt.between,
          ),
        );
        expect(
          (say: buttonsSay(tester, fold), whole: buttonsWhole(tester, fold)),
          (say: '20 more, down / 20 more, up / All 26 lines', whole: 3),
        );
      },
    );
  });
}
