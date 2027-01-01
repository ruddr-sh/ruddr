import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show BoxDecoration, Container, EditableText, Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/theme/palette.dart' show Palette;

import '../support/code_cursor.dart' show caretIn, clickWord;
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_details.dart' show peekHeadOf;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_notes_test.dart' show newNote;
import 'review_threads_test.dart' show card;
import 'up_one_level_test.dart' show sidePanel;

// Go to and the review's keys (A155; review.md, *Round 4*: Go to, and the
// pill's keys): Ctrl K finds a symbol of the repository, a file of the
// review or a thread on its lines by its name, the letters that match in
// the app's gold; # first searches every file's words; ? lists every key;
// j, k, Space and c move through the changes, mark one and note the
// cursor's lines, the pill's tips naming them.

/// The picker's line 12, which the tests click to put the keys in the code.
const _line12 = '    final picked = ref.watch(pickedProvider);';

/// The picker's test's line, which the code shows with the test alone.
const _testLine = "  test('Given a model picked, …', () {});";

/// The picker's line 42, which the code shows with the picker.
const _line42 = '    if (model == state) return;';

/// Starts the app on [backend]'s review given the window, and clicks the
/// picker's line 12, which puts the keys in its code.
Future<void> openInCode(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewOnFile(tester, 'picker.dart');
  await clickWord(tester, reviewCode, _line12, 'picked');
}

