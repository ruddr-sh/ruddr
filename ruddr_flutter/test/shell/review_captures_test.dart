import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeFold, CodeFoldAt, ReviewFoldRow;

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/code_cursor.dart' show clickWord;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show historyCode, historyFileRow;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_notes_test.dart' show line44, numberOf;

// Captures of the review beside round 2's states (A101): its chain state,
// given the window, a file in place of a chain; its note state, a new note
// written on lines while another waits to be sent; and its docked state,
// beside the chat and its lines. Beside page 4's peek (A102): a name's
// definition open under its line, the code highlighted.

/// The review as the chain state draws it: the picker's first change
/// reviewed, the second commit since your review, your note on lines 42 to
/// 43 answered by its agent.
FakeBackend chainBackend() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(
      marked: {'c1'},
      seenHead: ReviewPage.first,
      since: [ReviewPage.second],
      pickerGroup: ReviewGroup.waitingOnYou,
    ),
  ),
  view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
);

/// The review given the window, its chain state.
Future<void> showChain(WidgetTester tester) async {
  await startWithReview(tester, chainBackend());
  await openReviewExpanded(tester);
}

/// The review given the window, a new note on line 44 being written while
/// your note on lines 42 to 43 waits to be sent.
Future<void> showNote(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
  );
  await openReviewExpanded(tester);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text('    _keep(model);')));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// The review given the window, the picker's code read by its language,
/// the definition of model, on line 42, open under the line, as page 4's
/// peek draws a definition (A102).
Future<void> showPeek(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf().withCode(
        ReviewPage.picker,
        ReviewPage.pickerCode,
      ),
    ),
  );
  await openReviewExpanded(tester);
  await ctrlClickWord(tester, '    if (model == state) return;', 'model');
}

/// The review docked beside Design pages' chat, its card, a commit's line
/// and your note's line in it.
Future<void> showDocked(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      view: ReviewPage.viewOf([ReviewPage.note]),
      lines: [ReviewPage.noteLine, ReviewPage.commitLine],
    ),
  );
  await openReviewDocked(tester);
}

/// The review given the window, the picker's first change reviewed, its
/// list on [key], as page 4's list draws it (A135): its progress, then the
/// key, Files with each file's lines, or Commits with History, All
/// changes and each commit on two lines.
Future<void> showList(WidgetTester tester, String key) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
    ),
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text(key)));
  await letPageSettle(tester);
}

/// The review given the window, its list on Files, the picker's first
/// change reviewed and its second in front of you, the cursor on that
/// change's first line, which app-implementer's fix landed, as page 72's
/// #code-b draws them: the line between the list and the code, the ring on
/// the change's box, blame in the code's type, the keys even and the pill
/// around its button (review-r5 v2).
Future<void> showFront(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
      blames: {
        ReviewPage.picker: CodeBlame(
          path: ReviewPage.picker,
          head: ReviewPage.second,
          commits: [
            CodeBlameCommit(
              sha: ReviewPage.second,
              at: DateTime(2026, 11, 6, 16, 30),
              subject: 'fix: Keep the picked model once',
              landed: const [
                CodeLanded(unit: 'A47', member: 'app-implementer', round: 1),
              ],
            ),
          ],
          lines: List.filled(ReviewPage.pickerAtHead.length, 0),
        ),
      },
    ),
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Files')));
  await letPageSettle(tester);
  await clickWord(tester, reviewCode, '    state = model;', 'state');
  await letPageSettle(tester);
}

/// The review given the window, its list on Files, the picker's first
/// change reviewed, its texts read, as page 72's #code-b draws its folds:
/// above its first change, between its two, and its end under its last
/// line (A273).
Future<void> showFolds(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
    )..sendsTexts = true,
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Files')));
  await letPageSettle(tester);
}

