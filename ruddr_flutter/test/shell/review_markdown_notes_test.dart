import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot, GitHubThreadCard, NoteCard;

import '../support/app.dart' show mouseIn;
import '../support/keys.dart';
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_note_card_test.dart'
    show clickInNewNote, inNewNote, writeInNewNote;
import 'review_notes_test.dart' show newNote;
import 'review_under_pointer_test.dart' show noteOn;

// Threads, notes and comments on a Markdown file's page in a review (A705;
// review.md, *A Markdown file reads as its page*; design page 143's
// `#doc-note`): a note goes on a block, its card right under it, its head saying
// the file's lines; a thread stands under the block that holds its last line.

const _heading = 'Backups';
const _hourly = 'A copy is kept every hour.';
const _stays = 'It stays here.';
const _askUs = 'Ask us for one.';

/// docs/backups.md with the word of its line 3 changed, line 5 and line 7 as
/// they were.
const _changed = (
  path: BackupsPage.path,
  from: null,
  was: '# $_heading\n\nA copy is kept every night.\n\n$_stays\n\n$_askUs\n',
  now: '# $_heading\n\n$_hourly\n\n$_stays\n\n$_askUs\n',
);

/// The same with its line 3 rewritten.
const _old = 'Stop the server and put the copy in place of the database.';
const _new = 'Run kestrel restore, which does all of it by itself.';
const _rewritten = (
  path: BackupsPage.path,
  from: null,
  was: '# $_heading\n\n$_old\n\n$_stays\n',
  now: '# $_heading\n\n$_new\n\n$_stays\n',
);

/// The same with a paragraph of three lines in the file, 3 to 5, its second
/// changed.
const _threeRead =
    'A copy is kept every hour. It is kept a week. Then it goes.';
const _threeLines = (
  path: BackupsPage.path,
  from: null,
  was:
      '# $_heading\n\nA copy is kept every hour.\nIt is kept a day.\nThen it goes.\n\n$_stays\n',
  now:
      '# $_heading\n\nA copy is kept every hour.\nIt is kept a week.\nThen it goes.\n\n$_stays\n',
);

/// The same with a paragraph of twelve lines in the file, 3 to 14, its last
/// changed: GitHub's diff shows it from line 11, three lines before the change.
final _elevenOver = [
  for (var line = 1; line <= 11; line++) 'Line $line stays as it was.',
].join('\n');
final _twelveRead = '${_elevenOver.replaceAll('\n', ' ')} It is kept a month.';
final _twelveLines = (
  path: BackupsPage.path,
  from: null,
  was: '# $_heading\n\n$_elevenOver\nIt is kept a week.\n\n$_stays\n',
  now: '# $_heading\n\n$_elevenOver\nIt is kept a month.\n\n$_stays\n',
);

/// The same with a code block of three lines, 4 to 6, its last changed.
const _codeBlock = (
  path: BackupsPage.path,
  from: null,
  was:
      '# $_heading\n\n```sh\nkestrel stop\ncp copy.db kestrel.db\nkestrel run\n```\n\n$_stays\n',
  now:
      '# $_heading\n\n```sh\nkestrel stop\ncp copy.db kestrel.db\nkestrel start\n```\n\n$_stays\n',
);

/// Your note's card, and tvaldez's thread on GitHub's, in the review's code.
Finder get _noteCard => inReviewCode(find.byType(NoteCard));
Finder get _gitHubCard => inReviewCode(find.byType(GitHubThreadCard));

