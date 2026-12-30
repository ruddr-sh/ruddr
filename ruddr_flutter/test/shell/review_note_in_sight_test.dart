import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;

import '../support/files_fixtures.dart';
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show ctrlClickLine, showKestrelFiles;
import 'review_notes_test.dart' show ctrlClick, dragGutter, newNote;
import 'review_threads_stand_test.dart' show inCard;

// A note's box opens whole in sight over the pill at the code's foot, on a
// file's last lines too, and stays so as it grows with your words, the lines
// it's on in sight above it; and so does a thread there once you reply in it
// (L617). The phone's are in test/phone/note_lines_in_sight_test.dart.

const helpers = 'ruddr_flutter/lib/src/shell/helpers.dart';

/// The review of [helpers] alone, added with [count] lines, `line1` to its
/// last, with [notes] on it.
FakeBackend reviewOfLines(int count, {List<PageEntry> notes = const []}) =>
    ReviewPage.backend(
      view: ReviewPage.viewOf(notes),
      review: ReviewPage.reviewOf(
        files: [ReviewPage.addedLines(helpers, count)],
      ),
    );

/// Your note [id] on line [line] of [helpers].
PageEntry noteOnLine(int line, {String id = 'n1'}) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 50),
  id: id,
  note: id,
  words: 'Keep these together?',
  path: '$helpers:$line',
  text: 'line$line',
  address: ReviewPage.second,
);

/// Opens the review on [helpers], given a window [size] big, its code at its
/// foot.
Future<void> openAtFoot(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = const Size(1280, 800),
}) async {
  await startWithReview(tester, backend);
  await openReviewOnFile(tester, 'helpers.dart');
  setWindowSize(tester, size);
  await letPageSettle(tester);
  await takeCodeToFoot(tester);
}

/// Writes [words] in the new note's box, and waits out what that moves.
Future<void> writeNote(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(of: newNote, matching: find.byType(EditableText)),
    words,
  );
  await letPageSettle(tester);
}

/// Whether [card] ends over the pill, and the line reading [line] stands in
/// the code's view whole, above it.
({bool overPill, bool lineAbove}) standsOf(
  WidgetTester tester,
  Finder card,
  String line,
) {
  final box = tester.getRect(card);
  final on = tester.getRect(codeLine(line));
  return (
    overPill: box.bottom <= tester.getRect(reviewPill).top,
    lineAbove: on.bottom <= box.top && on.top >= tester.getRect(reviewCode).top,
  );
}

