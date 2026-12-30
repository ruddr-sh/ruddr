import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show
        CodeSide,
        CodeSymbol,
        ReviewChange,
        ReviewFile,
        ReviewFileCode,
        ReviewFileStatus,
        ReviewLine,
        ReviewLineKind;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewHeadRow, ReviewLineRow;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/theme/highlight.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/builds.dart';
import '../support/code_cursor.dart' show caretIn, pathBarIn;
import '../support/captures.dart' show desktopDrawing;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show reviewCommitOf;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_fold_test.dart' show allOfTheFold;

// A review's code takes its language (A102; review.md, *An abstract LSP*):
// its tokens drawn at both ends in the theme's colours as they come, no line
// moving; each change's symbol in the rows that already stand; Ctrl+click on
// a name, or F12 on the one the pointer rests on, opening its definition's
// peek under the line, which Close and Esc put away; and resting on a name
// showing what its language says of it.

/// The picker's lines as its tests read them.
const line10 = '  Widget build(BuildContext context, WidgetRef ref) {';
const line12 = '    final picked = ref.watch(pickedProvider);';
const removedLine = '    return ModelList(models);';
const line42 = '    if (model == state) return;';
const line43 = '    state = model;';

/// The review given the window, the picker picked, its code shown.
Future<void> openPicker(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('picker.dart')));
  await letPageSettle(tester);
}

/// Whether the review's code shows its line reading [text] in sight.
bool seesLine(WidgetTester tester, String text) =>
    codeLine(text).evaluate().isNotEmpty &&
    tester.getRect(reviewCode).contains(tester.getCenter(codeLine(text)));

/// Where model, on line 42, and watch, on line 12, stand, as the picker's
/// language is asked of them.
const modelAt = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 42,
  start: 8,
);
const watchAt = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 12,
  start: 23,
);

/// Where ModelList stands on the line the first change takes out, line 12
/// at the base, as the picker's language is asked of it.
const modelListAt = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.base,
  line: 12,
  start: 11,
);

/// The theme's colours, as the review's code is drawn in.
Palette paletteOf(WidgetTester tester) =>
    Palette.of(tester.element(reviewCode));

