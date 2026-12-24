import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../shell/review_note_in_sight_test.dart' show noteOnLine, reviewOfLines;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// On the phone, a note's box and a thread's reply stand in the sheet, over
// the keyboard: the lines they're on come up above it, on a file's last
// lines too, in a review and in Files (L617). The desktop's box stands in
// the code, test/shell/review_note_in_sight_test.dart.

/// How tall the phone's keyboard comes up.
const keyboard = 336.0;

/// The phone's code, a review's or a file's.
Finder get phoneCode => find.byType(ReviewPhoneCode);

/// The line of the phone's code reading [text].
Finder lineReading(String text) =>
    find.descendant(of: phoneCode, matching: lineTextReading(text));

/// The sheet over it.
Finder get theSheet => find.bySemanticsLabel("The page's sheet");

/// Opens the review of helpers.dart, [count] lines long, on the phone, its
/// code at its foot, your note on its last line when [noted].
Future<void> openAtFoot(
  WidgetTester tester,
  int count, {
  bool noted = false,
}) async {
  await openReviewOnPhone(
    tester,
    reviewOfLines(count, notes: [if (noted) noteOnLine(count)]),
  );
  await openOnPhone(tester, 'helpers.dart');
  await takeCodeInToFoot(tester, phoneCode);
}

/// Long presses [line], which begins a note on it, and waits out what that
/// moves.
Future<void> beginNoteOn(WidgetTester tester, Finder line) async {
  await tester.longPress(line);
  await letPageSettle(tester);
}

/// The keyboard comes up, and what that moves is waited out.
Future<void> keyboardComesUp(WidgetTester tester) async {
  await raiseKeyboard(tester, keyboard);
  await letPageSettle(tester);
}

/// Whether [line] stands whole in the code's view, above the sheet, and the
/// sheet over the keyboard, [up] tall.
({bool lineAbove, bool overKeyboard}) standsOf(
  WidgetTester tester,
  Finder line, {
  required double up,
}) {
  final on = tester.getRect(line);
  final sheet = tester.getRect(theSheet);
  return (
    lineAbove:
        on.bottom <= sheet.top + .5 && on.top >= tester.getRect(phoneCode).top,
    overKeyboard: sheet.bottom <= phoneDrawing.height - up,
  );
}

void main() {
  readsSemantics();

  group(
    'Given the review of helpers.dart, sixty lines long, open on the phone, its code at its foot,',
    () {
      testWidgets('when a note is begun on its last line, '
          'then the line stands above the sheet.', (tester) async {
        await openAtFoot(tester, 60);

        await beginNoteOn(tester, lineReading('line60'));

        expect(standsOf(tester, lineReading('line60'), up: 0), (
          lineAbove: true,
          overKeyboard: true,
        ));
      });

      testWidgets(
        'when a note is begun on its last line and the keyboard comes up, '
        'then the line stands above the sheet, the sheet over the keyboard.',
        (tester) async {
          await openAtFoot(tester, 60);
          await beginNoteOn(tester, lineReading('line60'));

          await keyboardComesUp(tester);

          expect(standsOf(tester, lineReading('line60'), up: keyboard), (
            lineAbove: true,
            overKeyboard: true,
          ));
        },
      );

      testWidgets(
        'when a note is begun on its last line, the keyboard comes up, and four lines are written, '
        'then the line stands above the sheet that grew with them.',
        (tester) async {
          await openAtFoot(tester, 60);
          await beginNoteOn(tester, lineReading('line60'));
          await keyboardComesUp(tester);

          await tester.enterText(
            inReviewSheet(find.byType(EditableText)),
            'One\ntwo\nthree\nfour',
          );
          await letPageSettle(tester);

          expect(standsOf(tester, lineReading('line60'), up: keyboard), (
            lineAbove: true,
            overKeyboard: true,
          ));
        },
      );

      testWidgets(
        'when a note is begun on its last line, the keyboard comes up, your finger scrolls the code back 100 px, and four lines are written, '
        'then the code stays where your finger left it.',
        (tester) async {
          await openAtFoot(tester, 60);
          await beginNoteOn(tester, lineReading('line60'));
          await keyboardComesUp(tester);
          await tester.dragFrom(
            tester.getTopLeft(phoneCode) + const Offset(200, 60),
            const Offset(0, 100),
          );
          await letPageSettle(tester);
          final left = codeScrollIn(tester, phoneCode).pixels;

          await tester.enterText(
            inReviewSheet(find.byType(EditableText)),
            'One\ntwo\nthree\nfour',
          );
          await letPageSettle(tester);

          expect(codeScrollIn(tester, phoneCode).pixels, left);
        },
      );
    },
  );

  testWidgets(
    'Given the review of helpers.dart, thirty lines long, shorter than its view, open on the phone, '
    'when a note is begun on its last line and the keyboard comes up, '
    'then the line stands above the sheet, the sheet over the keyboard.',
    (tester) async {
      await openAtFoot(tester, 30);
      await beginNoteOn(tester, lineReading('line30'));

      await keyboardComesUp(tester);

      expect(standsOf(tester, lineReading('line30'), up: keyboard), (
        lineAbove: true,
        overKeyboard: true,
      ));
    },
  );

  testWidgets(
    'Given the review of helpers.dart, sixty lines long, open on the phone, its code at its foot, your note on its last line open in the sheet, '
    'when its box is tapped and the keyboard comes up, '
    'then the line stands above the sheet, the sheet over the keyboard.',
    (tester) async {
      await openAtFoot(tester, 60, noted: true);
      await tester.tap(lineReading('line60'));
      await letPageSettle(tester);

      await tester.tap(inReviewSheet(find.byType(EditableText)));
      await keyboardComesUp(tester);

      expect(standsOf(tester, lineReading('line60'), up: keyboard), (
        lineAbove: true,
        overKeyboard: true,
      ));
    },
  );

  testWidgets(
    "Given a file of sixty lines open in kestrel's Files on the phone, its code at its foot, "
    'when a note is begun on its last line and the keyboard comes up, '
    'then the line stands above the sheet, the sheet over the keyboard.',
    (tester) async {
      await showFilesOnPhone(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(
              CodeFiles.socketPath,
              [for (var n = 1; n <= 60; n++) 'f$n();'].join('\n'),
            ),
          ],
        ),
      );
      await openFileInFiles(tester, CodeFiles.socketPath);
      await takeCodeInToFoot(tester, phoneCode);
      await beginNoteOn(tester, inFileScreen(lineReading('f60();')));

      await keyboardComesUp(tester);

      expect(standsOf(tester, lineReading('f60();'), up: keyboard), (
        lineAbove: true,
        overKeyboard: true,
      ));
    },
  );
}