void main() {
  readsSemantics();

  group(
    "Given the picker's review given the window, its repository's symbols pick and ModelPicker, your note on the picker's lines 42–43, and the picker's line 12 clicked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          symbols: const [ReviewPage.pickSymbol, ReviewPage.modelPickerSymbol],
          files: {
            (ReviewPage.id, ReviewPage.modelPicker, CodeSide.head):
                ReviewPage.modelPickerAtHead,
          },
        ),
      );

      testWidgets(
        'when Ctrl K is pressed and pick typed, '
        "then Go to lists pick and ModelPicker under Symbols, the picker and its test under Files, and the note on the picker under Threads, pick's letters marked in each, pick chosen.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');

          expect(goToShown(tester), [
            'SYMBOLS',
            '> [pick] | PickedModel | picker.dart · 41',
            'Model[Pick]er | class | model_picker.dart · 3',
            'FILES',
            '[pick]er.dart | ruddr_flutter/lib/src/shell',
            '[pick]er_test.dart | ruddr_flutter/test/shell',
            'THREADS',
            'Lines 42–43 · [pick]er.dart | Return before keeping it?',
          ]);
        },
      );

      testWidgets('when Ctrl K is pressed, '
          "then Go to stands on the page's ground.", (tester) async {
        await openInCode(tester, backend);

        await pressCtrlK(tester);

        expect(
          (tester
                      .widget<Container>(
                        find
                            .descendant(
                              of: goTo,
                              matching: find.byType(Container),
                            )
                            .first,
                      )
                      .decoration!
                  as BoxDecoration)
              .color,
          Palette.of(tester.element(goTo)).page,
        );
      });

      testWidgets(
        'when Ctrl K is pressed, pick typed and Enter pressed, '
        "then Go to closes and the code's cursor stands on pick, in the picker's line 41.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            (goTo: goTo.evaluate().length, caret: caretIn(tester, reviewCode)),
            (goTo: 0, caret: (line: '  void pick(Model model) {', offset: 7)),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, pick typed, then ↓ and Enter pressed, '
        "then the peek opens ModelPicker's line 3, in model_picker.dart, which the review doesn't change.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            peekHeadOf(tester),
            'Definition ${ReviewPage.modelPicker}:3 this repo',
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, picker_test typed and Enter pressed, '
        "then the code shows the picker's test alone.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'picker_test');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            (
              test: codeLine(_testLine).evaluate().length,
              picker: codeLine(_line42).evaluate().length,
            ),
            (test: 1, picker: 0),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, return before typed and Enter pressed, '
        "then the note's thread opens inline under its lines.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'return before');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(card, findsOneWidget);
        },
      );

      testWidgets(
        'when ? is pressed, '
        'then Go to opens listing every key of the review and what it does.',
        (tester) async {
          await openInCode(tester, backend);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyDownEvent(
            LogicalKeyboardKey.slash,
            character: '?',
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(goToShown(tester), [
            'EVERY KEY',
            'J | Next change',
            'K | Previous change',
            'Space | Mark and go to the next',
            "C | Add a note on the cursor's lines",
            'Ctrl | K | Go to a symbol, a file or a thread',
            '? | Show every key',
            'F12 | Go to its definition',
            'Alt | Z | Wrap long lines',
            '↑ | ↓ | ← | → | Move the cursor, Shift selecting',
            'Ctrl | C | Copy what the cursor selects',
            'Esc | Close what opened last',
          ]);
        },
      );

      testWidgets(
        'when Ctrl K is pressed, pick typed and Esc pressed, '
        "then Go to's box is empty and Go to stays open, as Find clears first.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');
          await pressKey(tester, LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(tester.widget<TextField>(goToBox).controller?.text, isEmpty);
        },
      );

      testWidgets(
        "when Ctrl K is pressed, pick typed, absent typed while its symbols are on their way and Enter pressed, and they come with none, "
        'then Go to stays open on absent, listing nothing.',
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'absent');
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.enter);
          held.complete();
          await letPageSettle(tester);

          expect(
            (
              words: tester.widget<TextField>(goToBox).controller?.text,
              listed: goToShown(tester).length,
            ),
            (words: 'absent', listed: 0),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, model typed while its symbols are on their way and Enter pressed, the code clicked beside Go to, and the symbols come, '
        "then Go to is gone, no peek opens ModelPicker, and the code's cursor stays on line 12.",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'model');
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.enter);
          await tester.tapAt(
            Offset(
              tester.getRect(reviewCode).right - 20,
              tester.getCenter(codeLine(_line12)).dy,
            ),
          );
          await tester.pump();
          held.complete();
          await letPageSettle(tester);

          expect(
            (
              goTo: goTo.evaluate().length,
              peek: theDefinition.evaluate().length,
              caret: caretIn(tester, reviewCode)?.line,
            ),
            (goTo: 0, peek: 0, caret: _line12),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, picke typed while its symbols are on their way, and they come, '
        "then Go to lists picke's rows as one set, its symbol ModelPicker chosen first, above the picker, its test and the note.",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'picke');
          await tester.pump();
          held.complete();
          await letPageSettle(tester);

          expect(goToShown(tester), [
            'SYMBOLS',
            '> Model[Picke]r | class | model_picker.dart · 3',
            'FILES',
            '[picke]r.dart | ruddr_flutter/lib/src/shell',
            '[picke]r_test.dart | ruddr_flutter/test/shell',
            'THREADS',
            'Lines 42–43 · [picke]r.dart | Return before keeping it?',
          ]);
        },
      );

      testWidgets(
        'when Ctrl K is pressed, picke typed while its symbols are on their way, and their read is refused, '
        "then Go to lists the picker chosen, its test and the note, and says under Symbols that it couldn't look for them (L699).",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'picke');
          await tester.pump();
          held.completeError(StateError('Refused'));
          await letPageSettle(tester);

          expect(
            (
              listed: goToShown(tester).join('\n'),
              couldnt: inGoTo(
                find.textContaining("Couldn't look for symbols"),
              ).evaluate().length,
            ),
            (
              listed: [
                'SYMBOLS',
                'FILES',
                '> [picke]r.dart | ruddr_flutter/lib/src/shell',
                '[picke]r_test.dart | ruddr_flutter/test/shell',
                'THREADS',
                'Lines 42–43 · [picke]r.dart | Return before keeping it?',
              ].join('\n'),
              couldnt: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Ctrl K is pressed, pick typed and listed, then picke typed while its symbols are on their way and ↓ pressed, "
        "then Go to lists pick's rows as they stood, none chosen, ↓ moving nothing.",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');

          backend.reviewSymbolsHeld = Completer<void>().future;
          await tester.enterText(goToBox, 'picke');
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await tester.pump();

          expect(goToShown(tester), [
            'SYMBOLS',
            '[pick] | PickedModel | picker.dart · 41',
            'Model[Pick]er | class | model_picker.dart · 3',
            'FILES',
            '[pick]er.dart | ruddr_flutter/lib/src/shell',
            '[pick]er_test.dart | ruddr_flutter/test/shell',
            'THREADS',
            'Lines 42–43 · [pick]er.dart | Return before keeping it?',
          ]);
        },
      );

      testWidgets(
        "when Ctrl K is pressed, pick typed and listed, then picke typed and Enter pressed before the next frame, while picke's symbols are on their way, and they come, "
        "then the peek opens ModelPicker's line 3, the first of what picke found.",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'pick');

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'picke');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await tester.pump();
          held.complete();
          await settle(tester);

          expect(
            peekHeadOf(tester),
            'Definition ${ReviewPage.modelPicker}:3 this repo',
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, model typed while its symbols are on their way and Enter pressed, modelx and then model typed, and the symbols come, '
        'then Go to stays open on model, and no peek opens.',
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'model');
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.enter);
          await tester.enterText(goToBox, 'modelx');
          await tester.enterText(goToBox, 'model');
          await tester.pump();
          held.complete();
          await settle(tester);

          expect(
            (
              words: tester.widget<TextField>(goToBox).controller?.text,
              peek: theDefinition.evaluate().length,
            ),
            (words: 'model', peek: 0),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed, model typed while its symbols are on their way and Enter pressed, the code clicked beside Go to, Ctrl K pressed again as it closes, and the symbols come, '
        "then Go to stands open again with its box empty, and the code's cursor stays on line 12.",
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);

          final held = Completer<void>();
          backend.reviewSymbolsHeld = held.future;
          await tester.enterText(goToBox, 'model');
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.enter);
          await tester.tapAt(
            Offset(
              tester.getRect(reviewCode).right - 20,
              tester.getCenter(codeLine(_line12)).dy,
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);
          await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
          await tester.pump();
          held.complete();
          await settle(tester);

          expect(
            (
              goTo: goTo.evaluate().length,
              words: tester.widget<TextField>(goToBox).controller?.text,
              caret: caretIn(tester, reviewCode)?.line,
            ),
            (goTo: 1, words: '', caret: _line12),
          );
        },
      );

      testWidgets(
        "when c is pressed, words typed in the new note's box and Ctrl K pressed there, "
        'then Go to opens.',
        (tester) async {
          await openInCode(tester, backend);
          await pressKey(tester, LogicalKeyboardKey.keyC);
          await letPageSettle(tester);

          await tester.enterText(
            find.descendant(of: newNote, matching: find.byType(EditableText)),
            'Why here?',
          );
          await pressCtrlK(tester);

          expect(goToBox, findsOneWidget);
        },
      );

      testWidgets(
        'when Ctrl K is pressed and half its motion passes, '
        'then Go to is on its way down to where it rests, at its full size (corners/p2 A).',
        (tester) async {
          await openInCode(tester, backend);

          await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
          await tester.pump();
          await tester.pump(midMotion);
          final half = tester.getRect(goTo);
          await settle(tester);
          final rest = tester.getRect(goTo);

          expect(half.top, lessThan(rest.top));
          expect(half.width, moreOrLessEquals(rest.width));
          expect(half.height, moreOrLessEquals(rest.height));
        },
      );

      testWidgets(
        'when Ctrl K is pressed, '
        'then Go to stands where it rests within the motion limit (corners/p2 A).',
        (tester) async {
          await openInCode(tester, backend);

          await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
          await tester.pump();
          await tester.pump(motionLimit);
          final inTime = tester.getRect(goTo);
          await settle(tester);

          expect(inTime, tester.getRect(goTo));
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, your note on the picker's lines 42–43 resolved, Go to open on before, that note chosen, "
    "when your open note on the picker's line 44, Before returning, keep this?, comes above it, "
    'then the note on lines 42–43 stays chosen, under the new one.',
    (tester) async {
      final resolved = PageEntry(
        kind: PageEntryKind.resolve,
        at: ReviewPage.note.at.add(const Duration(minutes: 1)),
        note: ReviewPage.note.note,
        upTo: 1,
      );
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note, resolved]),
      );
      await openInCode(tester, backend);
      await pressCtrlK(tester);
      await typeInGoTo(tester, 'before');

      backend.tellPage(
        ReviewPage.id,
        ReviewPage.viewOf([
          ReviewPage.note,
          resolved,
          PageEntry(
            kind: PageEntryKind.note,
            at: ReviewPage.note.at.add(const Duration(minutes: 2)),
            id: 'n3',
            note: 'n3',
            words: 'Before returning, keep this?',
            path: '${ReviewPage.picker}:44',
            text: '    _keep(model);',
            address: ReviewPage.second,
          ),
        ]),
      );
      await letPageSettle(tester);

      expect(goToShown(tester), [
        'THREADS',
        'Line 44 · picker.dart | [Before] returning, keep this?',
        '> Lines 42–43 · picker.dart | Return [before] keeping it? | Resolved',
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its symbols, reduced motion, and the picker's line 12 clicked, "
    'when Ctrl K is pressed, '
    'then the next frame shows Go to whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openInCode(
        tester,
        ReviewPage.backend(symbols: const [ReviewPage.pickSymbol]),
      );

      await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
      await tester.pump();
      await tester.pump();

      expect(
        (whole: grownOf(tester, goTo), moving: moving(tester)),
        (whole: 1.0, moving: false),
      );
    },
  );

  group(
    "Given the picker's review given the window, its code on disk in kestrel's worktree, and the picker's line 12 clicked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(path: ReviewPage.folder),
          worktreeFiles: [
            CodeFiles.dart(
              ReviewPage.picker,
              ReviewPage.pickerAtHead.join('\n'),
              worktree: ReviewPage.folder,
            ),
            CodeFiles.dart(
              ReviewPage.modelPicker,
              ReviewPage.modelPickerAtHead.join('\n'),
              worktree: ReviewPage.folder,
            ),
          ],
          files: {
            (ReviewPage.id, ReviewPage.modelPicker, CodeSide.head):
                ReviewPage.modelPickerAtHead,
          },
        ),
      );

      testWidgets(
        'when Ctrl K is pressed and #ConsumerWidget typed, '
        "then Go to lists, under In files, model_picker.dart's line 3, a file the review doesn't change.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#ConsumerWidget');

          expect(goToShown(tester), [
            'IN FILES',
            '> class ModelPicker extends [ConsumerWidget] { | model_picker.dart · 3',
          ]);
        },
      );

      testWidgets(
        "when Ctrl K is pressed, #keep typed and Enter pressed before Files' pause ends, "
        "then once its line is found, the code's cursor stands on keep, in the picker's line 44.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await tester.enterText(goToBox, '#keep');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(caretIn(tester, reviewCode), (
            line: '    _keep(model);',
            offset: 5,
          ));
        },
      );

      testWidgets(
        "when Ctrl K is pressed, #keep typed and its line listed, then #absent typed and Enter pressed before Files' pause ends, "
        'then Go to stays open on #absent, listing nothing.',
        (tester) async {
          await openInCode(tester, backend);
          await pressCtrlK(tester);
          await typeInGoTo(tester, '#keep');

          await tester.enterText(goToBox, '#absent');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            (
              words: tester.widget<TextField>(goToBox).controller?.text,
              listed: goToShown(tester).length,
            ),
            (words: '#absent', listed: 0),
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed and #keep typed, '
        "then Go to lists, under In files, the picker's line 44 that holds keep, keep marked, chosen.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#keep');

          expect(goToShown(tester), [
            'IN FILES',
            '> _[keep](model); | picker.dart · 44',
          ]);
        },
      );

      testWidgets('when Ctrl K is pressed, #keep typed and Enter pressed, '
          "then the code's cursor stands on keep, in the picker's line 44.", (
        tester,
      ) async {
        await openInCode(tester, backend);

        await pressCtrlK(tester);
        await typeInGoTo(tester, '#keep');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(caretIn(tester, reviewCode), (
          line: '    _keep(model);',
          offset: 5,
        ));
      });
    },
  );

  group("Given the PR's review of the picker given the window, its one folder Ruddr's clone at ~/.local/share/ruddr/reviews/github.com/example/picker, "
      "and its code at its head in the clone's worktree review-pr-picker-12, where model_picker.dart, which the review doesn't change, holds ConsumerWidget on its line 3, and the picker's line 12 clicked,", () {
    const clone =
        '/home/you/.local/share/ruddr/reviews/github.com/example/picker';
    const worktree = '$clone/.ruddr/review-pr-picker-12';
    late FakeBackend backend;

    /// The PR's review at [head], its folder's too.
    Review pullAt(String head) => Review(
      page: ReviewPage.id,
      source: ReviewSource.pr,
      url: 'https://github.com/example/picker/pull/12',
      title: 'Pick a model by its name',
      branch: 'picker',
      baseBranch: 'main',
      base: ReviewPage.base,
      head: head,
      folders: [
        ReviewFolder(
          key: '',
          name: 'picker',
          branch: 'picker',
          base: ReviewPage.base,
          head: head,
          started: true,
          path: clone,
        ),
      ],
      files: const [
        ReviewFile(
          path: ReviewPage.picker,
          changes: [ReviewPage.pickChange, ReviewPage.keepChange],
        ),
      ],
      commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
      state: ReviewPage.stateOf(),
      path: worktree,
    );

    setUp(
      () => backend = ReviewPage.backend(
        review: pullAt(ReviewPage.second),
        files: {
          (ReviewPage.id, ReviewPage.modelPicker, CodeSide.head):
              ReviewPage.modelPickerAtHead,
        },
        worktreeFiles: [
          CodeFiles.dart(
            ReviewPage.modelPicker,
            ReviewPage.modelPickerAtHead.join('\n'),
            worktree: worktree,
          ),
        ],
      ),
    );

    testWidgets(
      'when Ctrl K is pressed and #ConsumerWidget typed, '
      "then Go to lists, under In files, model_picker.dart's line 3, as its head in the clone's worktree reads it.",
      (tester) async {
        await openInCode(tester, backend);

        await pressCtrlK(tester);
        await typeInGoTo(tester, '#ConsumerWidget');

        expect(goToShown(tester), [
          'IN FILES',
          '> class ModelPicker extends [ConsumerWidget] { | model_picker.dart · 3',
        ]);
      },
    );

    testWidgets(
      'when Ctrl K is pressed and model_picker typed, '
      "then Go to lists, under Files, model_picker.dart, which its head holds and the review doesn't change.",
      (tester) async {
        await openInCode(tester, backend);

        await pressCtrlK(tester);
        await typeInGoTo(tester, 'model_picker');

        expect(goToShown(tester), [
          'FILES',
          '> [model_picker].dart | ruddr_flutter/lib/src/shell',
        ]);
      },
    );

    testWidgets('when Ctrl K is pressed, model_picker typed and Enter pressed, '
        'then the peek opens model_picker.dart at its first line.', (
      tester,
    ) async {
      await openInCode(tester, backend);

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'model_picker');
      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(
        peekHeadOf(tester),
        'Definition ${ReviewPage.modelPicker}:1 this repo',
      );
    });

    testWidgets(
      'when Ctrl K is pressed, #ConsumerWidget typed and listed at line 3, and a new head puts a line above it, '
      "then Go to lists model_picker.dart's line 4, as the new head reads it.",
      (tester) async {
        await openInCode(tester, backend);
        await pressCtrlK(tester);
        await typeInGoTo(tester, '#ConsumerWidget');

        backend
          ..tellFile(
            CodeFiles.dart(
              ReviewPage.modelPicker,
              [
                '// The picker of models.',
                ...ReviewPage.modelPickerAtHead,
              ].join('\n'),
              worktree: worktree,
            ),
          )
          ..tellReview(pullAt(ReviewPage.third));
        await letPageSettle(tester);

        expect(goToShown(tester), [
          'IN FILES',
          '> class ModelPicker extends [ConsumerWidget] { | model_picker.dart · 4',
        ]);
      },
    );
  });

  group(
    "Given the picker's review given the window, the picker's two changes left, and its line 12 clicked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets('when j is pressed, '
          'then the pill reads 2 of 2.', (tester) async {
        await openInCode(tester, backend);

        await pressKey(tester, LogicalKeyboardKey.keyJ);
        await letPageSettle(tester);

        expect(pillOf(tester), '2 of 2');
      });

      testWidgets('when j and then k are pressed, '
          'then the pill reads 1 of 2.', (tester) async {
        await openInCode(tester, backend);
        await pressKey(tester, LogicalKeyboardKey.keyJ);
        await letPageSettle(tester);

        await pressKey(tester, LogicalKeyboardKey.keyK);
        await letPageSettle(tester);

        expect(pillOf(tester), '1 of 2');
      });

      testWidgets('when Space is pressed, '
          'then the first change is marked, the pill reading 1 of 1 left.', (
        tester,
      ) async {
        await openInCode(tester, backend);

        await pressKey(tester, LogicalKeyboardKey.space);
        await letPageSettle(tester);

        expect(pillOf(tester), '1 of 1');
      });

      testWidgets('when c is pressed, '
          "then a new note opens on the picker's line 12.", (tester) async {
        await openInCode(tester, backend);

        await pressKey(tester, LogicalKeyboardKey.keyC);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: newNote,
            matching: find.text('On “picker.dart 12”'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets("Given the picker's review docked beside its chat, "
      "when the panel's Expand is clicked and Ctrl K pressed, "
      'then Go to opens.', (tester) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewDocked(tester);

    await tester.tap(
      find.descendant(of: sidePanel, matching: find.bySemanticsLabel('Expand')),
    );
    await letPageSettle(tester);
    await pressCtrlK(tester);

    expect(goToBox, findsOneWidget);
  });

  testWidgets(
    "Given the picker's review given a window 1200 by 550, and its line 12 clicked, "
    'when ? is pressed, '
    "then Go to's foot stands inside its sheet, over what it lists.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(),
        size: const Size(1200, 550),
      );
      await openReviewExpanded(tester);
      await clickWord(tester, reviewCode, _line12, 'picked');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '?');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await letPageSettle(tester);

      final sheet = tester.getRect(goTo);
      final foot = tester.getRect(inGoTo(find.text('every key')));
      expect(
        (inside: foot.bottom <= sheet.bottom, under: foot.top > sheet.top),
        (inside: true, under: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, your note on its lines 42–43 saying **Return** before keeping it?, and its line 12 clicked, "
    'when Ctrl K is pressed and return typed, '
    'then its thread reads its words as its bubble does, Return in gold, no asterisks.',
    (tester) async {
      await openInCode(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 50),
              id: 'n1',
              note: 'n1',
              words: '**Return** before keeping it?',
              path: '${ReviewPage.picker}:42-43',
              text: '    if (model == state) return;\n    state = model;',
              address: ReviewPage.second,
            ),
          ]),
        ),
      );

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'return');

      expect(goToShown(tester), [
        'THREADS',
        '> Lines 42–43 · picker.dart | [Return] before keeping it?',
      ]);
    },
  );
}