void main() {
  readsSemantics();

  setUpAll(startCodeThread);

  group(
    "Given the review given the window, the picker picked, its code not read yet by its language,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when it opens, "
        "then the review tells the backend the picker is shown, for its language's code to be read (S161).",
        (tester) async {
          await openPicker(tester, backend);

          expect(
            backend.reviewFilesShown,
            contains('${ReviewPage.id.value} ${ReviewPage.picker}'),
          );
        },
      );

      testWidgets(
        "when it opens, "
        "then line 12 draws its keyword in the keywords' colour already, as Dart's grammar reads it.",
        (tester) async {
          await openPicker(tester, backend);

          expect(
            colourOf(tester, codeTextOf(line12), 'final'),
            codeColorOf(CodeKind.keyword, paletteOf(tester)),
          );
        },
      );

      testWidgets(
        "when its language's code comes, "
        "then line 12 draws its variable picked in the variables' colour at the head, and the removed line 12 its variable models at the base, which Dart's grammar leaves in code's own ink.",
        (tester) async {
          await openPicker(tester, backend);

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);

          final palette = paletteOf(tester);
          expect(
            (
              head: colourOf(tester, codeTextOf(line12), 'picked'),
              base: colourOf(tester, codeTextOf(removedLine), 'models'),
            ),
            (
              head: codeColorOf(CodeKind.variable, palette),
              base: codeColorOf(CodeKind.variable, palette),
            ),
          );
        },
      );

      testWidgets("when its language's code comes, "
          'then no line moves.', (tester) async {
        await openPicker(tester, backend);
        List<Offset> tops() => [
          for (final line in [line10, line12, removedLine, line42, line43])
            tester.getTopLeft(codeTextOf(line)),
        ];
        final before = tops();

        backend.tellReview(
          backend
              .reviewOf(ReviewPage.id)!
              .withCode(ReviewPage.picker, ReviewPage.pickerCode),
        );
        await letPageSettle(tester);

        expect(tops(), before);
      });

      testWidgets(
        "when its language's code comes with the picker's symbols, "
        "then the path bar names those around the code's top line, PickerView and build.",
        (tester) async {
          await openPicker(tester, backend);

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(
                  ReviewPage.picker,
                  ReviewFileCode(
                    head: ReviewPage.pickerCode.head,
                    base: ReviewPage.pickerCode.base,
                    symbols: ReviewPage.pickerCode.symbols,
                    headSymbols: const [
                      CodeSymbol(
                        name: 'PickerView',
                        kind: 5,
                        line: 9,
                        endLine: 46,
                        nameLine: 9,
                        nameStart: 6,
                        children: [
                          CodeSymbol(
                            name: 'build',
                            kind: 6,
                            line: 10,
                            endLine: 14,
                            nameLine: 10,
                            nameStart: 9,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          );
          await letPageSettle(tester);

          expect(pathBarIn(tester).skip(5), ['PickerView', 'build']);
        },
      );

      testWidgets(
        "when its language's code comes, and All 26 lines of the fold between its changes is clicked, "
        "then their comments draw in the comments' colour, as the read of their lines gives their tokens (S117).",
        (tester) async {
          await openPicker(tester, backend);
          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          expect(
            colourOf(
              tester,
              codeTextOf("  // The picker's line 20."),
              "// The picker's line 20.",
            ),
            codeColorOf(CodeKind.comment, paletteOf(tester)),
          );
        },
      );

      testWidgets(
        'when the review comes at its third commit with an 800-line Dart change to the picker, '
        "then the first frame that draws the change draws its first line bare, its keyword final in the code's ink, as Files draws a long text before its colours.",
        (tester) async {
          await openPicker(tester, backend);
          const first = "final value1 = 'line 1'; // A new value.";
          final lines = [
            for (var number = 1; number <= 800; number++)
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: number,
                text: "final value$number = 'line $number'; // A new value.",
              ),
          ];

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewFile(
                  path: ReviewPage.picker,
                  changes: [
                    ReviewChange(
                      id: 'c9',
                      newStart: 1,
                      newCount: 800,
                      lines: lines,
                    ),
                  ],
                ),
              ],
            ),
          );
          // Its colours are read on a thread of their own, whose replies
          // come in the machine's time, not the test's: until it's drawn,
          // each frame comes once the machine has handled what came
          // meanwhile, with no wait of its own.
          for (
            var turn = 0;
            turn < 1000 && codeTextOf(first).evaluate().isEmpty;
            turn++
          ) {
            await tester.runAsync(() => Future<void>(() {}));
            await tester.pump();
          }

          expect(
            colourOf(tester, codeTextOf(first), 'final'),
            paletteOf(tester).codeInks.ink,
          );
        },
      );

      testWidgets(
        'when the review comes at its third commit with an 800-line Dart change to the picker, and its colours are read, '
        "then its first line's keyword final is drawn in the keywords' colour.",
        (tester) async {
          await openPicker(tester, backend);
          const first = "final value1 = 'line 1'; // Another value.";
          final lines = [
            for (var number = 1; number <= 800; number++)
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: number,
                text: "final value$number = 'line $number'; // Another value.",
              ),
          ];

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewFile(
                  path: ReviewPage.picker,
                  changes: [
                    ReviewChange(
                      id: 'c9',
                      newStart: 1,
                      newCount: 800,
                      lines: lines,
                    ),
                  ],
                ),
              ],
            ),
          );
          // Its colours are read on a thread of their own, whose replies
          // come in the machine's time, not the test's: until it's drawn,
          // each frame comes once the machine has handled what came
          // meanwhile, with no wait of its own.
          for (
            var turn = 0;
            turn < 1000 && codeTextOf(first).evaluate().isEmpty;
            turn++
          ) {
            await tester.runAsync(() => Future<void>(() {}));
            await tester.pump();
          }
          // Its colours come from their thread after its lines (S224).
          await codeThreadAnswered(tester);
          await tester.pump();
          await tester.pump();

          expect(
            colourOf(tester, codeTextOf(first), 'final'),
            paletteOf(tester).codeInks.keyword,
          );
        },
      );
    },
  );

  group(
    "Given the review given the window of a branch adding tool/build.py, its lines def build(name): and return \"x\" + name, its code not read yet by its language,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: [
              addedFile('tool/build.py', 'p1', [
                'def build(name):',
                '    return "x" + name',
              ], by: ReviewPage.second),
            ],
          ),
        ),
      );

      testWidgets(
        'when it opens and build.py is picked, '
        "then its def draws in the keywords' colour and its string in the strings' already, as Python's grammar reads them.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('build.py')));
          await letPageSettle(tester);

          final palette = paletteOf(tester);
          expect(
            (
              def: colourOf(tester, codeTextOf('def build(name):'), 'def'),
              string: colourOf(
                tester,
                codeTextOf('    return "x" + name'),
                '"x"',
              ),
            ),
            (
              def: codeColorOf(CodeKind.keyword, palette),
              string: codeColorOf(CodeKind.string, palette),
            ),
          );
        },
      );
    },
  );

  // Its colours from its text at its end (review.md, *Round 5*: every
  // line's colours from one place), as the server gives it once the file
  // shows (S172; A273).
  group(
    "Given the review given the window, the picker picked, its code not read yet by its language, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        "when its language's code comes, and All 26 lines of the fold between its changes is clicked, "
        "then their comments draw in the comments' colour.",
        (tester) async {
          await openPicker(tester, backend);
          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          expect(
            colourOf(
              tester,
              codeTextOf("  // The picker's line 20."),
              "// The picker's line 20.",
            ),
            codeColorOf(CodeKind.comment, paletteOf(tester)),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, the picker picked, its code read by its language,",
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
        'when model on line 42 is clicked with Ctrl held, '
        'then its definition opens under the line, picker.dart’s line 41 marked among the lines around it.',
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          expect(definitionLines(tester), [
            "37 // The picker's line 37.",
            "38 // The picker's line 38.",
            "39 // The picker's line 39.",
            "40 // The picker's line 40.",
            '@41 void pick(Model model) {',
            '42 if (model == state) return;',
            '43 state = model;',
            '44 _keep(model);',
            '45 }',
          ]);
        },
      );

      testWidgets('when model on line 42 is clicked with Ctrl held, '
          'then its definition stands right under line 42, above line 43.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line42, 'model');

        final peek = tester.getRect(theDefinition);
        expect(
          (
            under: peek.top >= tester.getBottomLeft(codeLine(line42)).dy,
            above: peek.bottom <= tester.getTopLeft(codeLine(line43)).dy,
          ),
          (under: true, above: true),
        );
      });

      testWidgets('when model on line 42 is clicked with Ctrl held, '
          'then its definition’s head says where it is, in this repo.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line42, 'model');

        expect(
          find.descendant(
            of: theDefinition,
            matching: find.text('${ReviewPage.picker}:41'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: theDefinition, matching: find.text('this repo')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when the pointer rests on model on line 42 and Ctrl goes down, '
        'then model is underlined as a link, and its definition is read ahead of a click.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(wordIn(tester, codeTextOf(line42), 'model'));

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              link: decorationOf(tester, codeTextOf(line42), 'model'),
              asked: backend.reviewDefinitionsAsked.length,
              at: backend.reviewDefinitionsAsked.firstOrNull,
            ),
            (link: TextDecoration.underline, asked: 1, at: modelAt),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when Ctrl goes down and up over model on line 42, the review comes at its third commit, and model is clicked with Ctrl held, '
        'then its definition opens under the line, picker.dart’s line 41 marked.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          backend.tellReview(
            ReviewPage.atThird().withCode(
              ReviewPage.picker,
              ReviewPage.pickerCode,
            ),
          );
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await mouse.down(wordIn(tester, codeTextOf(line42), 'model'));
          await mouse.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            definitionLines(tester),
            contains('@41 void pick(Model model) {'),
          );
        },
      );

      testWidgets(
        'when Ctrl goes down over model on line 42, its definition’s read ahead fails, and model is clicked with Ctrl held once its language answers again, '
        'then its definition opens under the line, picker.dart’s line 41 marked.',
        (tester) async {
          final failing = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = failing.future;
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          failing.completeError(StateError('The connection dropped.'));
          await tester.pump();
          backend.reviewLanguageHeld.remove(modelAt);

          await mouse.down(wordIn(tester, codeTextOf(line42), 'model'));
          await mouse.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            definitionLines(tester),
            contains('@41 void pick(Model model) {'),
          );
        },
      );

      testWidgets('when line 42 is clicked with Ctrl held on its if, no name, '
          'then a new note opens on it, and no definition.', (tester) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line42, 'if');

        expect(
          (
            note: inReview(
              find.bySemanticsLabel(RegExp('^A new note')),
            ).evaluate().length,
            definitions: backend.reviewDefinitionsAsked.length,
          ),
          (note: 1, definitions: 0),
        );
      });

      testWidgets(
        'when line 42 is clicked, the pointer rests on its model and F12 is pressed, '
        'then its definition opens under the line, picker.dart’s line 41 marked.',
        (tester) async {
          await openPicker(tester, backend);
          await tester.tap(codeLine(line42));
          await letPageSettle(tester);

          final mouse = await restOnWord(tester, line42, 'model');
          await tester.sendKeyEvent(LogicalKeyboardKey.f12);
          await letPageSettle(tester);
          await mouse.removePointer();

          expect(
            definitionLines(tester),
            contains('@41 void pick(Model model) {'),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and its definition’s Close is clicked, '
        'then the definition folds away.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Close'),
            ),
          );
          await letPageSettle(tester);

          expect(theDefinition, findsNothing);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and Esc is pressed, '
        'then the definition folds away, the picker still shown.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (
              definition: theDefinition.evaluate().length,
              picker: codeLine(line42).evaluate().length,
            ),
            (definition: 0, picker: 1),
          );
        },
      );

      testWidgets(
        'when Widget on line 10 is clicked with Ctrl held, '
        'then its definition in the SDK shows its one line, with no lines around it.',
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line10, 'Widget');

          expect(definitionLines(tester), [
            '@312 abstract class Widget extends DiagnosticableTree {',
          ]);
        },
      );

      testWidgets('when Widget on line 10 is clicked with Ctrl held, '
          'then its definition’s head names its SDK file, not this repo.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line10, 'Widget');

        expect(
          (
            path: find
                .descendant(
                  of: theDefinition,
                  matching: find.text('${ReviewPage.widgetDefined.path}:312'),
                )
                .evaluate()
                .length,
            repo: find
                .descendant(of: theDefinition, matching: find.text('this repo'))
                .evaluate()
                .length,
          ),
          (path: 1, repo: 0),
        );
      });

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and Go to it in this diff is clicked, '
        'then the definition folds away, line 41 in sight.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Go to it in this diff'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              definition: theDefinition.evaluate().length,
              inSight: tester
                  .getRect(reviewCode)
                  .contains(
                    tester.getCenter(codeLine('  void pick(Model model) {')),
                  ),
            ),
            (definition: 0, inSight: true),
          );
        },
      );

      testWidgets(
        'when its second commit’s changes are made the lens from History, model on line 42 clicked with Ctrl held, and its definition’s Open file clicked, '
        'then the code shows the picker alone, with no lens’s heads.',
        (tester) async {
          await openPicker(tester, backend);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await reviewCommitOf(tester, 'Keep the picked model once');
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Open file'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              heads: inReviewCode(find.byType(ReviewHeadRow)).evaluate().length,
              picker: codeLine(line42).evaluate().length,
              definition: theDefinition.evaluate().length,
            ),
            (heads: 0, picker: 1, definition: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for the app’s hover delay, '
        'then what its language says of it shows under it.',
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final under =
              tester.getTopLeft(theHover).dy >=
              tester.getBottomLeft(codeLine(line12)).dy;
          final said = find
              .descendant(
                of: theHover,
                matching: find.textContaining(
                  'Returns the value of a provider',
                  findRichText: true,
                ),
              )
              .evaluate()
              .length;
          await mouse.removePointer();

          expect((said: said, under: under), (said: 1, under: true));
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for the app’s hover delay, '
        'then what shows under it ends naming F12 for its definition.',
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final named = find
              .descendant(
                of: theHover,
                matching: find.text('Its definition (F12)'),
              )
              .evaluate()
              .length;
          await mouse.removePointer();

          expect(named, 1);
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until what its language says shows, then moves off the code, '
        'then that goes.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await letPageSettle(tester);
          await mouse.removePointer();

          expect(theHover, findsNothing);
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for less than the app’s hover delay, '
        'then nothing shows yet.',
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay ~/ 2);
          await tester.pump();
          await mouse.removePointer();

          expect(theHover, findsNothing);
        },
      );
    },
  );

  group(
    'Given the review given the window, the picker picked, its code read by its language, model on line 42 to be clicked with Ctrl held,',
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

      /// Clicks model on line 42 with Ctrl held, and lets the definition's
      /// read come, its peek starting.
      Future<void> clickModel(WidgetTester tester) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tapAt(wordIn(tester, codeTextOf(line42), 'model'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        await tester.pump();
      }

      testWidgets(
        'when it is clicked, '
        'then midway its definition is growing open, line 43 on its way down.',
        (tester) async {
          await openPicker(tester, backend);
          final from = tester.getTopLeft(codeLine(line43)).dy;

          await clickModel(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(codeLine(line43)).dy;
          await letPageSettle(tester);
          final to = tester.getTopLeft(codeLine(line43)).dy;

          expect(midway, inExclusiveRange(from, to));
        },
      );

      testWidgets('when it is clicked, '
          "then within motion.md's limit its definition stands open.", (
        tester,
      ) async {
        await openPicker(tester, backend);

        await clickModel(tester);
        await tester.pump(motionLimit);
        final within = tester.getTopLeft(codeLine(line43)).dy;
        await letPageSettle(tester);

        expect(within, tester.getTopLeft(codeLine(line43)).dy);
      });

      testWidgets(
        'when it is clicked, and its definition’s Close midway through its folding, '
        'then line 43 is on its way back up.',
        (tester) async {
          await openPicker(tester, backend);
          final closed = tester.getTopLeft(codeLine(line43)).dy;
          await clickModel(tester);
          await letPageSettle(tester);
          final open = tester.getTopLeft(codeLine(line43)).dy;

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Close'),
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(codeLine(line43)).dy,
            inExclusiveRange(closed, open),
          );
        },
      );

      testWidgets('when reduced motion is on and it is clicked, '
          'then the next frame shows its definition open, and nothing moves.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openPicker(tester, backend);

        await clickModel(tester);
        await tester.pump();

        expect(
          (
            open: definitionLines(
              tester,
            ).contains('@41 void pick(Model model) {'),
            moving: moving(tester),
          ),
          (open: true, moving: false),
        );
      });
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its code read by its language, and reduced motion, '
    'when the pointer rests on watch on line 12 for the app’s hover delay, '
    'then what its language says shows the next frame, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      final mouse = await restOnWord(tester, line12, 'watch');
      await tester.pump(Motion.hoverDelay);
      await tester.pump();
      final shown = theHover.evaluate().length;
      final still = !moving(tester);
      await mouse.removePointer();

      expect((shown: shown, still: still), (shown: 1, still: true));
    },
  );

  group(
    'Given the review given the window, the picker picked, its code read by its language, its language’s answers as slow as each test holds them,',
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
        'when model on line 42 is clicked with Ctrl held, then Widget on line 10, '
        'then Widget’s definition stands in place of model’s.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await ctrlClickWord(tester, line10, 'Widget');

          expect(definitionLines(tester), [
            '@312 abstract class Widget extends DiagnosticableTree {',
          ]);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, its answer held, then Widget on line 10, and model’s answer comes last, '
        'then Widget’s definition still stands.',
        (tester) async {
          final model = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = model.future;
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');
          await ctrlClickWord(tester, line10, 'Widget');
          model.complete();
          await letPageSettle(tester);

          expect(definitionLines(tester), [
            '@312 abstract class Widget extends DiagnosticableTree {',
          ]);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, its answer held, then Widget on line 10 and its definition’s Close, and model’s answer comes last, '
        'then no definition opens.',
        (tester) async {
          final model = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = model.future;
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');
          await ctrlClickWord(tester, line10, 'Widget');
          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Close'),
            ),
          );
          await letPageSettle(tester);
          model.complete();
          await letPageSettle(tester);

          expect(theDefinition, findsNothing);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, picker_test.dart is picked, and Esc is pressed, '
        'then the panel is back to its width, the review still showing, the definition left behind with the picker taking no Esc.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');
          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (
              review: theReview.evaluate().length,
              atItsWidth: find
                  .descendant(
                    of: find.byType(SidePanelView),
                    matching: find.bySemanticsLabel('Expand'),
                  )
                  .evaluate()
                  .length,
            ),
            (review: 1, atItsWidth: 1),
          );
        },
      );

      testWidgets(
        'when the pointer rests on ModelList on the line the first change takes out, its answer asked and held past the hover delay, both changes are marked from another window, and its answer comes, '
        'then no hover shows, its line folded away.',
        (tester) async {
          final watch = Completer<void>();
          backend.reviewLanguageHeld[modelListAt] = watch.future;
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, removedLine, 'ModelList');
          await tester.pump(Motion.hoverDelay);
          final asked = backend.reviewHoversAsked.contains(modelListAt);
          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .standing(ReviewPage.stateOf(marked: {'c1', 'c2'})),
          );
          await letPageSettle(tester);
          watch.complete();
          await letPageSettle(tester);
          final shown = theHover.evaluate().length;
          await mouse.removePointer();

          expect((asked: asked, shown: shown), (asked: true, shown: 0));
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for the app’s hover delay, '
        'then midway its hover is growing in, neither gone nor whole.',
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = hoverOpacityOf(tester);
          await mouse.removePointer();

          expect(midway, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for the app’s hover delay, '
        "then within motion.md's limit its hover stands whole.",
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await tester.pump();
          await tester.pump(motionLimit);
          final within = hoverOpacityOf(tester);
          await mouse.removePointer();

          expect(within, 1);
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until its hover shows, then moves off the code, '
        'then midway through its going the hover folds back, neither whole nor gone.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = hoverOpacityOf(tester);
          await mouse.removePointer();

          expect(midway, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until its hover shows, moves off the code, and comes back to watch before the tip’s wait ends, '
        "then past motion.md's limit the hover still stands whole.",
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(const Duration(milliseconds: 50));
          await mouse.moveTo(wordIn(tester, codeTextOf(line12), 'watch'));
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(motionLimit);
          final shown = theHover.evaluate().isEmpty
              ? 0.0
              : hoverOpacityOf(tester);
          await mouse.removePointer();

          expect(shown, 1);
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until its hover shows, moves off the code, and reaches the hover midway through its folding back, '
        "then within motion.md's limit the hover stands whole again.",
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();
          await tester.pump(midMotion);
          await mouse.moveTo(tester.getCenter(theHover));
          await tester.pump();
          await tester.pump(motionLimit);
          final shown = theHover.evaluate().isEmpty
              ? 0.0
              : hoverOpacityOf(tester);
          await mouse.removePointer();

          expect(shown, 1);
        },
      );

      testWidgets(
        'when the pointer rests on ModelList on the line the first change takes out until its hover shows, its change is marked from another window, and the hover starts folding away, '
        'then it folds away under where ModelList last stood, not from the code’s corner.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, removedLine, 'ModelList');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final stood = tester.getTopLeft(theHover).dx;

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .standing(ReviewPage.stateOf(marked: {'c1'})),
          );
          // Each frame until the change has folded and the hover goes.
          for (
            var frame = 0;
            frame < 40 &&
                theHover.evaluate().isNotEmpty &&
                hoverOpacityOf(tester) == 1;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          final going = (
            left: tester.getTopLeft(theHover).dx,
            opacity: hoverOpacityOf(tester),
          );
          await mouse.removePointer();

          expect(
            // To a thousandth of a pixel, past the float's last digits,
            // which the code's real size leaves (L204).
            (
              left: (going.left * 1000).round(),
              folding: going.opacity > 0 && going.opacity < 1,
            ),
            (left: (stood * 1000).round(), folding: true),
          );
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until its hover shows, then moves off the code, '
        "then within motion.md's limit after the tip's wait the hover is gone.",
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();
          await tester.pump(motionLimit);
          final shown = theHover.evaluate().length;
          await mouse.removePointer();

          expect(shown, 0);
        },
      );
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its code read by its language, which says thirty paragraphs of watch, '
    'when the pointer rests on watch on line 12 for the app’s hover delay, '
    'then its hover scrolls within the window under the name.',
    (tester) async {
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
          hovers: {
            watchAt: [
              for (var paragraph = 1; paragraph <= 30; paragraph++)
                'What watch does, paragraph $paragraph.',
            ].join('\n\n'),
          },
        ),
      );

      final mouse = await restOnWord(tester, line12, 'watch');
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);
      final scrolls = tester
          .state<ScrollableState>(
            find.descendant(of: theHover, matching: find.byType(Scrollable)),
          )
          .position
          .maxScrollExtent;
      final foot = tester.getBottomLeft(theHover).dy;
      await mouse.removePointer();

      expect(
        (scrolls: scrolls > 0, inside: foot <= desktopDrawing.height),
        (scrolls: true, inside: true),
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker picked, its lines coloured as Dart's grammar and its language read them, "
    "when the server sends the review again with a file more, the picker's anew and the same, and the grammars' thread answers, "
    "then the file more shows in its list, and none of the picker's lines builds again.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf().withCode(
          ReviewPage.picker,
          ReviewPage.pickerCode,
        ),
      );
      await openPicker(tester, backend);
      await codeThreadAnswered(tester);
      await letPageSettle(tester);

      final built = await buildsOf<ReviewLineRow>(() async {
        backend.tellReview(
          ReviewPage.reviewOf(
            files: [
              for (final file in ReviewPage.reviewOf().files)
                file.withChanges(file.changes),
              const ReviewFile(
                path: ReviewPage.modelPicker,
                status: ReviewFileStatus.added,
                changes: [
                  ReviewChange(
                    id: 'c9',
                    newStart: 1,
                    newCount: 1,
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 1,
                        text: "import 'picker.dart';",
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ).withCode(ReviewPage.picker, ReviewPage.pickerCode),
        );
        await tester.pump();
        await codeThreadAnswered(tester);
        await letPageSettle(tester);
      });

      expect(
        (
          added: inReviewList(find.text('model_picker.dart')).evaluate().length,
          coloured: colourOf(tester, codeTextOf(line12), 'final'),
          built: built,
        ),
        (
          added: 1,
          coloured: codeColorOf(CodeKind.keyword, paletteOf(tester)),
          built: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given the picker's review, its code read by its language and shown, and lib/long_picker.dart, whose changes add its line 2 and its line 304, where the language says model on the picker's line 42 is defined at the long picker's name on line 304, "
    "when model on line 42 is clicked with Ctrl held, and its definition's Open file clicked, "
    "then long_picker.dart's line 304 is in sight, the cursor on that name (A689).",
    (tester) async {
      final definition = LongReview.pickerLine(304);
      final name = definition.indexOf('picker');
      await openPicker(
        tester,
        LongReview.backend(
          review: LongReview.review().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
          definitions: {
            modelAt: [
              (
                path: LongReview.longPicker,
                side: CodeSide.head,
                line: 304,
                start: name,
                length: 'picker'.length,
                text: definition,
              ),
            ],
          },
        ),
      );
      await ctrlClickWord(tester, line42, 'model');

      await tester.tap(
        find.descendant(
          of: theDefinition,
          matching: find.bySemanticsLabel('Open file'),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          cursor: caretIn(tester, reviewCode),
          inSight: seesLine(tester, definition),
        ),
        (cursor: (line: definition, offset: name), inSight: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review, its code read by its language and shown, and lib/long_picker.dart, whose changes add its line 2 and its line 304, a fold holding what's between them, where the language says model on the picker's line 42 is defined at the long picker's name on line 150, "
    "when model on line 42 is clicked with Ctrl held, and its definition's Open file clicked, "
    "then long_picker.dart's line 150 is in sight, out of its fold, the cursor on that name (A689).",
    (tester) async {
      final definition = LongReview.pickerLine(150);
      final name = definition.indexOf('picker');
      await openPicker(
        tester,
        LongReview.backend(
          review: LongReview.review().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
          definitions: {
            modelAt: [
              (
                path: LongReview.longPicker,
                side: CodeSide.head,
                line: 150,
                start: name,
                length: 'picker'.length,
                text: definition,
              ),
            ],
          },
        )..sendsTexts = true,
      );
      await ctrlClickWord(tester, line42, 'model');

      await tester.tap(
        find.descendant(
          of: theDefinition,
          matching: find.bySemanticsLabel('Open file'),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          cursor: caretIn(tester, reviewCode),
          inSight: seesLine(tester, definition),
        ),
        (cursor: (line: definition, offset: name), inSight: true),
      );
    },
  );
}