/// The review given the window, its list on Files, the picker's first
/// change reviewed, its class opening on its line 9, which its language
/// reads as holding its lines 9 to 45, its code read and its texts given,
/// as page 93's #code-e draws its folds.
Future<void> showScopes(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'}))
          .withCode(
            ReviewPage.picker,
            ReviewFileCode(
              head: ReviewPage.pickerCode.head,
              base: ReviewPage.pickerCode.base,
              symbols: ReviewPage.pickerCode.symbols,
              headSymbols: ReviewPage.pickerScopes,
            ),
          ),
      files: {
        (ReviewPage.id, ReviewPage.picker, CodeSide.head):
            ReviewPage.pickerInClass,
      },
    )..sendsTexts = true,
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Files')));
  await letPageSettle(tester);
}

/// The same, the pointer on the fold between the picker's changes, its
/// buttons shown, as page 93's #code-e draws it.
Future<void> showFoldUnderPointer(WidgetTester tester) async {
  await showScopes(tester);
  final mouse = await mouseIn(tester);
  await mouse.moveTo(
    tester.getCenter(
      inReviewCode(
        find.byWidgetPredicate(
          (widget) =>
              widget is ReviewFoldRow &&
              widget.fold is CodeFold &&
              (widget.fold as CodeFold).at == CodeFoldAt.between,
        ),
      ),
    ),
  );
  await letPageSettle(tester);
}

/// The same, the pointer on _keep, on the picker's line 44, as page 93's
/// #code-f draws it, before its card would open.
Future<void> showNameUnderPointer(WidgetTester tester) async {
  await showScopes(tester);
  final mouse = await mouseIn(tester);
  await mouse.moveTo(wordIn(tester, codeTextOf('    _keep(model);'), '_keep'));
  await tester.pump();
}

/// The same, the picker shown whole, as page 72's #code-c draws it.
Future<void> showWhole(WidgetTester tester) async {
  await showFolds(tester);
  await tester.tap(wholeFileButton);
  await letPageSettle(tester);
}

/// The review given the window, sent in stages, All changes shown, the
/// picker's lines and its test's on their way a while, as page 72's
/// #code-d draws lines on their way, and page 93's #code-k the picker's
/// folds, empty until they come.
Future<void> showComing(WidgetTester tester) async {
  final backend =
      ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        )
        ..sendsStaged = true
        ..sendsTexts = true;
  // The picker's lines wait, as it opens on it, and its test's.
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.reviewChangesWait.addAll([held.future, held.future]);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('All changes')));
  await letPageSettle(tester);
  await tester.pump(onItsWayAfter);
  await letPageSettle(tester);
}

/// History in the code's place, the review given the window, its list on
/// Commits (A135's answer 1).
Future<void> showHistory(WidgetTester tester) async {
  await showList(tester, 'Commits');
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
}

/// History in the code's place, the review given the window, its list on
/// Commits, the second commit's picker.dart open under its row, read at
/// the commit with Dart's server's code (page 72's #commits-b; A296).
Future<void> showHistoryFile(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
      commitDiffs: [ReviewPage.secondDiffWhole],
      commitTexts: ReviewPage.secondTexts,
      commitCodes: {
        (ReviewPage.second, ReviewPage.picker): ReviewPage.pickerCode,
      },
    ),
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
  await tester.tap(historyFileRow(ReviewPage.picker));
  await letPageSettle(tester);
}

/// History in the code's place, the review given the window, its list on
/// Commits, the second commit adding helpers.dart, sixty lines long, beside
/// the picker's change, open under its row and scrolled down its lines
/// (page 72's #commits-c; A296).
Future<void> showHistoryScrolled(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
      commitDiffs: [
        ReviewCommitDiff(
          key: ReviewPage.second,
          sha: ReviewPage.second,
          parent: ReviewPage.first,
          files: [
            ReviewPage.helpersFile,
            ReviewPage.secondDiffWhole.files.first,
          ],
        ),
      ],
      commitTexts: ReviewPage.secondTexts,
    ),
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
  await tester.tap(historyFileRow(ReviewPage.helpersFile.path));
  await letPageSettle(tester);
  codeScrollIn(tester, historyCode).jumpTo(400);
  await letPageSettle(tester);
}

