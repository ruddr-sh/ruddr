import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart'
    show AttachButton, ImageChip;
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneLine;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;

import '../shell/files_test.dart' show socketPathRows;
import '../shell/review_note_in_sight_test.dart' show helpers, reviewOfLines;
import '../support/app.dart' show findGlyph;
import '../support/begun_in_review.dart';
import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/cut_off.dart' show SendsOnDevice, closeWindow;
import '../support/files_fixtures.dart';
import '../support/images.dart' show GivenImages, fakeClipboard, searchScreen;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_hold_test.dart' show dragOnTo, holdOn, lift;
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;

// Copy in the sheet of the note a finger's lines open on the phone (A657;
// review-phone/p2 A; review.md, *On the phone: the next change, Copy and
// Find*), in a review, in its History and in Files alike.

/// Holds a finger on [from], drags it on to [to] and lifts it, which opens a
/// note's sheet on those lines.
Future<void> noteOver(WidgetTester tester, Finder from, Finder to) async {
  final finger = await holdOn(tester, from);
  await dragOnTo(tester, finger, to);
  await lift(tester, finger);
}

/// Copy, among what a note's sheet [inSheet] holds.
Finder copyIn(Finder Function(Finder) inSheet) =>
    inSheet(find.byType(CopyButton));

/// Taps [copy], and waits out what that moves.
Future<void> tapCopy(WidgetTester tester, Finder copy) async {
  await tester.tap(copy);
  await letPageSettle(tester);
}

/// Whether the sheet [inSheet] still holds a new note, whose label reads on
/// with the lines it stands on.
bool noteStands(Finder Function(Finder) inSheet) =>
    inSheet(find.bySemanticsLabel(RegExp('^A new note'))).evaluate().isNotEmpty;

/// The phone's code's line [number], as the file open in Files numbers it.
Finder fileLine(int number) => inFileScreen(
  find.byWidgetPredicate(
    (widget) => widget is ReviewPhoneLine && widget.row.line.number == number,
  ),
);

