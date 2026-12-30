import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;

import '../support/begun_rows.dart' show begunElsewhereIn, newNotePlace;
import '../support/go_to.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/keys.dart' show pressKey;
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/selection.dart';
import '../support/semantics.dart';
import 'review_note_card_test.dart'
    show clickInNewNote, newNoteWords, writeInNewNote;
import 'review_notes_test.dart' show newNote;
import 'review_under_pointer_test.dart' show noteOn;

// Words you select on a Markdown file's page in a review, copied and noted (A706;
// review.md, *A Markdown file reads as its page*; docs.md, *A note on words*).
// The phone's are in test/phone/review_markdown_words_test.dart.

const _hourly = 'A copy is kept every hour.';
const _stays = 'It stays here.';

/// docs/backups.md, night on its line 3 replaced by hour, its line 5 as it was.
const _changed = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\nA copy is kept every night.\n\n$_stays\n',
  now: '# Backups\n\n$_hourly\n\n$_stays\n',
);

const _lost = 'A lost server takes its copies with it.';

/// The same with more under it, [_lost] on its line 11, past the lines around
/// the change.
const _changedAndMore = (
  path: BackupsPage.path,
  from: null,
  was:
      '# Backups\n\nA copy is kept every night.\n\n$_stays\n\nTen are kept.\n\n'
      'Each is whole.\n\n$_lost\n',
  now:
      '# Backups\n\n$_hourly\n\n$_stays\n\nTen are kept.\n\n'
      'Each is whole.\n\n$_lost\n',
);

const _old = 'Stop the server and put the copy in place of the database.';
const _new = 'Run kestrel restore, which does it all.';

/// The same with its line 3 rewritten whole.
const _rewritten = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\n$_old\n\n$_stays\n',
  now: '# Backups\n\n$_new\n\n$_stays\n',
);

/// The last note sent: the lines it's on, the commit they're at, and its words.
({String? path, String? at, String? words}) _lastSent(FakeBackend backend) {
  final (_, note) = backend.pageNotes.last;
  return (path: note.path, at: note.address, words: note.quoted?.text);
}