/// The review given the window, the mouse resting on line 44's number,
/// around the picker's second change, its ground and its + showing, as page
/// 93's #code-d draws a line under the pointer (A358).
Future<void> showUnderPointer(WidgetTester tester) async {
  await startWithReview(tester, ReviewPage.backend());
  await openReviewExpanded(tester);
  final mouse = await mouseIn(tester);
  await mouse.moveTo(numberOf(tester, line44));
  await letPageSettle(tester);
}

/// PR #212's review given the window, your note on lines 42 to 43
/// waiting to be sent, and a new note begun on line 44 by a click with
/// Ctrl held, a suggestion to change it written in its box, as page 93's
/// `#note-b` draws a note's card (A362); on [comment], Comment clicked on
/// its head (`#note-c`); with [preview], Preview clicked (`#note-d`).
Future<void> showNoteCard(
  WidgetTester tester, {
  bool comment = false,
  bool preview = false,
}) async {
  await startWithReview(
    tester,
    PullReview.backend(
      thread: [ReviewPage.note],
      github: PullReview.githubOf(threads: const []),
    ),
  );
  await openReviewOnFile(tester, 'picker.dart');
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text(line44)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
  final card = inReview(find.bySemanticsLabel(RegExp('^A new note')));
  if (comment) {
    await tester.tap(find.descendant(of: card, matching: find.text('Comment')));
    await letPageSettle(tester);
  }
  await tester.enterText(
    find.descendant(of: card, matching: find.byType(EditableText)),
    'Only once it changed:\n```suggestion\n    if (model != state) _keep(model);\n```',
  );
  await letPageSettle(tester);
  if (preview) {
    await tester.tap(
      find.descendant(of: card, matching: find.bySemanticsLabel('Preview')),
    );
    await letPageSettle(tester);
  }
}