void main() {
  readsSemantics();

  group(
    'Given the review of helpers.dart, sixty lines long, given the window, its code at its foot,',
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewOfLines(60));

      testWidgets('when a note is begun on its last line, '
          'then its box stands whole over the pill, its line above it.', (
        tester,
      ) async {
        await openAtFoot(tester, backend);

        await ctrlClick(tester, 'line60');

        expect(standsOf(tester, newNote, 'line60'), (
          overPill: true,
          lineAbove: true,
        ));
      });

      testWidgets(
        'when a note is begun on its last three lines, '
        'then its box stands whole over the pill, the first of them above it.',
        (tester) async {
          await openAtFoot(tester, backend);

          await dragGutter(tester, 'line58', 'line60');

          expect(standsOf(tester, newNote, 'line58'), (
            overPill: true,
            lineAbove: true,
          ));
        },
      );

      testWidgets(
        'when a note is begun on its last line, '
        'then midway its box is coming into sight, there by motion.md’s limit.',
        (tester) async {
          await openAtFoot(tester, backend);
          final scroll = codeScrollOf(tester);
          final before = scroll.pixels;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tap(codeLine('line60'));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          // Its box built, then the cursor in it, which it comes into sight
          // for.
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = scroll.pixels;
          await tester.pump(motionLimit - midMotion);
          final byLimit = scroll.pixels;
          await letPageSettle(tester);
          final after = scroll.pixels;

          expect(
            (
              moves: midway > before && midway < after,
              there: (byLimit - after).abs() < .5,
            ),
            (moves: true, there: true),
          );
        },
      );

      testWidgets('when a note of twenty lines is written on its last line, '
          'then its box stands whole over the pill, its line above it.', (
        tester,
      ) async {
        await openAtFoot(tester, backend);
        await ctrlClick(tester, 'line60');

        await writeNote(tester, List.filled(20, 'Why?').join('\n'));

        expect(standsOf(tester, newNote, 'line60'), (
          overPill: true,
          lineAbove: true,
        ));
      });

      testWidgets(
        'when a note is begun on its last line, the code scrolled up until its box is out of sight, and a word written, '
        'then its box stands whole over the pill again, its line above it.',
        (tester) async {
          await openAtFoot(tester, backend);
          await ctrlClick(tester, 'line60');
          codeScrollOf(tester).jumpTo(0);
          await letPageSettle(tester);

          tester.testTextInput.enterText('Why?');
          await letPageSettle(tester);

          expect(standsOf(tester, newNote, 'line60'), (
            overPill: true,
            lineAbove: true,
          ));
        },
      );
    },
  );

  testWidgets(
    'Given the review of helpers.dart, twenty-eight lines long, shorter than its view, given the window, '
    'when a note is begun on its last line, '
    'then its box stands whole over the pill, its line above it.',
    (tester) async {
      await openAtFoot(tester, reviewOfLines(28));

      await ctrlClick(tester, 'line28');

      expect(standsOf(tester, newNote, 'line28'), (
        overPill: true,
        lineAbove: true,
      ));
    },
  );

  group(
    "Given the review of helpers.dart, sixty lines long, given the desktop's smallest window, 600 by 480, its code at its foot,",
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewOfLines(60));

      testWidgets('when a note is begun on its last line, '
          'then its box stands whole over the pill, its line above it.', (
        tester,
      ) async {
        await openAtFoot(tester, backend, size: const Size(600, 480));

        await ctrlClick(tester, 'line60');

        expect(standsOf(tester, newNote, 'line60'), (
          overPill: true,
          lineAbove: true,
        ));
      });

      testWidgets(
        'when a note of twenty lines is written on its last line, '
        'then its box, taller than the view, has no scroll of its own, its Add note over the pill (A708).',
        (tester) async {
          await openAtFoot(tester, backend, size: const Size(600, 480));
          await ctrlClick(tester, 'line60');

          await writeNote(tester, List.filled(20, 'Why?').join('\n'));

          final add = tester.getRect(
            find.descendant(of: newNote, matching: find.text('Add note')),
          );
          final field = tester.state<EditableTextState>(
            find.descendant(of: newNote, matching: find.byType(EditableText)),
          );
          expect(
            (
              inside: field.renderEditable.maxScrollExtent,
              add:
                  add.top >= tester.getRect(reviewCodeView).top &&
                  add.bottom <= tester.getRect(reviewPill).top,
            ),
            (inside: 0, add: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of helpers.dart, sixty lines long, given the window, your note on its last line, its card half under the pill, '
    'when its box is clicked, '
    'then its card stands whole over the pill, its line above it.',
    (tester) async {
      await openAtFoot(tester, reviewOfLines(60, notes: [noteOnLine(60)]));
      final card = noteCardOf('n1');
      final scroll = codeScrollOf(tester);
      scroll.jumpTo(
        scroll.pixels -
            (tester.getRect(reviewPill).center.dy -
                tester.getRect(card).bottom),
      );
      await letPageSettle(tester);

      await tester.tap(
        inCard(card, find.text('Write a note for Design pages')),
      );
      await letPageSettle(tester);

      expect(standsOf(tester, card, 'line60'), (
        overPill: true,
        lineAbove: true,
      ));
    },
  );

  testWidgets(
    "Given a file of sixty lines open in kestrel's Files on the desktop, its code at its foot, "
    'when a note is begun on its last line, '
    'then its box stands whole in the margin, inside the code’s height, its line in sight.',
    (tester) async {
      await showKestrelFiles(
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
      final code = inFilesCode(find.byType(ReviewCode));
      await takeCodeInToFoot(tester, code);

      await ctrlClickLine(tester, 'f60();');

      final view = tester.getRect(code);
      final box = tester.getRect(newNoteCard);
      final line = tester.getRect(filesLineText('f60();'));
      expect(
        (
          box: box.top >= view.top && box.bottom <= view.bottom,
          line: line.top >= view.top && line.bottom <= view.bottom,
        ),
        (box: true, line: true),
      );
    },
  );
}
