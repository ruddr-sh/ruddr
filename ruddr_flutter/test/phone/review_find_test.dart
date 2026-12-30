import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewPeekLine, ReviewSheetPeek;

import '../support/app.dart' show deliver;
import '../support/big_review.dart';
import '../support/descendant.dart';
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/keys.dart' show pressKey;
import '../support/list_find.dart' show findHasKeys;
import '../support/pages.dart';
import '../support/phone.dart' show setTextScale;
import '../support/review_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_note_card_test.dart' show inSheetNote;
import 'review_phone_test.dart' show phoneThreads;
import 'tablet_test.dart' show tablet;

// On the phone, you find in a review (A658; review.md, *On the phone: the next
// change, Copy and Find*; design page 134): first on its list, Find finds
// what the desktop's Ctrl+K does, the lines that hold your words in the same
// list; a tap goes to the line, the file or the thread, and Back brings the
// list as you left it, your words in it.

/// The picker's review, its code on disk in kestrel's worktree beside
/// model_picker.dart, which it doesn't change, its repository's symbols pick
/// and ModelPicker, and your note on the picker's lines 42 to 43; its commits
/// [since] your review, none unless given.
FakeBackend pickerBackend({List<String> since = const []}) =>
    ReviewPage.backend(
      review: ReviewPage.reviewOf(
        path: ReviewPage.folder,
        state: since.isEmpty
            ? null
            : ReviewPage.stateOf(seenHead: ReviewPage.first, since: since),
      ),
      view: ReviewPage.viewOf([ReviewPage.note]),
      symbols: const [ReviewPage.pickSymbol, ReviewPage.modelPickerSymbol],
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
        (ReviewPage.id, ReviewPage.picker, CodeSide.head):
            ReviewPage.pickerAtHead,
        (ReviewPage.id, ReviewPage.modelPicker, CodeSide.head):
            ReviewPage.modelPickerAtHead,
      },
    );

/// Whether the phone's code shows the line reading [text], in sight.
bool codeShows(String text) =>
    phoneText(text).hitTestable().evaluate().isNotEmpty;

/// The peek in the sheet.
Finder get peekInSheet => inReviewSheet(find.byType(ReviewSheetPeek));