void main() {
  readsSemantics();

  group(
    "Given kestrel's review given the window, docs/backups.md with a word of its line 3 changed, no note on it yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_changed));

      testWidgets(
        'when the changed paragraph is clicked with Ctrl held, '
        'then a new note opens on line 3, between it and the paragraph under it.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await ctrlClickBlock(tester, _hourly);

          expect(
            (
              on: noteOn('backups.md 3'),
              between: standsBetweenBlocks(
                tester,
                newNote,
                above: _hourly,
                below: _stays,
              ),
            ),
            (on: true, between: true),
          );
        },
      );

      testWidgets('when the changed paragraph is clicked with Ctrl held, '
          "then the new note's card starts level with the paragraph's words.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await ctrlClickBlock(tester, _hourly);

        expect(
          tester.getTopLeft(newNote).dx,
          moreOrLessEquals(
            tester.getTopLeft(find.text(_stays, findRichText: true)).dx,
            epsilon: 1,
          ),
        );
      });

      testWidgets('when the mouse rests on the paragraph under it, '
          'then the + shows there alone.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(gutterOn(tester, _stays));
        await tester.pump();

        expect(
          (
            shown: notePluses.evaluate().length,
            there: notePlusOnBlock(_stays).evaluate().length,
          ),
          (shown: 1, there: 1),
        );
      });

      testWidgets('when the + of the paragraph under it is clicked, '
          'then a new note opens on line 5.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(gutterOn(tester, _stays));
        await tester.pump();
        final plus = tester.getCenter(notePlusOnBlock(_stays));

        await mouse.moveTo(plus);
        await tester.pump();
        await mouse.down(plus);
        await mouse.up();
        await letPageSettle(tester);

        expect(noteOn('backups.md 5'), isTrue);
      });

      testWidgets(
        'when the gutter is dragged from the changed paragraph to the one under it, '
        'then a new note opens on lines 3 to 5, under the second.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          final mouse = await tester.startGesture(
            gutterOn(tester, _hourly),
            kind: PointerDeviceKind.mouse,
          );
          await mouse.moveTo(gutterOn(tester, _stays));
          await tester.pump();
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (
              on: noteOn('backups.md 3–5'),
              between: standsBetweenBlocks(
                tester,
                newNote,
                above: _stays,
                below: _askUs,
              ),
            ),
            (on: true, between: true),
          );
        },
      );

      testWidgets(
        'when a note is begun on the changed paragraph and the one under it is clicked with Shift held, '
        'then the note widens to lines 3 to 5.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClickBlock(tester, _hourly);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tap(pageBlock(_stays));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(noteOn('backups.md 3–5'), isTrue);
        },
      );

      testWidgets('when the changed paragraph is clicked and c is pressed, '
          'then a new note opens on line 3.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(pageBlock(_hourly));
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.keyC);
        await letPageSettle(tester);

        expect(noteOn('backups.md 3'), isTrue);
      });

      testWidgets('when a note on the changed paragraph is written and sent, '
          "then the server keeps it on line 3 at the review's head.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await ctrlClickBlock(tester, _hourly);

        await writeInNewNote(tester, 'Why every hour?');
        await clickInNewNote(tester, 'Add note');

        expect(
          [
            for (final (_, entry) in backend.pageNotes)
              '${entry.path} ${entry.address} ${entry.words}',
          ],
          ['${BackupsPage.path}:3 ${ReviewPage.second} Why every hour?'],
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a paragraph of three lines in the file, one of them changed, "
    'when it is clicked with Ctrl held, '
    'then a new note opens on lines 3 to 5, all of the paragraph.',
    (tester) async {
      await startWithReview(tester, markdownReview(_threeLines));
      await openReviewExpanded(tester);

      await ctrlClickBlock(tester, _threeRead);

      expect(noteOn('backups.md 3–5'), isTrue);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with its line 3 rewritten, "
    'when a note on the paragraph that went is written and sent, '
    "then the server keeps it on line 3 at the review's base.",
    (tester) async {
      final backend = markdownReview(_rewritten);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClickBlock(tester, _old);
      await writeInNewNote(tester, 'Was this wrong?');
      await clickInNewNote(tester, 'Add note');

      expect(
        [
          for (final (_, entry) in backend.pageNotes)
            '${entry.path} ${entry.address}',
        ],
        ['${BackupsPage.path}:3 ${ReviewPage.base}'],
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with its first paragraph gone and the two blank lines under it left, "
    'when the gutter is dragged from it to the paragraph under it, and the note is written and sent, '
    "then the server keeps it on lines 1 to 4 at the review's base, the second paragraph's own line the last.",
    (tester) async {
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was: '$_old\n\n\n$_stays\n',
        now: '\n\n$_stays\n',
      ));
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      final mouse = await tester.startGesture(
        gutterOn(tester, _old),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(gutterOn(tester, _stays));
      await tester.pump();
      await mouse.up();
      await letPageSettle(tester);
      await writeInNewNote(tester, 'Why take it out?');
      await clickInNewNote(tester, 'Add note');

      expect(
        [
          for (final (_, entry) in backend.pageNotes)
            '${entry.path} ${entry.address}',
        ],
        ['${BackupsPage.path}:1-4 ${ReviewPage.base}'],
      );
    },
  );

  testWidgets(
    "Given a pull request's review given the window, docs/backups.md with a word of its line 3 changed, "
    'when a note is begun on that paragraph, Comment is clicked, "Say why." is written and Add single comment is clicked, '
    'then one comment on line 3 goes to GitHub.',
    (tester) async {
      final backend = markdownReview(_changed, onGitHub: const []);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'backups.md');

      await ctrlClickBlock(tester, _hourly);
      await clickInNewNote(tester, BoxSwitch.commentLabel);
      await writeInNewNote(tester, 'Say why.');
      await clickInNewNote(tester, 'Add single comment');

      expect(
        [
          for (final (_, path, _, words, :now) in backend.reviewLineComments)
            '$path $words $now',
        ],
        ['${BackupsPage.path}:3 Say why. true'],
      );
    },
  );

  group(
    "Given a pull request's review given the window, docs/backups.md with a paragraph on its lines 3 to 14, the last of them changed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_twelveLines, onGitHub: const []));

      testWidgets(
        'when a note is begun on the paragraph, "Why a month?" is written and Add note is clicked, '
        'then the note goes on all twelve lines (A723).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'backups.md');

          await ctrlClickBlock(tester, _twelveRead);
          await writeInNewNote(tester, 'Why a month?');
          await clickInNewNote(tester, CardFoot.addNoteLabel);

          expect(
            [for (final (_, entry) in backend.pageNotes) entry.path],
            ['${BackupsPage.path}:3-14'],
          );
        },
      );

      testWidgets(
        'when a note is begun on the paragraph, Comment is clicked, "Why a month?" is written and Add single comment is clicked, '
        'then its head says the comment is on lines 11 to 14, the ones GitHub shows, and it goes on those (A723).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'backups.md');

          await ctrlClickBlock(tester, _twelveRead);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          final head = inNewNote(
            find.text('On lines 11–14, the ones GitHub shows'),
          ).evaluate().length;
          await writeInNewNote(tester, 'Why a month?');
          await clickInNewNote(tester, 'Add single comment');

          final (_, path, _, _, now: _) = backend.reviewLineComments.single;
          expect(
            (head: head, path: path),
            (head: 1, path: '${BackupsPage.path}:11-14'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, your note on docs/backups.md's line 3, a paragraph, "
    'when it opens, '
    'then its thread stands between that paragraph and the one under it.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_changed, notes: [noteOnBackups('3')]),
      );

      await openReviewExpanded(tester);

      expect(
        standsBetweenBlocks(tester, _noteCard, above: _hourly, below: _stays),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, your note on docs/backups.md's line 4, blank, "
    'when it opens, '
    'then its thread stands under the paragraph over that line.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_changed, notes: [noteOnBackups('4')]),
      );

      await openReviewExpanded(tester);

      expect(
        standsBetweenBlocks(tester, _noteCard, above: _hourly, below: _stays),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, your note on docs/backups.md's lines 3 to 5, two paragraphs, "
    'when it opens, '
    'then its thread stands under the second.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_changed, notes: [noteOnBackups('3-5')]),
      );

      await openReviewExpanded(tester);

      expect(
        standsBetweenBlocks(tester, _noteCard, above: _stays, below: _askUs),
        isTrue,
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md of 12 paragraphs, its second changed, your note on lines 3 to 11, from that one to the sixth, folded with those under the third,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(
          (
            path: BackupsPage.path,
            from: null,
            was: copiesText(12, stayed: {2}),
            now: copiesText(12),
          ),
          notes: [noteOnBackups('3-11')],
        ),
      );

      testWidgets('when it opens, '
          'then its thread stands under the fold that holds the sixth.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        expect(
          tester.getTopLeft(_noteCard).dy,
          greaterThanOrEqualTo(tester.getRect(foldsStanding).bottom),
        );
      });

      testWidgets('when Whole file is clicked, '
          'then its thread stands between the sixth and the seventh.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          standsBetweenBlocks(
            tester,
            _noteCard,
            above: copyStays(6),
            below: copyStays(7),
          ),
          isTrue,
        );
      });

      testWidgets(
        'when Whole file is clicked, and again for the changes alone, '
        'then its thread stands under the fold that holds the sixth.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(_noteCard).dy,
            greaterThanOrEqualTo(tester.getRect(foldsStanding).bottom),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, your note on docs/backups.md's line 5, in the middle of a code block, "
    'when it opens, '
    'then its thread stands between that line of the block and the next.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_codeBlock, notes: [noteOnBackups('5')]),
      );

      await openReviewExpanded(tester);

      expect(
        standsBetweenBlocks(
          tester,
          _noteCard,
          above: 'cp copy.db kestrel.db',
          below: 'kestrel start',
        ),
        isTrue,
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md's line 3 rewritten, your note on it as it was,",
    () {
      testWidgets(
        'when it opens, '
        'then its thread stands under the paragraph that went, over the new one.',
        (tester) async {
          await startWithReview(
            tester,
            markdownReview(_rewritten, notes: [noteOnBackups('3', gone: true)]),
          );

          await openReviewExpanded(tester);

          expect(
            standsBetweenBlocks(tester, _noteCard, above: _old, below: _new),
            isTrue,
          );
        },
      );

      testWidgets(
        'when the change is reviewed, '
        'then its thread stands under the new paragraph, the old one folded away.',
        (tester) async {
          await startWithReview(
            tester,
            markdownReview(
              _rewritten,
              notes: [noteOnBackups('3', gone: true)],
              marked: {'m1'},
            ),
          );

          await openReviewExpanded(tester);

          expect(
            (
              old: pageBlock(_old).evaluate().length,
              under: standsBetweenBlocks(
                tester,
                _noteCard,
                above: _new,
                below: _stays,
              ),
            ),
            (old: 0, under: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a pull request's review given the window, tvaldez's thread on GitHub on docs/backups.md's line 3 at its head, "
    'when the file opens, '
    'then the thread stands between that paragraph and the one under it.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(
          _changed,
          onGitHub: [gitHubOnBackups(3, side: CodeSide.head)],
        ),
      );

      await openReviewOnFile(tester, 'backups.md');

      expect(
        standsBetweenBlocks(tester, _gitHubCard, above: _hourly, below: _stays),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given a pull request's review given the window, tvaldez's thread on GitHub on docs/backups.md's line 3 as it was, since rewritten, "
    'when the file opens, '
    'then the thread stands under the paragraph that went, over the new one.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(
          _rewritten,
          onGitHub: [gitHubOnBackups(3, side: CodeSide.base)],
        ),
      );

      await openReviewOnFile(tester, 'backups.md');

      expect(
        standsBetweenBlocks(tester, _gitHubCard, above: _old, below: _new),
        isTrue,
      );
    },
  );
}