void main() {
  readsSemantics();

  testWidgets(
    "Given History in the code's place, the review given the window, the second commit's picker.dart open under its row, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHistoryFile(tester);

      final size = await captureWindow(tester, 'review-history-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given History in the code's place, the review given the window, the second commit's picker.dart open under its row, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHistoryFile(tester);

      final size = await captureWindow(tester, 'review-history-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given History in the code's place, the review given the window, the second commit's helpers.dart open under its row and scrolled down its lines, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHistoryScrolled(tester);

      final size = await captureWindow(tester, 'review-history-scrolled.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given History in the code's place, the review given the window, the second commit's helpers.dart open under its row and scrolled down its lines, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHistoryScrolled(tester);

      final size = await captureWindow(tester, 'review-history-scrolled.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its list on Files as page 4 draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showList(tester, 'Files');

      final size = await captureWindow(tester, 'review-list-files.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its list on Files as page 4 draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showList(tester, 'Files');

      final size = await captureWindow(tester, 'review-list-files.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed and its second in front of you, the cursor on its first line, as page 72's #code-b draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFront(tester);

      final size = await captureWindow(tester, 'review-code-front.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed and its second in front of you, the cursor on its first line, as page 72's #code-b draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFront(tester);

      final size = await captureWindow(tester, 'review-code-front.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its lines folded above its first change and between its two, its end under its last line, as page 72's #code-b draws them, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFolds(tester);

      final size = await captureWindow(tester, 'review-code-folds.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its lines folded above its first change and between its two, its end under its last line, as page 72's #code-b draws them, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFolds(tester);

      final size = await captureWindow(tester, 'review-code-folds.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its class opening on its line 9, the pointer on the fold between its changes, its buttons shown, as page 93's #code-e draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFoldUnderPointer(tester);

      final size = await captureWindow(
        tester,
        'review-code-fold-pointer.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its class opening on its line 9, the pointer on the fold between its changes, its buttons shown, as page 93's #code-e draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFoldUnderPointer(tester);

      final size = await captureWindow(tester, 'review-code-fold-pointer.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its class opening on its line 9, the pointer on _keep on its line 44, as page 93's #code-f draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNameUnderPointer(tester);

      final size = await captureWindow(
        tester,
        'review-code-name-pointer.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its class opening on its line 9, the pointer on _keep on its line 44, as page 93's #code-f draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNameUnderPointer(tester);

      final size = await captureWindow(tester, 'review-code-name-pointer.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the picker shown whole, as page 72's #code-c draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWhole(tester);

      final size = await captureWindow(tester, 'review-code-whole.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the picker shown whole, as page 72's #code-c draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showWhole(tester);

      final size = await captureWindow(tester, 'review-code-whole.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, All changes shown, the picker's lines and its test's on their way a while, as page 72's #code-d draws them, the picker's folds empty as page 93's #code-k draws them, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showComing(tester);

      final size = await captureWindow(tester, 'review-code-coming.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, All changes shown, the picker's lines and its test's on their way a while, as page 72's #code-d draws them, the picker's folds empty as page 93's #code-k draws them, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showComing(tester);

      final size = await captureWindow(tester, 'review-code-coming.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its list on Commits as page 4 draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showList(tester, 'Commits');

      final size = await captureWindow(tester, 'review-list-commits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, its list on Commits as page 4 draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showList(tester, 'Commits');

      final size = await captureWindow(tester, 'review-list-commits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given History in the code's place, the review given the window, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHistory(tester);

      final size = await captureWindow(tester, 'review-history.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given History in the code's place, the review given the window, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHistory(tester);

      final size = await captureWindow(tester, 'review-history.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window as the chain state draws it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showChain(tester);

      final size = await captureWindow(tester, 'review-chain.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window as the chain state draws it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showChain(tester);

      final size = await captureWindow(tester, 'review-chain.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new note being written on the review given the window, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester);

      final size = await captureWindow(tester, 'review-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new note being written on the review given the window, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNote(tester);

      final size = await captureWindow(tester, 'review-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside the chat and its lines, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDocked(tester);

      final size = await captureWindow(tester, 'review-docked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside the chat and its lines, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDocked(tester);

      final size = await captureWindow(tester, 'review-docked.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a definition open under the line that names it, its code highlighted, as page 4’s peek draws it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPeek(tester);

      final size = await captureWindow(tester, 'review-peek.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a definition open under the line that names it, its code highlighted, as page 4’s peek draws it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPeek(tester);

      final size = await captureWindow(tester, 'review-peek.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the mouse resting on line 44's number, as page 93's #code-d draws a line under the pointer, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showUnderPointer(tester);

      final size = await captureWindow(tester, 'review-code-pointer.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the mouse resting on line 44's number, as page 93's #code-d draws a line under the pointer, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showUnderPointer(tester);

      final size = await captureWindow(tester, 'review-code-pointer.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 holding a suggestion, as page 93's #note-b draws a note's card, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoteCard(tester);

      final size = await captureWindow(tester, 'review-note-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 holding a suggestion, as page 93's #note-b draws a note's card, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoteCard(tester);

      final size = await captureWindow(tester, 'review-note-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 on Comment holding a suggestion, as page 93's #note-c draws a comment under a note, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoteCard(tester, comment: true);

      final size = await captureWindow(tester, 'review-note-comment.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 on Comment holding a suggestion, as page 93's #note-c draws a comment under a note, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoteCard(tester, comment: true);

      final size = await captureWindow(tester, 'review-note-comment.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 holding a suggestion, Preview pressed, as page 93's #note-d draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoteCard(tester, preview: true);

      final size = await captureWindow(tester, 'review-note-preview.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on lines 42 to 43 waiting, and a new note on line 44 holding a suggestion, Preview pressed, as page 93's #note-d draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoteCard(tester, preview: true);

      final size = await captureWindow(tester, 'review-note-preview.dark');

      expect(size, desktopDrawing);
    },
  );
}
