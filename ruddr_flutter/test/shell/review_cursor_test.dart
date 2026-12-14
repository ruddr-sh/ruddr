import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodePart, CodeSymbol;
import 'package:ruddr_flutter/src/shell/code_path.dart' show CodePathBar;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/builds.dart';
import '../support/code_cursor.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart' show settle;
import '../support/nested_code.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// The review's code at an editor's ease (A152; review.md, *Round 4*): the
// path bar names the folders, the file and the symbols around the cursor,
// each segment opening its siblings; the scopes around the code's top line
// stay over it, up to three; a cursor that reads, moved by the keys, Shift
// selecting and Ctrl C copying; the places of its symbol boxed, its writes
// darker; and the brackets in their depths' colours, the pair around the
// cursor boxed, its block's guide in their colour, joined to its opening
// bracket by a line under its opening line, and every other guide gray
// (L301).

/// The review given the window, the nested picker picked, its code shown
/// and its text read.
Future<void> showNested(WidgetTester tester, FakeBackend backend) =>
    showChanged(tester, backend, 'picker.dart');

/// The review on [backend] given the window, its file [name] picked, its
/// code shown and its text read.
Future<void> showChanged(
  WidgetTester tester,
  FakeBackend backend,
  String name,
) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text(name)));
  await letPageSettle(tester);
}

/// The theme's colours, as the review's code is drawn in.
Palette paletteOf(WidgetTester tester) =>
    Palette.of(tester.element(reviewCode));

/// What the menu open lists: each item's label, and whether it's checked.
List<({String label, bool chosen})> menuListed(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    (label: item.label, chosen: item.chosen),
];