void main() {
  readsSemantics();

  group('Given the review of helpers.dart, 120 lines long, open on the phone,', () {
    testWidgets('when lines 5 to 9 are held and Copy is tapped in their sheet, '
        'then the clipboard holds the five lines, a line break between two.', (
      tester,
    ) async {
      final clipboard = fakeClipboard(tester);
      await openReviewOnPhone(tester, reviewOfLines(120));
      await openOnPhone(tester, 'helpers.dart');

      await noteOver(tester, phoneText('line5'), phoneText('line9'));
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(clipboard.text, 'line5\nline6\nline7\nline8\nline9');
    });

    testWidgets('when lines 5 to 9 are held and Copy is tapped in their sheet, '
        'then the sheet goes, and a toast says 5 lines copied.', (
      tester,
    ) async {
      fakeClipboard(tester);
      await openReviewOnPhone(tester, reviewOfLines(120));
      await openOnPhone(tester, 'helpers.dart');

      await noteOver(tester, phoneText('line5'), phoneText('line9'));
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(
        (
          note: noteStands(inReviewSheet),
          toasts: inMenuToast(find.text('5 lines copied')).evaluate().length,
        ),
        (note: false, toasts: 1),
      );
    });

    testWidgets('when line 5 alone is held and Copy is tapped in its sheet, '
        'then the clipboard holds that line, and a toast says 1 line copied.', (
      tester,
    ) async {
      final clipboard = fakeClipboard(tester);
      await openReviewOnPhone(tester, reviewOfLines(120));
      await openOnPhone(tester, 'helpers.dart');

      await lift(tester, await holdOn(tester, phoneText('line5')));
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(
        (
          copied: clipboard.text,
          toasts: inMenuToast(find.text('1 line copied')).evaluate().length,
        ),
        (copied: 'line5', toasts: 1),
      );
    });

    testWidgets(
      'when line 5 is held, Why here? is written in its sheet and Copy is tapped, '
      'then the clipboard holds the line, and the sheet stays with those words and no toast.',
      (tester) async {
        final clipboard = fakeClipboard(tester);
        await openReviewOnPhone(tester, reviewOfLines(120));
        await openOnPhone(tester, 'helpers.dart');

        await lift(tester, await holdOn(tester, phoneText('line5')));
        await tester.enterText(
          inReviewSheet(find.byType(EditableText)),
          'Why here?',
        );
        await tester.pump();
        await tapCopy(tester, copyIn(inReviewSheet));

        expect(
          (
            copied: clipboard.text,
            words: tester
                .widget<EditableText>(inReviewSheet(find.byType(EditableText)))
                .controller
                .text,
            toasts: menuToast.evaluate().length,
          ),
          (copied: 'line5', words: 'Why here?', toasts: 0),
        );
      },
    );
  });

  testWidgets(
    'Given the review of helpers.dart open on the phone, whose clipboard takes nothing, '
    'when line 5 is held and Copy is tapped in its sheet, '
    'then the sheet stays, with neither its check nor a toast, and the refusal is reported.',
    (tester) async {
      fakeClipboard(tester).refusal = PlatformException(code: 'too large');
      await openReviewOnPhone(tester, reviewOfLines(120));
      await openOnPhone(tester, 'helpers.dart');

      await lift(tester, await holdOn(tester, phoneText('line5')));
      await tapCopy(tester, copyIn(inReviewSheet));
      final reported = tester.takeException();

      expect(
        (
          note: noteStands(inReviewSheet),
          checks: inReviewSheet(findGlyph(Glyphs.check)).evaluate().length,
          toasts: menuToast.evaluate().length,
          reported: reported is PlatformException,
        ),
        (note: true, checks: 0, toasts: 0, reported: true),
      );
    },
  );

  testWidgets(
    'Given the review of helpers.dart open on the phone, whose picker gives gauge.png, '
    'when line 5 is held, the picture alone is attached in its sheet and Copy is tapped, '
    'then the clipboard holds the line, and the sheet stays with the picture and no toast.',
    (tester) async {
      final clipboard = fakeClipboard(tester);
      await openReviewOnPhone(
        tester,
        reviewOfLines(120),
        overrides: [
          GivenImages(
            files: [
              YourImage(
                name: 'gauge.png',
                bytes: searchScreen(width: 320, height: 160),
              ),
            ],
          ).override,
        ],
      );
      await openOnPhone(tester, 'helpers.dart');

      await lift(tester, await holdOn(tester, phoneText('line5')));
      await tester.tap(inReviewSheet(find.byType(AttachButton)));
      await letPageSettle(tester);
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(
        (
          copied: clipboard.text,
          pictures: tester
              .widgetList<ImageChip>(inReviewSheet(find.byType(ImageChip)))
              .map((chip) => chip.image.name)
              .join(', '),
          toasts: menuToast.evaluate().length,
        ),
        (copied: 'line5', pictures: 'gauge.png', toasts: 0),
      );
    },
  );

  group(
    "Given the review of picker.dart open on the phone, a change with its old line 12 over its new one, and the lines to its next change folded,",
    () {
      testWidgets(
        'when the removed line 12 is held and dragged on to the line added under it, and Copy is tapped, '
        'then the clipboard holds the removed line, which the sheet names.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openReviewOnPhone(tester, ReviewPage.backend());
          await openOnPhone(tester, 'picker.dart');

          await noteOver(
            tester,
            phoneText('return ModelList(models);'),
            phoneText('final picked = ref.watch(pickedProvider);'),
          );
          await tapCopy(tester, copyIn(inReviewSheet));

          expect(clipboard.text, '    return ModelList(models);');
        },
      );

      testWidgets(
        'when line 11 is held and dragged past the removed line to line 13, and Copy is tapped, '
        'then the clipboard holds lines 11 to 13 as the file has them now, with no +, − or number.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openReviewOnPhone(tester, ReviewPage.backend());
          await openOnPhone(tester, 'picker.dart');

          await noteOver(
            tester,
            phoneText('final models = ref.watch(modelsProvider);'),
            phoneText('return ModelList(models, picked: picked);'),
          );
          await tapCopy(tester, copyIn(inReviewSheet));

          expect(
            clipboard.text,
            '    final models = ref.watch(modelsProvider);\n'
            '    final picked = ref.watch(pickedProvider);\n'
            '    return ModelList(models, picked: picked);',
          );
        },
      );

      testWidgets(
        'when line 13 is held and dragged past the fold to line 43, and Copy is tapped, '
        'then the clipboard holds lines 13 to 43, the folded ones among them.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openReviewOnPhone(
            tester,
            ReviewPage.backend()..sendsTexts = true,
          );
          await openOnPhone(tester, 'picker.dart');

          await noteOver(
            tester,
            phoneText('return ModelList(models, picked: picked);'),
            phoneText('state = model;'),
          );
          await tapCopy(tester, copyIn(inReviewSheet));

          expect(
            clipboard.text,
            ReviewPage.pickerAtHead.sublist(12, 43).join('\n'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in its review on the phone, and Ruddr closed, "
    'when a third commit writes that line anew, Ruddr is opened again, and Copy is tapped in the sheet, '
    'then the clipboard holds the line as you read it, which the sheet called outdated.',
    (tester) async {
      final clipboard = fakeClipboard(tester);
      final backend = ReviewPage.backend(review: pickerAtSecond);
      final sends = SendsOnDevice();
      await openRuddrOnReviewOnPhone(tester, backend, sends);
      await openOnPhone(tester, 'picker.dart');
      await lift(tester, await holdOn(tester, phoneText(addedLine42.trim())));
      await tester.enterText(
        inReviewSheet(find.byType(EditableText)),
        'Why here?',
      );
      await tester.pump(const Duration(seconds: 1));
      await closeWindow(tester);

      backend.tellReview(line42Rewritten);
      await openRuddrOnReviewOnPhone(tester, backend, sends);
      await settle(tester);
      final says = saidOn(tester, reviewSheet);
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(
        (says: says, copied: clipboard.text),
        (says: 'picker.dart 42 · outdated', copied: addedLine42),
      );
    },
  );

  testWidgets(
    "Given the review of helpers.dart, two lines long with Windows' line ends, open on the phone, its text not read yet, "
    'when both lines are held and Copy is tapped, '
    'then the clipboard holds them with a plain line break between.',
    (tester) async {
      final clipboard = fakeClipboard(tester);
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: [ReviewPage.addedLines(helpers, 2, end: '\r')],
          ),
        ),
      );
      await openOnPhone(tester, 'helpers.dart');

      await noteOver(tester, phoneLine('line1\r'), phoneLine('line2\r'));
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(clipboard.text, 'line1\nline2');
    },
  );

  group(
    "Given picker.dart open in the review's History on the phone, on its second commit, which put a new line 12 in the old one's place,",
    () {
      Future<void> openPickerInHistory(WidgetTester tester) async {
        await openHistoryOnPhone(
          tester,
          ReviewPage.backend(
            commitDiffs: const [
              ReviewCommitDiff(
                key: ReviewPage.second,
                sha: ReviewPage.second,
                parent: ReviewPage.first,
                files: [
                  ReviewFile(
                    path: ReviewPage.picker,
                    changes: [ReviewPage.pickChange],
                  ),
                ],
              ),
            ],
          ),
        );
        await tester.tap(historyFileRow(ReviewPage.picker));
        await letPageSettle(tester);
      }

      testWidgets('when lines 12 and 13 are held and Copy is tapped, '
          'then the clipboard holds them, and the sheet goes.', (tester) async {
        final clipboard = fakeClipboard(tester);
        await openPickerInHistory(tester);

        await noteOver(
          tester,
          historyLine('    final picked = ref.watch(pickedProvider);'),
          historyLine('    return ModelList(models, picked: picked);'),
        );
        await tapCopy(tester, copyIn(inReviewSheet));

        expect(
          (copied: clipboard.text, note: noteStands(inReviewSheet)),
          (
            copied:
                '    final picked = ref.watch(pickedProvider);\n'
                '    return ModelList(models, picked: picked);',
            note: false,
          ),
        );
      });

      testWidgets('when the line it removed is held and Copy is tapped, '
          'then the clipboard holds that line.', (tester) async {
        final clipboard = fakeClipboard(tester);
        await openPickerInHistory(tester);

        await lift(
          tester,
          await holdOn(tester, historyLine('    return ModelList(models);')),
        );
        await tapCopy(tester, copyIn(inReviewSheet));

        expect(clipboard.text, '    return ModelList(models);');
      });
    },
  );

  testWidgets(
    "Given the review's History open on the phone, on its first commit, which took line 12 out of picker.dart, a file that no longer differs since a later commit put it back, its text not read, "
    'when that line is held and Copy is tapped, '
    'then the clipboard holds it.',
    (tester) async {
      final clipboard = fakeClipboard(tester);
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(files: [ReviewPage.helpersFile]),
          commitDiffs: const [
            ReviewCommitDiff(
              key: ReviewPage.first,
              sha: ReviewPage.first,
              parent: ReviewPage.base,
              files: [
                ReviewFile(
                  path: ReviewPage.picker,
                  changes: [ReviewPage.pickChange],
                ),
              ],
            ),
          ],
        ),
      );
      await tester.tap(inHistory(find.text('Pick a model by its name')));
      await letPageSettle(tester);
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      await lift(
        tester,
        await holdOn(tester, historyLine('    return ModelList(models);')),
      );
      await tapCopy(tester, copyIn(inReviewSheet));

      expect(clipboard.text, '    return ModelList(models);');
    },
  );

  group(
    "Given a file in kestrel's Files on the phone, indented with tabs, its lines ending as Windows ends them and its line 2 longer than the screen is wide,",
    () {
      final long = '\tfinal paths = [${"'a/path/to/read', " * 12}];';

      Future<void> openTabbed(WidgetTester tester) async {
        await showFilesOnPhone(
          tester,
          CodeFiles.backend(
            chats: CodeWork.chats,
            worktrees: CodeFiles.worktrees,
            files: [
              CodeFiles.dart(
                CodeFiles.socketPath,
                'void main() {\r\n$long\r\n\tif (paths.isEmpty) {\r\n\t\treturn;\r\n\t}\r\n}\r\n',
              ),
              for (final file in CodeFiles.files)
                if (file.path != CodeFiles.socketPath) file,
            ],
            tokens: const {},
          ),
        );
        await openInTree(tester, socketPathRows);
      }

      testWidgets(
        'when lines 2 to 5 are held and Copy is tapped, '
        'then the clipboard holds four lines, their tabs as the file has them.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openTabbed(tester);

          await noteOver(tester, fileLine(2), fileLine(5));
          await tapCopy(tester, copyIn(inFileSheet));

          expect(
            clipboard.text,
            '$long\n\tif (paths.isEmpty) {\n\t\treturn;\n\t}',
          );
        },
      );

      testWidgets('when lines 2 to 5 are held and Copy is tapped, '
          'then the sheet goes, and a toast says 4 lines copied.', (
        tester,
      ) async {
        fakeClipboard(tester);
        await openTabbed(tester);

        await noteOver(tester, fileLine(2), fileLine(5));
        await tapCopy(tester, copyIn(inFileSheet));

        expect(
          (
            note: noteStands(inFileSheet),
            toasts: inMenuToast(find.text('4 lines copied')).evaluate().length,
          ),
          (note: false, toasts: 1),
        );
      });

      testWidgets(
        "when line 4 is held, Early return is written as its note's title and Copy is tapped, "
        'then the clipboard holds the line, and the sheet stays with its title.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openTabbed(tester);

          await lift(tester, await holdOn(tester, fileLine(4)));
          await tester.enterText(
            inFileSheet(find.byType(EditableText)).first,
            'Early return',
          );
          await tester.pump();
          await tapCopy(tester, copyIn(inFileSheet));

          expect(
            (
              copied: clipboard.text,
              titles: inFileSheet(find.text('Early return')).evaluate().length,
            ),
            (copied: '\t\treturn;', titles: 1),
          );
        },
      );
    },
  );
}