/// Goes back by the system's Back, and waits out what that moves.
Future<void> goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given the picker's review open on the phone, its repository's symbols pick and ModelPicker, your note on the picker's lines 42 to 43, and model_picker.dart beside it, which it doesn't change,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerBackend());

      testWidgets('when its list shows, '
          'then Find stands first on it, over its files.', (tester) async {
        await openReviewOnPhone(tester, backend);

        expect(
          tester.getBottomLeft(reviewFindBox).dy,
          lessThan(tester.getTopLeft(reviewList).dy),
        );
      });

      testWidgets("when a file's name, picker_test, is typed, "
          'then that file is listed.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await typeInReviewFind(tester, 'picker_test');

        expect(foundInReview(tester), ['FILES', '[picker_test].dart']);
      });

      testWidgets("when a file's name, picker_test, is typed, "
          'then its name stands whole, its folder beside it.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await typeInReviewFind(tester, 'picker_test');

        expect(isCut(tester, foundRow('picker_test.dart')), isFalse);
      });

      testWidgets(
        "when picked: is typed, which stands far along the picker's line 13, "
        'then that line shows it whole.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await typeInReviewFind(tester, 'picked:');

          expect(showsFound(tester, 'picked:'), isTrue);
        },
      );

      testWidgets(
        "when a symbol's name, ModelPicker, is typed, "
        'then the symbol is listed first, and the lines that hold its name after it, with no # typed.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await typeInReviewFind(tester, 'ModelPicker');

          expect(foundInReview(tester), [
            'SYMBOLS',
            '[ModelPicker]',
            'IN FILES',
            'class [ModelPicker] extends ConsumerWidget {',
            'const [ModelPicker]({super.key});',
          ]);
        },
      );

      testWidgets('when words of your note, return before, are typed, '
          'then its thread is listed.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await typeInReviewFind(tester, 'return before');

        expect(foundInReview(tester), ['THREADS', 'Lines 42–43 · picker.dart']);
      });

      testWidgets('when words that nothing holds are typed, '
          'then the list says No results.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await typeInReviewFind(tester, 'lantern');

        expect(foundInReview(tester), isEmpty);
        expect(inReviewFind(find.text('No results')), findsOneWidget);
      });

      testWidgets(
        'when a word of a changed line, keep, is typed and its line tapped, '
        'then the code stands at that line, and the list is gone.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'keep');

          await tapFound(tester, '_keep(model);');

          expect(codeShows('_keep(model);'), isTrue);
          expect(reviewFind, findsNothing);
        },
      );

      testWidgets(
        'when words of a line folded between its changes, line 20, are typed and that line tapped, '
        'then the code stands at that line, unfolded.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'line 20');

          await tapFound(tester, "// The picker's line 20.");
          // Its fold opens, then the code goes to it.
          await letPageSettle(tester);

          expect(codeShows("// The picker's line 20."), isTrue);
        },
      );

      testWidgets(
        'when what pick finds is scrolled on a short phone and a line in sight tapped, then Back, the line tapped again, and Back, '
        'then the list stands scrolled where you left it, your words in it.',
        (tester) async {
          await openReviewOnPhone(tester, backend, size: const Size(412, 600));
          await typeInReviewFind(tester, 'pick');
          await tester.drag(foundRow('pick'), const Offset(0, -240));
          await letPageSettle(tester);
          final left = foundInSight(tester);
          const line = "// The picker's line 4.";

          await tapFound(tester, line);
          final opened = reviewFind.evaluate().isEmpty;
          await goBack(tester);
          final once = foundInSight(tester);
          await tapFound(tester, line);
          await goBack(tester);

          expect(left.map((row) => row.$1), isNot(contains('pick')));
          expect(left.map((row) => row.$1), contains(line));
          expect(opened, isTrue);
          expect(once, left);
          expect(foundInSight(tester), left);
          expect(wordsInReviewFind(tester), 'pick');
        },
      );

      testWidgets(
        "when the picker is opened, the bar's Threads tapped, and a line of the picker that Find found over it tapped, "
        'then the code stands at that line, and the list is gone.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          await tester.tap(phoneThreads);
          await letPageSettle(tester);
          await typeInReviewFind(tester, 'keep');

          await tapFound(tester, '_keep(model);');

          expect(reviewFind, findsNothing);
          expect(codeShows('_keep(model);'), isTrue);
        },
      );

      testWidgets('when the thread it found is tapped, '
          'then the sheet holds that thread.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await typeInReviewFind(tester, 'return before');

        await tapFound(tester, 'Lines 42–43 · picker.dart');

        expect(
          tester
              .widget<SheetThread>(inReviewSheet(find.byType(SheetThread)))
              .note,
          'n1',
        );
      });

      testWidgets(
        'when the thread it found is tapped, then Back, '
        'then the sheet is gone, and the list stands with your words in it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'return before');
          await tapFound(tester, 'Lines 42–43 · picker.dart');

          await goBack(tester);

          expect(inReviewSheet(find.byType(SheetThread)), findsNothing);
          expect(wordsInReviewFind(tester), 'return before');
          expect(foundInReview(tester), [
            'THREADS',
            'Lines 42–43 · picker.dart',
          ]);
        },
      );

      testWidgets(
        'when the thread it found is tapped, then ‹ Threads, '
        "then the list stands on all the review's threads, Find's words cleared.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'return before');
          await tapFound(tester, 'Lines 42–43 · picker.dart');

          await tester.tap(
            inReviewSheet(find.bySemanticsLabel('Back to the threads')),
          );
          await letPageSettle(tester);

          expect(wordsInReviewFind(tester), isEmpty);
          expect(reviewList, findsOneWidget);
        },
      );

      testWidgets(
        "when the symbol ModelPicker is tapped, in the file the review doesn't change, "
        "then the sheet shows that file's lines, its own among them.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'ModelPicker');

          await tapFound(tester, 'ModelPicker');

          expect([
            for (final line in tester.widgetList<ReviewPeekLine>(
              descendant(
                of: peekInSheet,
                matching: find.byType(ReviewPeekLine),
              ),
            ))
              line.text,
          ], ReviewPage.modelPickerAtHead);
        },
      );

      testWidgets(
        "when the symbol ModelPicker is tapped, in the file the review doesn't change, then Back, "
        'then the sheet is gone, and the list stands with your words in it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'ModelPicker');
          await tapFound(tester, 'ModelPicker');

          await goBack(tester);

          expect(peekInSheet, findsNothing);
          expect(wordsInReviewFind(tester), 'ModelPicker');
        },
      );

      testWidgets(
        "when the picker is opened, the bar's Threads tapped, words typed over its code, then Back, "
        'then Find is empty, and the list still stands.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          await tester.tap(phoneThreads);
          await letPageSettle(tester);
          await typeInReviewFind(tester, 'picker_test');

          await goBack(tester);

          expect(wordsInReviewFind(tester), isEmpty);
          expect(reviewList, findsOneWidget);
        },
      );

      testWidgets(
        "when the picker is opened, the bar's Threads tapped, and ModelPicker opened from Find over its code, then Back four times, "
        'then each step goes up one: the peek, the words, the list over the code, and the code.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          await tester.tap(phoneThreads);
          await letPageSettle(tester);
          await typeInReviewFind(tester, 'ModelPicker');
          await tapFound(tester, 'ModelPicker');

          await goBack(tester);
          final words = wordsInReviewFind(tester);
          await goBack(tester);
          final cleared = wordsInReviewFind(tester);
          await goBack(tester);
          final code = (
            list: reviewFind.evaluate().length,
            code: phoneCode.evaluate().length,
          );
          await goBack(tester);

          expect((words, cleared), ('ModelPicker', ''));
          expect(code, (list: 0, code: 1));
          expect(reviewList, findsOneWidget);
          expect(phoneCode, findsNothing);
        },
      );

      testWidgets("when words are typed, then the bar's Threads is tapped, "
          "then the list stands on the review's threads, Find empty.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await typeInReviewFind(tester, 'picker_test');

        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        expect(wordsInReviewFind(tester), isEmpty);
        expect(reviewList, findsOneWidget);
      });

      testWidgets(
        "when words are typed, and the search for symbols fails, "
        "then the files stand all the same, over why the symbols couldn't be looked for.",
        (tester) async {
          final search = Completer<void>();
          backend.reviewSymbolsHeld = search.future;
          await openReviewOnPhone(tester, backend);
          await tester.enterText(reviewFindBox, 'picker_test');
          await tester.pump();

          search.completeError(
            const Refused('the language server stopped', passes: true),
          );
          await letPageSettle(tester);

          expect(
            foundInReview(tester),
            containsAllInOrder(['SYMBOLS', 'FILES', '[picker_test].dart']),
          );
          expect(
            inReviewFind(find.textContaining("Couldn't look for symbols")),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when a file it found is tapped while the review's code is still being read, and the code then comes, "
        'then the code of that file shows.',
        (tester) async {
          final reading = Completer<void>();
          backend.reviewLinesHeld = reading.future;
          await openReviewOnPhone(tester, backend);
          await typeInReviewFind(tester, 'keep');
          await tapFound(tester, '_keep(model);');

          reading.complete();
          await letPageSettle(tester);

          expect(codeShows('_keep(model);'), isTrue);
        },
      );
    },
  );

  group(
    "Given the picker's review open on the phone at the picker, Since your review showing the second commit's changes over it, and your note on the picker's lines 42 to 43,",
    () {
      /// Opens the review at the picker, then its Since your review from the
      /// list over it, and the list over that, [words] in its Find.
      Future<void> findOverSince(WidgetTester tester, String words) async {
        await openReviewOnPhone(
          tester,
          pickerBackend(since: [ReviewPage.second]),
        );
        await openOnPhone(tester, 'picker.dart');
        await tester.tap(phoneThreads);
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('Since your review')));
        await letPageSettle(tester);
        await tester.tap(phoneThreads);
        await letPageSettle(tester);
        await typeInReviewFind(tester, words);
      }

      testWidgets('when Find opens your note from the list over it, then Back, '
          'then the list stands with your words in it, and what they found.', (
        tester,
      ) async {
        await findOverSince(tester, 'return before');
        await tapFound(tester, 'Lines 42–43 · picker.dart');

        await goBack(tester);

        expect(inReviewSheet(find.byType(SheetThread)), findsNothing);
        expect(wordsInReviewFind(tester), 'return before');
        expect(foundInReview(tester), ['THREADS', 'Lines 42–43 · picker.dart']);
      });

      testWidgets(
        'when Find opens a line of its changes from the list over it, then Back, '
        'then the list stands with your words in it, and what they found.',
        (tester) async {
          await findOverSince(tester, 'state = model');
          await tapFound(tester, 'state = model;');

          await goBack(tester);

          expect(wordsInReviewFind(tester), 'state = model');
          expect(foundInReview(tester), ['IN FILES', '[state = model];']);
        },
      );
    },
  );

  group(
    "Given the picker's review on a tablet with a keyboard attached, the picker open over its list,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerBackend());

      Future<void> openPicker(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend, size: tablet);
        await openOnPhone(tester, 'picker.dart');
      }

      testWidgets('when Ctrl+F is pressed, '
          "then the review's Find stands with the cursor in it (A658, A660).", (
        tester,
      ) async {
        await openPicker(tester);

        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);

        expect(findHasKeys(tester, reviewFind), isTrue);
      });

      testWidgets(
        "when Ctrl+F is pressed, another file's name is typed, and that file is tapped, "
        'then its code shows, its list gone from over it (A658, A660).',
        (tester) async {
          await openPicker(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);
          await typeInReviewFind(tester, 'picker_test');
          await tapFound(tester, 'picker_test.dart');

          expect(
            (
              find: reviewFind.evaluate().length,
              code: codeShows('void main() {'),
            ),
            (find: 0, code: true),
          );
        },
      );

      testWidgets(
        'when Ctrl+F and then Escape are pressed, '
        'then the picker shows again, its list gone from over it (A658, A660).',
        (tester) async {
          await openPicker(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);
          await pressKey(tester, LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (
              find: reviewFind.evaluate().length,
              code: codeShows('_keep(model);'),
            ),
            (find: 0, code: true),
          );
        },
      );

      testWidgets(
        "when Ctrl+F is pressed, and then ← in the review's bar, "
        'then the picker shows again, its list gone from over it (A658, A660).',
        (tester) async {
          await openPicker(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);
          await tester.tap(find.bySemanticsLabel('Back').hitTestable());
          await letPageSettle(tester);

          expect(
            (
              find: reviewFind.evaluate().length,
              code: codeShows('_keep(model);'),
            ),
            (find: 0, code: true),
          );
        },
      );

      testWidgets(
        'when a note is written on its line 44, and Ctrl+F is pressed, '
        "then the review's Find has the cursor, with no sheet over it (A658, A660).",
        (tester) async {
          await openPicker(tester);
          await tester.longPress(phoneText('_keep(model);'));
          await letPageSettle(tester);
          await tester.enterText(
            inSheetNote(find.byType(EditableText)),
            'Which model does it keep?',
          );
          await tester.pump();

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);

          expect(
            (
              find: findHasKeys(tester, reviewFind),
              note: inSheetNote(find.byType(EditableText)).evaluate().length,
            ),
            (find: true, note: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review open on a narrow phone with its text at 200 %, and announcement_controller.dart beside it, which declares ReviewAnnouncementController, "
    'when Controller is typed, '
    'then its line shows that word whole.',
    (tester) async {
      const path = 'ruddr_flutter/lib/src/shell/announcement_controller.dart';
      const lines = ['class ReviewAnnouncementController {}'];
      setTextScale(tester, 2);
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(path: ReviewPage.folder),
          worktreeFiles: [
            CodeFiles.dart(path, lines.join('\n'), worktree: ReviewPage.folder),
          ],
          files: {(ReviewPage.id, path, CodeSide.head): lines},
        ),
        size: const Size(360, 800),
      );

      await typeInReviewFind(tester, 'Controller');

      expect(showsFound(tester, 'Controller'), isTrue);
    },
  );

  testWidgets(
    'Given a review of 5,052 files open on the phone, '
    "when a file's name, notes, is typed, "
    'then the first files found stand with the next frame that has their names, while its lines are still looked for.',
    (tester) async {
      await openBigReviewOnPhone(tester, BigReview.backend());

      await tester.enterText(reviewFindBox, 'notes');
      await deliver(tester);

      expect(foundInReview(tester), [
        'FILES',
        for (var each = 0; each < 4; each++) '[notes].md',
      ]);
      await letPageSettle(tester);
    },
  );
}