/// Selects the words of line 3 of docs/backups.md [from] one [to] another, and
/// notes them.
Future<void> noteWords(
  WidgetTester tester, {
  required String from,
  required String to,
}) async {
  await dragOnPage(tester, block: _hourly, from: from, to: to);
  await tester.tap(inBar(noteWordsLabel));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's review given the window, docs/backups.md with night on its line 3 replaced by hour, its line 5 as it was,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_changed));

      testWidgets(
        'when a drag of the mouse selects from every to hour on line 3, '
        'then the bar where it lands offers Copy, then Note on these words.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');

          expect(barLabels(tester), ['Copy', noteWordsLabel]);
        },
      );

      testWidgets(
        'when a drag selects from every to hour on line 3 and Copy is clicked in the bar, '
        'then every hour is copied, without night, which went.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');
          await tester.tap(inBar('Copy'));
          await letPageSettle(tester);

          expect(clipboard.text, 'every hour');
        },
      );

      testWidgets(
        'when a drag selects from every to hour on line 3 and Ctrl C is pressed, '
        'then every hour is copied.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

          expect(clipboard.text, 'every hour');
        },
      );

      testWidgets(
        'when a drag selects from every to hour on line 3 and Note on these words is clicked, '
        'then a new note on every hour opens under line 3, those words marked and night not.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');
          await tester.tap(inBar(noteWordsLabel));
          await letPageSettle(tester);

          expect(
            (
              on: find.text('On “every hour”').evaluate().length,
              under: standsBetweenBlocks(
                tester,
                newNote,
                above: _hourly,
                below: _stays,
              ),
              every: isMarkedOnPage(tester, _hourly, 'every'),
              night: isMarkedOnPage(tester, _hourly, 'night'),
              hour: isMarkedOnPage(tester, _hourly, 'hour'),
            ),
            (on: 1, under: true, every: true, night: false, hour: true),
          );
        },
      );

      testWidgets(
        'when a drag selects from hour on line 3 to stays on line 5, Note on these words is clicked, and the note is written and sent, '
        "then it goes on lines 3 to 5 at the review's head, with all those words.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(
            tester,
            block: _hourly,
            from: 'hour',
            toBlock: _stays,
            to: 'stays',
          );
          await tester.tap(inBar(noteWordsLabel));
          await letPageSettle(tester);
          await writeInNewNote(tester, 'Say where here is.');
          await clickInNewNote(tester, 'Add note');

          expect(_lastSent(backend), (
            path: '${BackupsPage.path}:3-5',
            at: ReviewPage.second,
            words: 'hour.\nIt stays',
          ));
        },
      );

      testWidgets(
        'when a drag selects from every to hour on line 3 and hour is clicked with Ctrl held, '
        'then a new note opens on every hour, not on the whole line.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');
          await ctrlClickOnPage(tester, _hourly, 'hour');

          expect(noteOn('every hour'), isTrue);
        },
      );

      testWidgets(
        'when a drag selects up from stays on line 5 to hour on line 3, stays is clicked with Ctrl held, and the note is written and sent, '
        "then it goes on lines 3 to 5 at the review's head, with all those words.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await dragOnPage(
            tester,
            block: _stays,
            from: 'stays',
            toBlock: _hourly,
            to: 'hour',
          );
          await ctrlClickOnPage(tester, _stays, 'stays');
          await writeInNewNote(tester, 'Say where here is.');
          await clickInNewNote(tester, 'Add note');

          expect(_lastSent(backend), (
            path: '${BackupsPage.path}:3-5',
            at: ReviewPage.second,
            words: 'hour.\nIt stays',
          ));
        },
      );

      testWidgets(
        'when copy on line 3 is double-clicked and Copy is clicked in the bar, '
        'then copy alone is copied.',
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await clickAt(
            tester,
            middleOnPage(tester, _hourly, 'copy'),
            times: 2,
          );
          await letPageSettle(tester);
          await tester.tap(inBar('Copy'));
          await letPageSettle(tester);

          expect(clipboard.text, 'copy');
        },
      );

      testWidgets(
        'when a drag of the mouse goes down the gutter from line 3 to line 5, '
        'then a new note opens on lines 3 to 5, and no word is selected.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          final mouse = await tester.startGesture(
            gutterOn(tester, _hourly),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          await mouse.moveTo(gutterOn(tester, _stays));
          await tester.pump();
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (
              on: find.text('On “backups.md 3–5”').evaluate().length,
              bar: barLabels(tester).join(', '),
            ),
            (on: 1, bar: ''),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a pull request's review given the window, docs/backups.md with night on its line 3 replaced by hour, its line 5 as it was, "
    'when words are selected from hour on line 3 to stays on line 5 and noted, Comment is clicked, and "Say where." is sent as a single comment, '
    'then the comment goes to GitHub on lines 3 to 5, as its card says.',
    (tester) async {
      final backend = markdownReview(_changed, onGitHub: const []);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'backups.md');

      await dragOnPage(
        tester,
        block: _hourly,
        from: 'hour',
        toBlock: _stays,
        to: 'stays',
      );
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await clickInNewNote(tester, BoxSwitch.commentLabel);
      final on = noteOn('backups.md 3–5');
      await writeInNewNote(tester, 'Say where.');
      await clickInNewNote(tester, 'Add single comment');

      expect(
        (
          on: on,
          sent: [
            for (final (_, path, _, words, :now) in backend.reviewLineComments)
              '$path $words $now',
          ].join(', '),
        ),
        (on: true, sent: '${BackupsPage.path}:3-5 Say where. true'),
      );
    },
  );

  testWidgets(
    "Given a pull request's review on Comment, docs/backups.md shown whole, its line 11 far from what changed, and \"Say where.\" written in a new note on lost server there, "
    'when another of your devices sends the note, '
    'then its card closes here (A723).',
    (tester) async {
      final backend = markdownReview(_changedAndMore, onGitHub: const []);
      await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'backups.md');
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      await dragOnPage(tester, block: _lost, from: 'lost', to: 'server');
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Say where.');
      await tester.pump(draftPause);
      await letPageSettle(tester);

      await backend.noteOnPage(
        ReviewPage.id,
        version: 0,
        path: '${BackupsPage.path}:11',
        text: '',
        address: ReviewPage.second,
        words: 'Say where.',
        quoted: const QuotedWords(text: 'lost server', start: 2),
        sendId: 'from-the-phone',
        box: newNotePlace(tester),
      );
      await letPageSettle(tester);

      expect(newNote, findsNothing);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the paragraph on line 3 of docs/backups.md taken out, the one on line 5 as it was, "
    'when a drag selects from the first to the second, and the words are noted and sent, '
    "then the note goes on lines 3 to 5 at the review's base, with the words of both.",
    (tester) async {
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was: '# Backups\n\n$_old\n\n$_stays\n',
        now: '# Backups\n\n$_stays\n',
      ));
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await dragOnPage(
        tester,
        block: _old,
        from: 'the database',
        toBlock: _stays,
        to: 'stays',
      );
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Which one now?');
      await clickInNewNote(tester, 'Add note');

      expect(_lastSent(backend), (
        path: '${BackupsPage.path}:3-5',
        at: ReviewPage.base,
        words: 'the database.\nIt stays',
      ));
    },
  );

  testWidgets(
    "Given kestrel's review given the window, line 3 of docs/backups.md rewritten whole, "
    'when a drag selects from the paragraph that went into the one that came in its place, and the words are noted and sent, '
    "then the note goes on line 3 at the review's head, with the words that came.",
    (tester) async {
      final backend = markdownReview(_rewritten);
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await dragOnPage(
        tester,
        block: _old,
        from: 'the database',
        toBlock: _new,
        to: 'restore',
      );
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Does it stop the server?');
      await clickInNewNote(tester, 'Add note');

      expect(_lastSent(backend), (
        path: '${BackupsPage.path}:3',
        at: ReviewPage.second,
        words: 'Run kestrel restore',
      ));
    },
  );

  testWidgets(
    "Given kestrel's review given the window, line 3 of docs/backups.md rewritten whole, "
    'when words of the paragraph that went are selected and noted, and the note is sent, '
    "then it goes on line 3 at the review's base, with those words.",
    (tester) async {
      final backend = markdownReview(_rewritten);
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await dragOnPage(tester, block: _old, from: 'Stop', to: 'server');
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Did anybody do this?');
      await clickInNewNote(tester, 'Add note');

      expect(_lastSent(backend), (
        path: '${BackupsPage.path}:3',
        at: ReviewPage.base,
        words: 'Stop the server',
      ));
    },
  );

  group(
    "Given kestrel's review given the window, your note on the words every hour of line 3 of docs/backups.md, where night was replaced by hour,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(
          _changed,
          notes: [
            noteOnBackups(
              '3',
              quoted: const QuotedWords(text: 'every hour', start: 15),
            ),
          ],
          folder: ReviewPage.folder,
        ),
      );

      testWidgets(
        'when the review opens, '
        'then every and hour stand marked under its card, and night does not.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          expect(
            (
              on: inReviewCode(
                find.textContaining('On “every hour”'),
              ).evaluate().length,
              every: isMarkedOnPage(tester, _hourly, 'every'),
              night: isMarkedOnPage(tester, _hourly, 'night'),
              hour: isMarkedOnPage(tester, _hourly, 'hour'),
            ),
            (on: 1, every: true, night: false, hour: true),
          );
        },
      );

      testWidgets(
        "when Threads is clicked in the review's list, "
        'then the note is listed on line 3 of backups.md, as a note on whole lines is.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Threads')));
          await letPageSettle(tester);

          expect(
            inReviewList(
              find.bySemanticsLabel('Line 3, backups.md'),
            ).evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed and how long typed, which the note says, '
        'then the note is listed under Threads, on line 3 of backups.md.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'how long');

          expect(goToShown(tester), [
            'THREADS',
            '> Line 3 · backups.md | Say [how long] it is kept.',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit writing docs/backups.md, "
    'when docs/backups.md is clicked in its files, words of its line 3 are selected and noted, and the note is sent, '
    'then it goes on line 3 at that commit, with those words.',
    (tester) async {
      final backend = historyOfBackups('# Backups\n\n$_hourly\n');
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await dragOnPage(tester, block: _hourly, from: 'every', to: 'hour');
      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Every hour of the day?');
      await clickInNewNote(tester, 'Add note');

      expect(_lastSent(backend), (
        path: '${BackupsPage.path}:3',
        at: ReviewPage.second,
        words: 'every hour',
      ));
    },
  );

  group(
    "Given \"Say which.\" begun on every hour, on line 3 of docs/backups.md in kestrel's review given the window, its box closed,",
    () {
      Future<void> begin(WidgetTester tester) async {
        await startWithReview(
          tester,
          markdownReview(_changed),
          size: wideWindow,
        );
        await openReviewExpanded(tester);
        await noteWords(tester, from: 'every', to: 'hour');
        await writeInNewNote(tester, 'Say which.');
        await clickInNewNote(tester, 'Cancel');
      }

      testWidgets('when every hour is selected and noted, '
          'then its box is as you left it.', (tester) async {
        await begin(tester);

        await noteWords(tester, from: 'every', to: 'hour');

        expect(newNoteWords(tester), 'Say which.');
      });

      testWidgets('when copy is selected and noted, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        await noteWords(tester, from: 'copy', to: 'copy');

        expect(
          (
            words: newNoteWords(tester),
            over: begunElsewhereIn(tester, newNote),
          ),
          (words: '', over: 'Begun on line 3: Say which.'),
        );
      });

      testWidgets('when kept every hour is selected and noted, '
          'then its box has the words, and nothing is said.', (tester) async {
        await begin(tester);

        await noteWords(tester, from: 'kept', to: 'hour');

        expect(
          (
            words: newNoteWords(tester),
            over: begunElsewhereIn(tester, newNote),
          ),
          (words: 'Say which.', over: null),
        );
      });
    },
  );
}
