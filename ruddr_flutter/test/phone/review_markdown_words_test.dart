import 'package:flutter/gestures.dart'
    show kDoubleTapMinTime, kDoubleTapTimeout;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, SheetThread;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsOnPhoneLabel;

import '../support/images.dart' show fakeClipboard;
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/selection.dart' show inMenu, toolbarLabels;
import '../support/semantics.dart';
import 'review_note_card_test.dart' show inSheetNote;

// Words you select on a Markdown file's page in a review on the phone, by a
// double tap, with Android's handles (A706; review.md, *A Markdown file reads as
// its page*). A long press stays the note on its block
// (test/phone/review_markdown_test.dart); the desktop's are in
// test/shell/review_markdown_words_test.dart.

const _hourly = 'A copy is kept every hour.';

/// docs/backups.md, night on its line 3 replaced by hour.
const _changed = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\nA copy is kept every night.\n',
  now: '# Backups\n\n$_hourly\n',
);

/// Double-taps [word] of its line 3, and waits out what that moves.
Future<void> _doubleTap(WidgetTester tester, String word) async {
  final at = middleOnPage(tester, _hourly, word);
  await tester.tapAt(at);
  await tester.pump(kDoubleTapMinTime);
  await tester.tapAt(at);
  await letPageSettle(tester);
}

/// Writes [words] in the new note's box on the sheet.
Future<void> _writeOnSheet(WidgetTester tester, String words) async {
  await tester.enterText(inSheetNote(find.byType(EditableText)), words);
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's review open on the phone, docs/backups.md with night on its line 3 replaced by hour,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_changed));

      testWidgets(
        'when the file is opened and copy on line 3 is double-tapped, '
        'then its toolbar offers Note first, then Copy, and no Select all.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await _doubleTap(tester, 'copy');

          final labels = toolbarLabels(tester);
          expect(
            (
              first: labels.take(2).join(', '),
              all: labels.contains('Select all'),
            ),
            (first: '$noteWordsOnPhoneLabel, Copy', all: false),
          );
        },
      );

      testWidgets(
        'when the file is opened, copy on line 3 is double-tapped and Copy is tapped, '
        'then copy is copied.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await _doubleTap(tester, 'copy');
          await tester.tap(inMenu('Copy'));
          await letPageSettle(tester);

          expect(clipboard.text, 'copy');
        },
      );

      testWidgets(
        'when the file is opened, copy on line 3 is double-tapped and Note is tapped, '
        'then a new note on copy opens on the sheet, the word marked.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await _doubleTap(tester, 'copy');
          await tester.tap(inMenu(noteWordsOnPhoneLabel));
          await letPageSettle(tester);

          expect(
            (
              on: inSheetNote(find.text('On “copy”')).evaluate().length,
              copy: isMarkedOnPage(tester, _hourly, 'copy'),
              kept: isMarkedOnPage(tester, _hourly, 'kept'),
            ),
            (on: 1, copy: true, kept: false),
          );
        },
      );
      testWidgets(
        'when the file is opened, copy on line 3 is double-tapped, Note is tapped, and "Where?" is written and sent, '
        "then the note goes on line 3 at the review's head, on copy.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await _doubleTap(tester, 'copy');
          await tester.tap(inMenu(noteWordsOnPhoneLabel));
          await letPageSettle(tester);
          await _writeOnSheet(tester, 'Where?');
          await tester.tap(inSheetNote(find.text('Add note')));
          await letPageSettle(tester);

          final (_, note) = backend.pageNotes.single;
          expect(
            (path: note.path, at: note.address, words: note.quoted?.text),
            (
              path: '${BackupsPage.path}:3',
              at: ReviewPage.second,
              words: 'copy',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a pull request's review open on the phone, docs/backups.md with night on its line 3 replaced by hour, "
    'when the file is opened, copy on line 3 is double-tapped, Note and then Comment are tapped, and "Where?" is written and sent as a single comment, '
    'then the comment goes to GitHub on line 3.',
    (tester) async {
      final backend = markdownReview(_changed, onGitHub: const []);
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'backups.md');

      await _doubleTap(tester, 'copy');
      await tester.tap(inMenu(noteWordsOnPhoneLabel));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);
      await _writeOnSheet(tester, 'Where?');
      await tester.tap(inSheetNote(find.text('Add single comment')));
      await letPageSettle(tester);

      expect(
        [
          for (final (_, path, _, words, :now) in backend.reviewLineComments)
            '$path $words $now',
        ],
        ['${BackupsPage.path}:3 Where? true'],
      );
    },
  );

  testWidgets(
    "Given a pull request's review open on the phone, tvaldez's thread on GitHub on line 3 of docs/backups.md, "
    'when the file is opened and copy on line 3 is double-tapped, '
    'then the toolbar offers Note on it, and the thread stays closed.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview(
          _changed,
          onGitHub: [gitHubOnBackups(3, side: CodeSide.head)],
        ),
      );
      await openOnPhone(tester, 'backups.md');

      await _doubleTap(tester, 'copy');

      expect(
        (
          note: toolbarLabels(tester).contains(noteWordsOnPhoneLabel),
          thread: inReviewSheet(
            find.textContaining('Is this still so?', findRichText: true),
          ).evaluate().length,
        ),
        (note: true, thread: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, your note on line 3 of docs/backups.md, "
    "when All changes is opened, the paragraph is tapped, and before a second tap could come a finger drags the code by its file's head, "
    "then the note's thread stays closed.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview(_changed, notes: [noteOnBackups('3')]),
      );
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);

      await tester.tap(pageBlock(_hourly));
      await tester.pump(kDoubleTapMinTime);
      await tester.drag(
        phoneFileHeadAt(BackupsPage.path),
        const Offset(0, -40),
      );
      await tester.pump(kDoubleTapTimeout);
      await letPageSettle(tester);

      expect(inReviewSheet(find.byType(SheetThread)), findsNothing);
    },
  );

  group(
    "Given kestrel's review open on the phone, your note on the word copy of line 3 of docs/backups.md,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(
          _changed,
          notes: [
            noteOnBackups(
              '3',
              quoted: const QuotedWords(text: 'copy', start: 2),
            ),
          ],
          folder: ReviewPage.folder,
        ),
      );

      testWidgets('when the file is opened and the paragraph is tapped, '
          'then its thread opens on the sheet, on copy, the word marked.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'backups.md');

        await tapBlockOnPhone(tester, _hourly);

        expect(
          (
            on: inReviewSheet(
              find.textContaining('On “copy”'),
            ).evaluate().length,
            copy: isMarkedOnPage(tester, _hourly, 'copy'),
          ),
          (on: 1, copy: true),
        );
      });

      testWidgets("when Threads is tapped in the review's list, "
          'then the note is listed on line 3 of backups.md.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(inReviewList(find.text('Threads')));
        await letPageSettle(tester);

        expect(
          inReviewList(
            find.bySemanticsLabel('Line 3, backups.md'),
          ).evaluate().length,
          1,
        );
      });

      testWidgets('when how long is typed in Find, which the note says, '
          'then the note is listed under Threads, on line 3 of backups.md.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await typeInReviewFind(tester, 'how long');

        expect(foundInReview(tester), ['THREADS', 'Line 3 · backups.md']);
      });
    },
  );
}
