import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show TextDecoration;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyFileRow, inHistory, openHistoryExpanded;
import '../support/review_steps.dart' show packagesWait;
import '../support/review_tests_fixtures.dart' show TestsPage;
import '../support/review_tests_view.dart' show openTestsExpanded, testRow;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'note_lines_begun_test.dart' show openAllChanges;
import 'review_language_test.dart'
    show line10, line12, line42, modelAt, openPicker, paletteOf;
import 'review_notes_test.dart' show newNote;
import 'review_popups_test.dart' show ctrlClickOnly, modelSaid, pickerBackend;

// A review whose packages wait for your word (S961; design page 147): a click
// for a name's definition says that they aren't prepared, with Prepare, a pointer
// that rests on one says nothing, and its code is as its grammars read it, what
// their languages' servers read before gone too. In the code on the desktop: the
// phone's asks for no definition (review.md, *The phone*).

/// Has [backend] tell that the review's code came as far as [coming] says.
void _tells(FakeBackend backend, ReviewComing coming) =>
    backend.tellReviewArrival(ReviewPage.id, ReviewArrival(coming: coming));

/// Its seven packages prepared.
const _prepared = ReviewComing(
  ReviewComingStep.ready,
  prepared: 7,
  packages: 7,
);

/// The files [backend] was asked to show, in order, each by its path, and
/// ` opened` after one shown with its fold's lines.
List<String> _asked(FakeBackend backend) => [
  for (final shown in backend.reviewFilesShown)
    shown.substring('${ReviewPage.id.value} '.length),
];

/// Whether the toast says that its packages aren't prepared, with Prepare.
({bool says, bool prepare}) _toast() => (
  says: inMenuToast(
    find.text("Its packages aren't prepared"),
  ).evaluate().isNotEmpty,
  prepare: inMenuToast(find.text('Prepare')).evaluate().isNotEmpty,
);