void main() {
  group('Given the nested picker shown in the review,', () {
    testWidgets(
      "when a click puts the cursor in note's body, "
      'then the path bar reads its folders, its file, then Picker, pick, keep and note.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        await clickWord(tester, reviewCode, NestedCode.noteLine(6), 'noted');

        expect(pathBarIn(tester), [
          'lib',
          'src',
          'nested',
          'picker.dart',
          'Picker',
          'pick',
          'keep',
          'note',
        ]);
      },
    );

    testWidgets("when pick's segment picks drop, "
        "then the cursor stands before drop's name.", (tester) async {
      await showNested(tester, NestedCode.reviewBackend());
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await tester.tap(pathSegment('pick'));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('drop'),
        ),
      );
      await letPageSettle(tester);

      expect(caretIn(tester, reviewCode), (
        line: NestedCode.line(72),
        offset: 7,
      ));
    });

    testWidgets("when the file's segment picks keeper.dart, "
        "then the path bar reads keeper.dart's path.", (tester) async {
      await showNested(tester, NestedCode.reviewBackend());

      await tester.tap(pathSegment('picker.dart'));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('keeper.dart'),
        ),
      );
      await letPageSettle(tester);

      expect(pathBarIn(tester), ['lib', 'src', 'nested', 'keeper.dart']);
    });

    testWidgets(
      "when nested's segment opens and its menu opens nested, "
      'then the menu lists keeper.dart and picker.dart, picker.dart checked.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        await tester.tap(pathSegment('nested'));
        await letPageSettle(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(MenuPanel),
            matching: find.text('nested'),
          ),
        );
        await letPageSettle(tester);

        expect(menuListed(tester), [
          (label: 'keeper.dart', chosen: false),
          (label: 'picker.dart', chosen: true),
        ]);
      },
    );

    testWidgets('when the code shows at its top, '
        'then no scope is kept over it.', (tester) async {
      await showNested(tester, NestedCode.reviewBackend());

      expect(keptIn(tester), isEmpty);
    });

    testWidgets(
      "when the code scrolls into note's body, "
      'then pick, keep and note are kept over it, the class past the three left out.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        await scrollNotches(tester, tester.getCenter(reviewCode), 15);

        expect(keptIn(tester), [
          NestedCode.line(2),
          NestedCode.line(4),
          NestedCode.line(5),
        ]);
      },
    );

    testWidgets(
      "when the code scrolls into note's body and back up to its top, "
      'then the path bar reads Picker, pick, keep and note in the body, and Picker alone back at the top.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        await scrollNotches(tester, tester.getCenter(reviewCode), 15);
        final inBody = pathBarIn(tester).join(' › ');
        await scrollNotches(tester, tester.getCenter(reviewCode), 15, up: true);
        final atTop = pathBarIn(tester).join(' › ');

        expect(
          (inBody: inBody, atTop: atTop),
          (
            inBody:
                'lib › src › nested › picker.dart › Picker › pick › keep › note',
            atTop: 'lib › src › nested › picker.dart › Picker',
          ),
        );
      },
    );

    testWidgets(
      'when the code scrolls into note\'s body and keep, kept over it, is clicked, '
      "then the cursor stands before keep's name.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await scrollNotches(tester, tester.getCenter(reviewCode), 15);

        await tester.tap(
          find.descendant(
            of: keptScopes,
            matching: lineTextReading(NestedCode.line(4)),
          ),
        );
        await letPageSettle(tester);

        expect(caretIn(tester, reviewCode), (
          line: NestedCode.line(4),
          offset: 9,
        ));
      },
    );

    testWidgets('when End and the right arrow move the cursor on from line 3, '
        "then it stands at line 4's start.", (tester) async {
      await showNested(tester, NestedCode.reviewBackend());
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await pressKeys(tester, [
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.arrowRight,
      ]);

      expect(caretIn(tester, reviewCode), (
        line: NestedCode.line(4),
        offset: 0,
      ));
    });

    testWidgets(
      "when the up arrow moves the cursor from line 2's model onto the shorter line 1 and the down arrow back, "
      'then it stands where the click put it.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(2), 'model');
        final clicked = caretIn(tester, reviewCode);

        await pressKeys(tester, [
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowDown,
        ]);

        expect(caretIn(tester, reviewCode), clicked);
      },
    );

    testWidgets('when Home is pressed, '
        "then the cursor stands before its line's first word.", (tester) async {
      await showNested(tester, NestedCode.reviewBackend());
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await pressKeys(tester, [LogicalKeyboardKey.home]);

      expect(caretIn(tester, reviewCode), (
        line: NestedCode.line(3),
        offset: 4,
      ));
    });

    testWidgets('when Home is pressed twice, '
        "then the cursor stands at its line's start.", (tester) async {
      await showNested(tester, NestedCode.reviewBackend());
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await pressKeys(tester, [
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.home,
      ]);

      expect(caretIn(tester, reviewCode), (
        line: NestedCode.line(3),
        offset: 0,
      ));
    });

    testWidgets(
      'when Page Down moves the cursor from line 3, '
      'then it stands on a line past those that showed, the code scrolled to show it.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');
        final showed = linesInSight(tester, reviewCode);

        await pressKeys(tester, [LogicalKeyboardKey.pageDown]);

        final caret = caretIn(tester, reviewCode)!.line;
        expect(
          (
            showed: showed.contains(caret),
            shows: linesInSight(tester, reviewCode).contains(caret),
          ),
          (showed: false, shows: true),
        );
      },
    );

    testWidgets(
      'when Shift and the right arrow select five characters from line 3\'s first word, '
      'then the selection holds final.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');
        await pressKeys(tester, [LogicalKeyboardKey.home]);

        await pressKeys(tester, [
          for (var at = 0; at < 5; at++) LogicalKeyboardKey.arrowRight,
        ], held: LogicalKeyboardKey.shiftLeft);

        expect(selectedIn(tester, reviewCode), 'final');
      },
    );

    testWidgets(
      'when Shift and the down arrow select on from line 3\'s first word, '
      "then the selection holds line 3's rest and line 4 up to the same column.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');
        await pressKeys(tester, [LogicalKeyboardKey.home]);

        await pressKeys(tester, [
          LogicalKeyboardKey.arrowDown,
        ], held: LogicalKeyboardKey.shiftLeft);

        expect(selectedIn(tester, reviewCode), 'final picked = model;\n    ');
      },
    );

    testWidgets("when a drag runs from keep's middle to each's on line 4, "
        'then the selection holds what stands between them.', (tester) async {
      await showNested(tester, NestedCode.reviewBackend());

      await dragWords(
        tester,
        reviewCode,
        text: NestedCode.line(4),
        word: 'keep',
        toText: NestedCode.line(4),
        toWord: 'each',
      );

      expect(selectedIn(tester, reviewCode), 'ep(Model ea');
    });

    testWidgets(
      "when a click on keep's middle and a Shift+click on each's run it on, "
      'then the selection holds what stands between them.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(4), 'keep');

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await clickWord(tester, reviewCode, NestedCode.line(4), 'each');
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await letPageSettle(tester);

        expect(selectedIn(tester, reviewCode), 'ep(Model ea');
      },
    );

    testWidgets('when Ctrl C is pressed with nothing selected, '
        "then the clipboard holds the cursor's line and its line break.", (
      tester,
    ) async {
      final clipboard = fakeClipboard(tester);
      await showNested(tester, NestedCode.reviewBackend());
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await pressKeys(tester, [
        LogicalKeyboardKey.keyC,
      ], held: LogicalKeyboardKey.controlLeft);

      expect(clipboard.text, '${NestedCode.line(3)}\n');
    });

    testWidgets(
      'when Ctrl C copies a selection from line 3\'s first word on to line 4, '
      'then the clipboard holds it, a line break between its lines.',
      (tester) async {
        final clipboard = fakeClipboard(tester);
        await showNested(tester, NestedCode.reviewBackend());
        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');
        await pressKeys(tester, [LogicalKeyboardKey.home]);
        await pressKeys(tester, [
          LogicalKeyboardKey.arrowDown,
        ], held: LogicalKeyboardKey.shiftLeft);

        await pressKeys(tester, [
          LogicalKeyboardKey.keyC,
        ], held: LogicalKeyboardKey.controlLeft);

        expect(clipboard.text, 'final picked = model;\n    ');
      },
    );

    testWidgets("when a click puts the cursor on model, line 3's parameter, "
        'then its two places are boxed, its declaration on line 2 darker.', (
      tester,
    ) async {
      await showNested(
        tester,
        NestedCode.reviewBackend(
          places: {NestedCode.modelInReview: NestedCode.modelPlaces},
        ),
      );
      final inks = paletteOf(tester).codeInks;

      await clickWord(tester, reviewCode, NestedCode.line(3), 'model');

      expect(placesIn(tester, reviewCode), [
        (place: '2:model', fill: painted(inks.placeWritten)),
        (place: '3:model', fill: painted(inks.place)),
      ]);
    });

    testWidgets(
      "when a third commit moves model's places as the cursor stands on it, "
      'then they are boxed where the new head has them.',
      (tester) async {
        final backend = NestedCode.reviewBackend(
          places: {NestedCode.modelInReview: NestedCode.modelPlaces},
        );
        await showNested(tester, backend);
        await clickWord(tester, reviewCode, NestedCode.line(3), 'model');
        final inks = paletteOf(tester).codeInks;

        backend.movePlaces(NestedCode.modelInReview, const [
          (line: 3, start: 19, length: 5, write: false),
        ]);
        backend.tellReview(NestedCode.reviewAtThird());
        await letPageSettle(tester);

        expect(placesIn(tester, reviewCode), [
          (place: '3:model', fill: painted(inks.place)),
        ]);
      },
    );

    testWidgets("when End moves the cursor off model to its line's end, "
        'then no place is boxed.', (tester) async {
      await showNested(
        tester,
        NestedCode.reviewBackend(
          places: {NestedCode.modelInReview: NestedCode.modelPlaces},
        ),
      );
      await clickWord(tester, reviewCode, NestedCode.line(3), 'model');

      await pressKeys(tester, [LogicalKeyboardKey.end]);

      expect(placesIn(tester, reviewCode), isEmpty);
    });

    testWidgets(
      'when its text is read, '
      "then its brackets take their depths' colours, the fourth deep the first's again.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final inks = paletteOf(tester).codeInks;

        expect(
          [
            colourOf(tester, codeTextOf(NestedCode.line(1)), '{'),
            colourOf(tester, codeTextOf(NestedCode.line(2)), '('),
            colourOf(tester, codeTextOf(NestedCode.line(4)), '{'),
            colourOf(tester, codeTextOf(NestedCode.line(5)), '('),
          ],
          [
            inks.bracketAt(0),
            inks.bracketAt(1),
            inks.bracketAt(2),
            inks.bracketAt(0),
          ],
        );
      },
    );

    testWidgets('when its text is read, '
        "then a bracket in a string keeps the string's colour.", (
      tester,
    ) async {
      await showNested(tester, NestedCode.reviewBackend());

      final line = codeTextOf(NestedCode.noteLine(6));
      expect(colourOf(tester, line, '(6)'), colourOf(tester, line, 'noted'));
    });

    testWidgets("when a click puts the cursor in pick's parameters, "
        "then their two brackets are boxed in their depth's colour.", (
      tester,
    ) async {
      await showNested(tester, NestedCode.reviewBackend());
      final inks = paletteOf(tester).codeInks;

      await clickWord(tester, reviewCode, NestedCode.line(2), 'Model');

      expect(
        [
          for (final box in boxesOn(tester, reviewCode, NestedCode.line(2)))
            (words: box.words, edge: box.edge),
        ],
        [
          (words: '(', edge: painted(inks.bracketAt(1))),
          (words: ')', edge: painted(inks.bracketAt(1))),
        ],
      );
    });

    testWidgets(
      "when a click puts the cursor in note's body, in the light theme, "
      "then note's guide takes its brackets' colour and the guides of the blocks around it Light+'s gray.",
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showNested(tester, NestedCode.reviewBackend());

        await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

        expect(
          [
            for (final guide in guidesOn(
              tester,
              reviewCode,
              NestedCode.noteLine(10),
            ))
              (column: guide.column, colour: painted(guide.colour)),
          ],
          [
            (column: 0, colour: painted(CodeInks.light.guide)),
            (column: 2, colour: painted(CodeInks.light.guide)),
            (column: 4, colour: painted(CodeInks.light.guide)),
            (column: 6, colour: painted(CodeInks.light.bracketAt(3))),
          ],
        );
      },
    );

    testWidgets(
      "when a click puts the cursor in note's body, in the dark theme, "
      "then note's guide takes its brackets' colour and the guides of the blocks around it Dark+'s gray.",
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showNested(tester, NestedCode.reviewBackend());

        await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

        expect(
          [
            for (final guide in guidesOn(
              tester,
              reviewCode,
              NestedCode.noteLine(10),
            ))
              (column: guide.column, colour: painted(guide.colour)),
          ],
          [
            (column: 0, colour: painted(CodeInks.dark.guide)),
            (column: 2, colour: painted(CodeInks.dark.guide)),
            (column: 4, colour: painted(CodeInks.dark.guide)),
            (column: 6, colour: painted(CodeInks.dark.bracketAt(3))),
          ],
        );
      },
    );

    testWidgets(
      "when a click puts the cursor on Picker's name, before every block's bracket, "
      "then every guide down note's body is gray, and no line joins one to its bracket.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final gray = painted(paletteOf(tester).codeInks.guide);

        await clickWord(tester, reviewCode, NestedCode.line(1), 'Picker');

        expect(
          [
            for (final guide in guidesOn(
              tester,
              reviewCode,
              NestedCode.noteLine(10),
            ))
              painted(guide.colour),
            ...linesJoinedIn(tester, reviewCode),
          ],
          [gray, gray, gray, gray],
        );
      },
    );

    testWidgets(
      'when nothing has put the cursor in it, '
      "then every guide down note's body is gray, and no line joins one to its bracket.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final gray = painted(paletteOf(tester).codeInks.guide);

        expect(
          [
            for (final guide in guidesOn(
              tester,
              reviewCode,
              NestedCode.noteLine(10),
            ))
              painted(guide.colour),
            ...linesJoinedIn(tester, reviewCode),
          ],
          [gray, gray, gray, gray],
        );
      },
    );

    testWidgets(
      "when a click puts the cursor in note's body, "
      "then note's opening line alone joins its guide to its opening brace, in its brackets' colour.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final inks = paletteOf(tester).codeInks;

        await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

        final joins = joinOn(tester, reviewCode, NestedCode.line(5));
        expect(
          [
            ...linesJoinedIn(tester, reviewCode),
            (
              column: joins?.column,
              bracket: joins?.bracket,
              colour: joins == null ? null : painted(joins.colour),
            ),
          ],
          [
            NestedCode.line(5),
            (
              column: 6,
              bracket: NestedCode.line(5).indexOf('{'),
              colour: painted(inks.bracketAt(3)),
            ),
          ],
        );
      },
    );

    testWidgets(
      "when a click puts the cursor in note's body, "
      "then the line under note's opening line runs at its foot from the top of note's guide below it to its brace's left edge.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final colour = painted(paletteOf(tester).codeInks.bracketAt(3));

        await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

        final join = rectsPaintedOn(
          tester,
          reviewCode,
          NestedCode.line(5),
        ).where((each) => each.rect.width > each.rect.height).single.rect;
        final guide = rectsPaintedOn(
          tester,
          reviewCode,
          NestedCode.noteLine(6),
        ).where((each) => each.colour == colour).single.rect;
        final brace = characterIn(
          tester,
          reviewCode,
          NestedCode.line(5),
          NestedCode.line(5).indexOf('{'),
        );
        expect(
          [join.left, join.right, join.bottom],
          [
            moreOrLessEquals(guide.left),
            moreOrLessEquals(brace.left),
            moreOrLessEquals(guide.top),
          ],
        );
      },
    );

    testWidgets(
      "when a click puts the cursor in note's body, then one in pick's body before it, "
      "then pick's guide takes its brackets' colour, note's gone gray, and pick's opening line alone joins it to its brace.",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());
        final inks = paletteOf(tester).codeInks;
        await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

        expect(
          [
            for (final guide in guidesOn(
              tester,
              reviewCode,
              NestedCode.noteLine(10),
            ))
              (column: guide.column, colour: painted(guide.colour)),
            ...linesJoinedIn(tester, reviewCode),
          ],
          [
            (column: 0, colour: painted(inks.guide)),
            (column: 2, colour: painted(inks.bracketAt(1))),
            (column: 4, colour: painted(inks.guide)),
            (column: 6, colour: painted(inks.guide)),
            NestedCode.line(2),
          ],
        );
      },
    );
  });

  testWidgets(
    'Given a block added in the review whose opening line wraps, its brace on its last row, '
    'when a click puts the cursor in its body, '
    "then the line joining its guide to its brace stands at the foot of the brace's row, from the top of its guide below.",
    (tester) async {
      final opening = 'void start(${List.filled(60, 'word').join(', ')}) {';
      final lines = [opening, '  body();', '}'];
      await showChanged(
        tester,
        oneChangeBackend(
          path: 'lib/block.dart',
          lines: lines,
          first: 1,
          last: 3,
        ),
        'block.dart',
      );
      final colour = painted(paletteOf(tester).codeInks.bracketAt(0));

      await clickWord(tester, reviewCode, lines[1], 'body');

      final join = rectsPaintedOn(
        tester,
        reviewCode,
        opening,
      ).where((each) => each.rect.width > each.rect.height).single.rect;
      final guide = rectsPaintedOn(
        tester,
        reviewCode,
        lines[1],
      ).where((each) => each.colour == colour).single.rect;
      final brace = characterIn(
        tester,
        reviewCode,
        opening,
        opening.indexOf('{'),
      );
      expect(
        [
          join.top >= characterIn(tester, reviewCode, opening, 0).bottom,
          join.left,
          join.right,
          join.bottom,
        ],
        [
          isTrue,
          moreOrLessEquals(guide.left),
          moreOrLessEquals(brace.left),
          moreOrLessEquals(guide.top),
        ],
      );
    },
  );

  testWidgets(
    'Given the nested picker shown in the review, its server lacking places, '
    'when a click puts the cursor on model, '
    'then no places are asked of it.',
    (tester) async {
      final backend = NestedCode.reviewBackend(
        review: NestedCode.review(lacks: {CodePart.places}),
        places: {NestedCode.modelInReview: NestedCode.modelPlaces},
      );
      await showNested(tester, backend);

      await clickWord(tester, reviewCode, NestedCode.line(3), 'model');

      expect(backend.reviewPlacesAsked, isEmpty);
    },
  );

  testWidgets('Given a text file of no grammar changed in the review, '
      'when the review shows it, '
      'then its line reads as written.', (tester) async {
    final backend = oneChangeBackend(
      path: 'notes.txt',
      lines: ['The reader is ready.'],
      first: 1,
      last: 1,
    );

    await showChanged(tester, backend, 'notes.txt');

    expect(linesInSight(tester, reviewCode), {'The reader is ready.'});
  });

  group(
    "Given a function declared above its file's one change, its body's lines 2 to 60, shown in the review,",
    () {
      const declaration = 'void outer() {';
      final lines = [
        declaration,
        for (var n = 2; n <= 60; n++) '  print($n);',
        '}',
      ];
      FakeBackend backend() => oneChangeBackend(
        path: 'lib/outer.dart',
        lines: lines,
        first: 2,
        last: 60,
        symbols: const [
          CodeSymbol(
            name: 'outer',
            kind: 12,
            line: 1,
            endLine: 61,
            end: 1,
            nameLine: 1,
            nameStart: 5,
            nameLength: 5,
          ),
        ],
      );

      testWidgets('when the review shows it from its top, '
          'then no scope is kept over its first line.', (tester) async {
        await showChanged(tester, backend(), 'outer.dart');

        expect(keptIn(tester), isEmpty);
      });

      testWidgets(
        "when the path bar's outer picks it with the cursor on line 10, "
        "then the line folded above the change opens, the caret on outer's name in it, in sight (review.md, *Round 5*: every run of lines folds and opens the same way).",
        (tester) async {
          await showChanged(tester, backend(), 'outer.dart');
          await clickWord(tester, reviewCode, '  print(10);', 'print');

          await tester.tap(pathSegment('outer'));
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.text('outer'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              caret: caretIn(tester, reviewCode),
              sight: linesInSight(tester, reviewCode).contains(declaration),
            ),
            (caret: (line: declaration, offset: 5), sight: true),
          );
        },
      );

      testWidgets(
        'when the code scrolls five notches into its body, '
        "then its declaration stands kept over the code, and the path bar reads outer still, built for none of the lines that passed.",
        (tester) async {
          await showChanged(tester, backend(), 'outer.dart');

          final builds = await buildsOf<CodePathBar>(
            () => scrollNotches(tester, tester.getCenter(reviewCode), 5),
          );

          expect(
            (
              kept: keptIn(tester).join(),
              bar: pathBarIn(tester).join(' › '),
              builds: builds,
            ),
            (kept: declaration, bar: 'lib › outer.dart › outer', builds: 0),
          );
        },
      );

      testWidgets(
        'when the code scrolls into its body and a click goes to it, kept over it, '
        'then the line folded above the change opens, in sight (review.md, *Round 5*: every run of lines folds and opens the same way).',
        (tester) async {
          await showChanged(tester, backend(), 'outer.dart');
          await scrollNotches(tester, tester.getCenter(reviewCode), 5);

          await tester.tap(
            find.descendant(
              of: keptScopes,
              matching: lineTextReading(declaration),
            ),
          );
          // The fold grows open, then the code goes up to its line.
          await settle(tester);

          expect(linesInSight(tester, reviewCode), contains(declaration));
        },
      );
    },
  );

  testWidgets('Given a line added in the review starting with an emoji, '
      'when Shift and the right arrow select its first character and Ctrl C copies it, '
      'then the clipboard holds the emoji whole.', (tester) async {
    const line = '😀 is an emoji';
    final clipboard = fakeClipboard(tester);
    await showChanged(
      tester,
      oneChangeBackend(
        path: 'lib/smile.dart',
        lines: [line],
        first: 1,
        last: 1,
      ),
      'smile.dart',
    );
    await clickWord(tester, reviewCode, line, 'emoji');
    await pressKeys(tester, [LogicalKeyboardKey.home]);
    await pressKeys(tester, [
      LogicalKeyboardKey.arrowRight,
    ], held: LogicalKeyboardKey.shiftLeft);

    await pressKeys(tester, [
      LogicalKeyboardKey.keyC,
    ], held: LogicalKeyboardKey.controlLeft);

    expect(clipboard.text, '😀');
  });

  testWidgets('Given two functions declared on one line added in the review, '
      "when a click puts the cursor on the first's name, "
      'then the path bar names the first.', (tester) async {
    const line = 'void left() {} void right() {}';
    await showChanged(
      tester,
      oneChangeBackend(
        path: 'lib/pair.dart',
        lines: [line],
        first: 1,
        last: 1,
        symbols: const [
          CodeSymbol(
            name: 'left',
            kind: 12,
            line: 1,
            endLine: 1,
            end: 14,
            nameLine: 1,
            nameStart: 5,
            nameLength: 4,
          ),
          CodeSymbol(
            name: 'right',
            kind: 12,
            line: 1,
            start: 15,
            endLine: 1,
            end: 30,
            nameLine: 1,
            nameStart: 20,
            nameLength: 5,
          ),
        ],
      ),
      'pair.dart',
    );

    await clickWord(tester, reviewCode, line, 'left');

    expect(pathBarIn(tester), ['lib', 'pair.dart', 'left']);
  });

  testWidgets(
    'Given a paragraph added in the review wrapping into three rows, the cursor clicked on its word decision, '
    'when ↓ is pressed, '
    "then the caret stands on the paragraph's second row, in the column it was clicked in (L390).",
    (tester) async {
      final paragraph =
          "A decision opens from its chat's card, "
          "${List.filled(7, 'and its row in Needs you reads it too,').join(' ')} "
          'at last.';
      await showChanged(
        tester,
        oneChangeBackend(
          path: 'docs/notes.md',
          lines: ['# Decisions', '', paragraph, '', 'The end.'],
          first: 1,
          last: 5,
        ),
        'notes.md',
      );
      await clickWord(tester, reviewCode, paragraph, 'decision');
      final clicked = caretBoxIn(tester, reviewCode);

      await pressKeys(tester, [LogicalKeyboardKey.arrowDown]);

      final caret = caretBoxIn(tester, reviewCode);
      expect(caretIn(tester, reviewCode)!.line, paragraph);
      expect(
        caret.top,
        moreOrLessEquals(rowTopsOf(tester, reviewCode, paragraph)[1]),
      );
      expect((caret.left - clicked.left).abs(), lessThan(clicked.width));
    },
  );

  group(
    'Given a line added in the review too long for the code, unwrapped,',
    () {
      final line = 'start ${List.filled(300, 'word').join(' ')}';
      FakeBackend backend() => oneChangeBackend(
        path: 'lib/long.dart',
        lines: [line],
        first: 1,
        last: 1,
      );

      /// The code's lines unwrapped by Alt+Z, as they wrap at the start, the
      /// cursor on [line]'s first word.
      Future<void> showUnwrapped(WidgetTester tester) async {
        await showChanged(tester, backend(), 'long.dart');
        await clickWord(tester, reviewCode, line, 'start');
        await pressKeys(tester, [
          LogicalKeyboardKey.keyZ,
        ], held: LogicalKeyboardKey.altLeft);
      }

      testWidgets('when End moves the cursor to its end, '
          'then the code scrolls across to it.', (tester) async {
        await showUnwrapped(tester);

        await pressKeys(tester, [LogicalKeyboardKey.end]);

        expect(codeAcrossIn(tester, reviewCode)!.offset, greaterThan(0));
      });

      testWidgets('when End moves the cursor to its end and Home back, '
          'then the code scrolls back to its start from where End took it.', (
        tester,
      ) async {
        await showUnwrapped(tester);

        await pressKeys(tester, [LogicalKeyboardKey.end]);
        final byEnd = codeAcrossIn(tester, reviewCode)!.offset;
        await pressKeys(tester, [LogicalKeyboardKey.home]);

        expect(
          (
            scrolledByEnd: byEnd > 0,
            offset: codeAcrossIn(tester, reviewCode)!.offset,
          ),
          (scrolledByEnd: true, offset: 0),
        );
      });
    },
  );

  testWidgets(
    'Given a line added in the review taller than the code as it wraps, '
    'when the right arrow moves the cursor on along its first row, '
    'then that row stays in sight.',
    (tester) async {
      final line = 'start ${List.filled(1800, 'word').join(' ')}';
      await showChanged(
        tester,
        oneChangeBackend(
          path: 'lib/tall.dart',
          lines: [line],
          first: 1,
          last: 1,
        ),
        'tall.dart',
      );
      await clickWord(tester, reviewCode, line, 'start');

      await pressKeys(tester, [LogicalKeyboardKey.arrowRight]);

      expect(
        tester
            .getRect(reviewCode)
            .contains(
              wordIn(tester, inReviewCode(lineTextReading(line)), 'start'),
            ),
        isTrue,
      );
    },
  );

  testWidgets("Given the picker's first change shown in the review, "
      'when Ctrl C copies a selection from its removed line into the line added under it, '
      'then the clipboard holds both, as shown.', (tester) async {
    final clipboard = fakeClipboard(tester);
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);
    await tester.tap(inReviewList(find.text('picker.dart')));
    await letPageSettle(tester);
    await clickWord(
      tester,
      reviewCode,
      '    return ModelList(models);',
      'ModelList',
    );
    await pressKeys(tester, [LogicalKeyboardKey.home]);
    await pressKeys(tester, [
      LogicalKeyboardKey.arrowDown,
    ], held: LogicalKeyboardKey.shiftLeft);

    await pressKeys(tester, [
      LogicalKeyboardKey.keyC,
    ], held: LogicalKeyboardKey.controlLeft);

    expect(clipboard.text, 'return ModelList(models);\n    ');
  });

  testWidgets(
    'Given the review on all changes, '
    "when the down arrow moves the cursor on from the nested picker's last line, "
    "then it stands on keeper.dart's first, past its file's head.",
    (tester) async {
      await startWithReview(tester, NestedCode.reviewBackend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);
      await clickWord(tester, reviewCode, NestedCode.line(1), 'Picker');
      await pressKeys(tester, [
        for (var page = 0; page < 6; page++) LogicalKeyboardKey.pageDown,
      ]);

      await pressKeys(tester, [LogicalKeyboardKey.arrowDown]);

      expect(caretIn(tester, reviewCode)?.line, NestedCode.keeper.single);
    },
  );

  testWidgets('Given the nested picker on the phone, '
      'when its text is read, '
      "then its brackets take their depths' colours.", (tester) async {
    await openReviewOnPhone(tester, NestedCode.reviewBackend());

    await openOnPhone(tester, 'picker.dart');

    final inks = Palette.of(tester.element(phoneCode)).codeInks;
    expect(
      [
        colourOf(tester, phoneText(NestedCode.line(1)), '{'),
        colourOf(tester, phoneText(NestedCode.line(2)), '('),
        colourOf(tester, phoneText(NestedCode.line(4)), '{'),
      ],
      [inks.bracketAt(0), inks.bracketAt(1), inks.bracketAt(2)],
    );
  });
}