void main() {
  readsSemantics();

  group(
    "Given a review whose packages wait for your word, the picker picked, its code as Dart's grammar alone reads it, which names no model on line 42,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend(
          hovers: {...ReviewPage.hovers, modelAt: modelSaid},
        );
        _tells(backend, packagesWait);
      });

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, '
        "then a toast says that its packages aren't prepared, with Prepare, and neither a definition nor a note opens (A744).",
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          expect(_toast(), (says: true, prepare: true));
          expect(
            (
              open: theDefinition.evaluate().length,
              asked: backend.reviewDefinitionsAsked.length,
              notes: newNote.evaluate().length,
            ),
            (open: 0, asked: 0, notes: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on model on line 42, and F12 is pressed, '
        "then a toast says that its packages aren't prepared, with Prepare (A744).",
        (tester) async {
          await openPicker(tester, backend);
          await tester.tap(codeLine(line42));
          await letPageSettle(tester);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);

          await tester.sendKeyEvent(LogicalKeyboardKey.f12);
          await letPageSettle(tester);

          expect(_toast(), (says: true, prepare: true));
        },
      );

      testWidgets('when the if of line 42, no name, is clicked with Ctrl held, '
          'then a new note opens, and no toast shows (A744).', (tester) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line42, 'if');

        expect(
          (
            notes: newNote.evaluate().length,
            toasts: menuToast.evaluate().length,
          ),
          (notes: 1, toasts: 0),
        );
      });

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and Prepare is clicked in the toast, '
        'then the server is told once, and the toast goes (A744).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(inMenuToast(find.text('Prepare')));
          await letPageSettle(tester);

          expect(backend.packagesPrepared, [ReviewPage.id]);
          expect(menuToast, findsNothing);
        },
      );

      testWidgets(
        'when the pointer rests on model on line 42 for the hover delay, '
        'then no tip opens, and nothing is asked of it (A744).',
        (tester) async {
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          expect(
            (
              tips: theHover.evaluate().length,
              asked: backend.reviewHoversAsked.length,
            ),
            (tips: 0, asked: 0),
          );
        },
      );

      testWidgets(
        "when its packages are prepared, its language's code comes, and model on line 42 is clicked with Ctrl held, "
        'then its definition opens, and no toast shows (A744).',
        (tester) async {
          await openPicker(tester, backend);

          _tells(backend, _prepared);
          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);
          await ctrlClickWord(tester, line42, 'model');

          expect(
            (
              open: theDefinition.evaluate().length,
              toasts: menuToast.evaluate().length,
            ),
            (open: 1, toasts: 0),
          );
        },
      );
    },
  );

  group(
    "Given a review whose packages were prepared, the picker picked, its code read by its language, which says of model on line 42 what it is,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = pickerBackend(
          hovers: {...ReviewPage.hovers, modelAt: modelSaid},
        );
        _tells(backend, _prepared);
      });

      testWidgets(
        'when they come to wait for your word at the same head, '
        "then model on line 42 is in the code's own ink, as its grammar leaves it (A744).",
        (tester) async {
          await openPicker(tester, backend);
          final before = colourOf(tester, codeTextOf(line42), 'model');

          _tells(backend, packagesWait);
          await letPageSettle(tester);

          expect(
            (
              before: before,
              since: colourOf(tester, codeTextOf(line42), 'model'),
            ),
            (
              before: codeColorOf(CodeKind.parameter, paletteOf(tester)),
              since: paletteOf(tester).codeInks.ink,
            ),
          );
        },
      );

      testWidgets(
        'when All changes is opened, and they come to wait for your word, '
        "then the picker's head no longer names its first change's symbol (A744).",
        (tester) async {
          Finder symbol() => find.descendant(
            of: fileHeadAt(ReviewPage.picker),
            matching: find.text('PickerView.build'),
          );
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openAllChanges(tester);
          final before = symbol().evaluate().length;

          _tells(backend, packagesWait);
          await letPageSettle(tester);

          expect(
            (before: before, since: symbol().evaluate().length),
            (before: 1, since: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on model on line 42, and they come to wait for your word, '
        'then it is underlined no more (A744).',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.pump();
          bool underlined() =>
              decorationOf(tester, codeTextOf(line42), 'model') ==
              TextDecoration.underline;
          final before = underlined();

          _tells(backend, packagesWait);
          await letPageSettle(tester);

          expect(
            (before: before, since: underlined()),
            (before: true, since: false),
          );
        },
      );

      testWidgets(
        "when the pointer rests on model on line 42, they come to wait for your word before what it is comes, and it comes, "
        'then no tip stands (A744).',
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final opened = theHover.evaluate().length;

          _tells(backend, packagesWait);
          await tester.pump();
          held.complete();
          await letPageSettle(tester);

          expect(
            (opened: opened, tips: theHover.evaluate().length),
            (opened: 1, tips: 0),
          );
        },
      );

      testWidgets(
        'when the definition of model on line 42 stands open, and they come to wait for your word, '
        'then it folds away, and no toast shows (A744).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');
          final opened = theDefinition.evaluate().length;

          _tells(backend, packagesWait);
          await letPageSettle(tester);

          expect(
            (
              opened: opened,
              open: theDefinition.evaluate().length,
              toasts: menuToast.evaluate().length,
            ),
            (opened: 1, open: 0, toasts: 0),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, they come to wait for your word before its definition comes, and it comes, '
        "then none stands open, and a toast says that its packages aren't prepared, with Prepare (A744).",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');

          _tells(backend, packagesWait);
          await tester.pump();
          held.complete();
          await letPageSettle(tester);

          expect(_toast(), (says: true, prepare: true));
          expect(theDefinition, findsNothing);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and the server refuses its definition before it tells that they wait for your word, '
        "then none stands open, and a toast says that its packages aren't prepared, with Prepare (A744).",
        (tester) async {
          backend.reviewsUnprepared.add(ReviewPage.id);
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          expect(_toast(), (says: true, prepare: true));
          expect(theDefinition, findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given a review whose packages wait for your word, All changes open and scrolled from first.dart past the sixty lines of helpers.dart to picker.dart, '
    'when its packages are prepared, '
    'then the code of picker.dart is asked for, and that of first.dart is not (A744).',
    (tester) async {
      const first = 'ruddr_flutter/lib/src/shell/first.dart';
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          files: [
            ReviewPage.sixtyLines(first),
            ReviewPage.helpersFile,
            ...ReviewPage.reviewOf().files,
          ],
        ),
      );
      _tells(backend, packagesWait);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openAllChanges(tester);
      if (!_asked(backend).contains(first)) {
        throw StateError('first.dart never showed.');
      }
      await putUnderTheBar(tester, line10);
      await letPageSettle(tester);
      backend.reviewFilesShown.clear();

      _tells(backend, _prepared);
      await letPageSettle(tester);

      expect(
        (
          picker: _asked(backend).contains(ReviewPage.picker),
          first: _asked(backend).contains(first),
        ),
        (picker: true, first: false),
      );
    },
  );

  group(
    'Given a review whose packages wait for your word, picker_test.dart folded as too long to show whole, and the lines of its reworded test open in Tests,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = TestsPage.backend(
          review: TestsPage.reviewOf(pickerFolded: true),
        );
        _tells(backend, packagesWait);
      });

      Future<void> open(WidgetTester tester) async {
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(TestsPage.pickedAgain));
        await letPageSettle(tester);
        if (!_asked(backend).contains('${TestsPage.pickerTest} opened')) {
          throw StateError('Its lines never showed.');
        }
        backend.reviewFilesShown.clear();
      }

      testWidgets('when its packages are prepared, '
          'then the code of picker_test.dart is asked for (A744).', (
        tester,
      ) async {
        await open(tester);

        _tells(backend, _prepared);
        await letPageSettle(tester);

        expect(_asked(backend), contains('${TestsPage.pickerTest} opened'));
      });

      testWidgets(
        "when the test's row is clicked again, which folds its lines, and its packages are prepared, "
        'then the code of picker_test.dart is not asked for (A744).',
        (tester) async {
          await open(tester);

          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          _tells(backend, _prepared);
          await letPageSettle(tester);

          expect(
            _asked(backend),
            isNot(contains(startsWith(TestsPage.pickerTest))),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a review whose packages were prepared, its second commit's picker.dart open in History, and the pointer at rest on its watch on line 12, whose words are on their way, "
    'when they come to wait for your word, and the words come, '
    'then no tip stands (A744).',
    (tester) async {
      final held = Completer<void>();
      final backend =
          ReviewPage.backend(
              commitDiffs: [ReviewPage.secondDiffWhole],
              commitTexts: ReviewPage.secondTexts,
              commitCodes: {
                (ReviewPage.second, ReviewPage.picker): ReviewPage.pickerCode,
              },
            )
            ..reviewCommitHoversHeld = held.future
            ..reviewCommitHovers[(
                  ReviewPage.second,
                  (
                    page: ReviewPage.id,
                    path: ReviewPage.picker,
                    side: CodeSide.head,
                    line: 12,
                    start: 23,
                  ),
                )] =
                "The second commit's watch";
      _tells(backend, _prepared);
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        wordIn(tester, inHistory(lineTextReading(line12)), 'watch'),
      );
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);
      if (theHover.evaluate().isEmpty) throw StateError('No tip was open.');

      _tells(backend, packagesWait);
      await tester.pump();
      held.complete();
      await letPageSettle(tester);

      expect(theHover, findsNothing);
    },
  );
}
