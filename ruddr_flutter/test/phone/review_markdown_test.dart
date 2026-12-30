import 'dart:math' as math;

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, SheetThread;
import 'package:ruddr_flutter/src/shell/page_reads.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/phone.dart' show largestText, setTextScale;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart' show wholesAsked;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show inSheetThread;
import 'review_note_card_test.dart' show inSheetNote;

// A Markdown file in a review on the phone reads as its page (A705; review.md,
// *A Markdown file reads as its page*: "The phone has the same, at its width"):
// its change in its prose, one button in its head to its lines and back, a note
// by a long press on a block, and its threads in the sheet.
// test/shell/review_markdown_test.dart and review_markdown_notes_test.dart hold
// what's the same on both.

const _hourly = 'A copy is kept every hour.';
const _stays = 'It stays here.';

/// docs/backups.md with the word of its line 3 changed, line 5 as it was.
const _changed = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\nA copy is kept every night.\n\n$_stays\n',
  now: '# Backups\n\n$_hourly\n\n$_stays\n',
);

/// The same with its line 3 rewritten.
const _old = 'Stop the server and put the copy in place of the database.';
const _new = 'Run kestrel restore, which does all of it by itself.';
const _rewritten = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\n$_old\n\n$_stays\n',
  now: '# Backups\n\n$_new\n\n$_stays\n',
);

/// A Dart file of 120 lines, written new.
String _dartLine(int n) => 'final copy$n = keep($n);';
final _dart = (
  path: 'lib/backup.dart',
  from: null,
  was: null,
  now: '${[for (var n = 1; n <= 120; n++) _dartLine(n)].join('\n')}\n',
);

/// Takes the code to its end, or back to its start.
Future<void> _toEnd(WidgetTester tester) async {
  final position = codeScrollIn(tester, phoneCode);
  position.jumpTo(position.maxScrollExtent);
  await letPageSettle(tester);
}

Future<void> _toStart(WidgetTester tester) async {
  codeScrollIn(tester, phoneCode).jumpTo(0);
  await letPageSettle(tester);
}

/// What the head offers for the file in view: whether Wrap does anything, and
/// how many buttons turn a page to its Markdown or back.
({bool wraps, int reads}) _headOffers(WidgetTester tester) => (
  wraps: tester.widget<IconButtonGhost>(reviewWrap).onPressed != null,
  reads: _otherReading.evaluate().length,
);

/// Every row the code draws from its start to its end, as it reads, and the
/// words of those a block cuts.
Future<({Set<String> read, Set<String> cut})> _readThrough(
  WidgetTester tester,
) async {
  final position = codeScrollIn(tester, phoneCode);
  final read = <String>{};
  final cut = <String>{};
  while (true) {
    read.addAll(codeShownIn(tester, phoneCode));
    cut.addAll(blocksCut(tester));
    if (position.pixels >= position.maxScrollExtent) {
      return (read: read, cut: cut);
    }
    position.jumpTo(math.min(position.pixels + 200, position.maxScrollExtent));
    await tester.pump();
  }
}

/// How far under History's pinned file row [row] stands, to the pixel.
int _underPinnedRow(WidgetTester tester, Finder row) =>
    (tester.getTopLeft(row).dy -
            tester.getBottomLeft(historyFileRow(BackupsPage.path).first).dy)
        .round();

/// Read or Markdown, whichever isn't picked, in the code's head, or on
/// History's file's row.
final _otherReading = inReview(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost &&
        (widget.tip == ReviewPageSwitch.showsMarkdown ||
            widget.tip == ReviewPageSwitch.showsPage),
  ),
);

void main() {
  readsSemantics();

  group(
    "Given kestrel's review open on the phone, docs/backups.md with a word of its line 3 changed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_changed));

      testWidgets('when the file is opened, '
          'then it reads as its page, what changed in its place.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'backups.md');

        expect(codeShownIn(tester, phoneCode), [
          'Backups',
          '± A copy is kept every [-night-] {+hour+}.',
          _stays,
        ]);
      });

      testWidgets("when the file is opened and Markdown's button is tapped, "
          'then it reads as its lines.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'backups.md');

        await tester.tap(_otherReading);
        await letPageSettle(tester);

        expect(codeShownIn(tester, phoneCode).take(4), [
          '1 # Backups',
          '2',
          '3 − A copy is kept every night.',
          '3 + $_hourly',
        ]);
      });

      testWidgets("when the file is opened and the paragraph's box is tapped, "
          'then it reads as it does now, and says show diff.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'backups.md');

        await tester.tap(boxOnBlock(_hourly));
        await letPageSettle(tester);

        expect(codeShownIn(tester, phoneCode), [
          'Backups',
          '$_hourly show diff',
          _stays,
        ]);
      });

      testWidgets(
        'when the file is opened and the changed paragraph is long-pressed, '
        'then a new note on line 3 opens on the sheet.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await tester.longPress(pageBlock(_hourly));
          await letPageSettle(tester);

          expect(
            inSheetNote(find.text('On “backups.md 3”')).evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when a note on the changed paragraph is written on the sheet and sent, '
        "then the server keeps it on line 3 at the review's head.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');
          await tester.longPress(pageBlock(_hourly));
          await letPageSettle(tester);

          await tester.enterText(
            inSheetNote(find.byType(EditableText)),
            'Why every hour?',
          );
          await tester.pump();
          await tester.tap(inSheetNote(find.text('Add note')));
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                '${entry.path} ${entry.address} ${entry.words}',
            ],
            ['${BackupsPage.path}:3 ${ReviewPage.second} Why every hour?'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a pull request's review open on the phone, docs/backups.md with a word of its line 3 changed, "
    'when that paragraph is long-pressed, Comment is tapped, "Say why." is written and Add single comment is tapped, '
    'then one comment on line 3 goes to GitHub.',
    (tester) async {
      final backend = markdownReview(_changed, onGitHub: const []);
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'backups.md');

      await tester.longPress(pageBlock(_hourly));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);
      await tester.enterText(
        inSheetNote(find.byType(EditableText)),
        'Say why.',
      );
      await tester.pump();
      await tester.tap(inSheetNote(find.text('Add single comment')));
      await letPageSettle(tester);

      expect(
        [
          for (final (_, path, _, words, :now) in backend.reviewLineComments)
            '$path $words $now',
        ],
        ['${BackupsPage.path}:3 Say why. true'],
      );
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, your note on docs/backups.md's line 4, blank, "
    'when the file is opened and the paragraph over that line is tapped, '
    "then the note's thread opens on the sheet.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview(_changed, notes: [noteOnBackups('4')]),
      );
      await openOnPhone(tester, 'backups.md');

      await tester.tap(pageBlock(_hourly));
      await letPageSettle(tester);

      expect(
        find
            .descendant(
              of: inReviewSheet(find.byType(SheetThread)),
              matching: find.textContaining(
                'Say how long it is kept.',
                findRichText: true,
              ),
            )
            .evaluate()
            .length,
        1,
      );
    },
  );

  testWidgets(
    "Given a pull request's review open on the phone, tvaldez's thread on GitHub on docs/backups.md's line 3 as it was, since rewritten, "
    'when the file is opened and the paragraph that went is tapped, '
    'then the thread opens on the sheet.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview(
          _rewritten,
          onGitHub: [gitHubOnBackups(3, side: CodeSide.base)],
        ),
      );
      await openOnPhone(tester, 'backups.md');

      await tester.tap(pageBlock(_old));
      await letPageSettle(tester);

      expect(
        inSheetThread(
          find.textContaining('Is this still so?', findRichText: true),
        ).evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, docs/backups.md with two changes in one paragraph of twelve lines in the file, "
    "when the file is opened and the paragraph's box is tapped, "
    'then both changes are marked reviewed.',
    (tester) async {
      final between = [
        for (var line = 2; line <= 11; line++) 'Line $line stays as it was.',
      ].join('\n');
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was: 'A copy is made nightly.\n$between\nIt is kept a week.\n',
        now: 'A copy is made hourly.\n$between\nIt is kept a month.\n',
      ));
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'backups.md');

      await tester.tap(
        boxOnBlock(
          'A copy is made hourly. ${between.replaceAll('\n', ' ')} It is kept a month.',
        ),
      );
      await letPageSettle(tester);

      expect(wholesAsked(backend), ['m1 m2, 2']);
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone at its largest text, docs/backups.md written new, a heading, a paragraph, a list, a code block, a table and one of GitHub's notes in it, "
    'when the file is opened and scrolled to its end, '
    'then the words of each of them stand, whole in their block, and nothing overflows.',
    (tester) async {
      setTextScale(tester, largestText);
      await openReviewOnPhone(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: null,
          now:
              '# Backups\n\nKestrel keeps a copy of your data every hour, on the server that made it.\n\n1. Stop the server.\n2. Start it again.\n\n```sh\nkestrel restore 2026-11-05 --keep-what-was-written-since\n```\n\n| Copy | Kept |\n|---|---|\n| Hourly | a week |\n\n> [!NOTE]\n> Each device signs in again after a restore.\n',
        )),
      );

      await openOnPhone(tester, 'backups.md');
      final (:read, :cut) = await _readThrough(tester);

      expect(
        (
          missing: [
            for (final words in const [
              'Backups',
              'Kestrel keeps a copy of your data every hour, on the server that made it.',
              'Stop the server.',
              'Start it again.',
              'kestrel restore 2026-11-05 --keep-what-was-written-since',
              'Copy',
              'Kept',
              'Hourly',
              'a week',
              'Note',
              'Each device signs in again after a restore.',
            ])
              if (!read.any((row) => row.contains(words))) words,
          ].join('\n'),
          cut: cut.join('\n'),
          overflow: tester.takeException(),
        ),
        (missing: '', cut: '', overflow: null),
      );
    },
  );

  group(
    "Given All changes of kestrel's review open on the phone, docs/backups.md written new over lib/backup.dart's 120 lines,",
    () {
      Future<void> openAllChanges(WidgetTester tester) async {
        await openReviewOnPhone(
          tester,
          markdownReview(
            (
              path: BackupsPage.path,
              from: null,
              was: null,
              now: copiesText(40),
            ),
            others: [_dart],
          ),
        );
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);
      }

      testWidgets('when the code is scrolled to the Dart file, '
          "then Wrap is that file's to turn, with no button to a page.", (
        tester,
      ) async {
        await openAllChanges(tester);

        await _toEnd(tester);

        expect(
          (
            dart: phoneLine(_dartLine(120)).evaluate().length,
            head: _headOffers(tester),
          ),
          (dart: 1, head: (wraps: true, reads: 0)),
        );
      });

      testWidgets(
        'when the code is scrolled to the Dart file and back to the Markdown one, '
        "then the button to its Markdown stands again, and Wrap has nothing to do.",
        (tester) async {
          await openAllChanges(tester);
          await _toEnd(tester);

          await _toStart(tester);

          expect(
            (
              page: pageBlock(copyStays(1)).evaluate().length,
              head: _headOffers(tester),
            ),
            (page: 1, head: (wraps: false, reads: 1)),
          );
        },
      );
    },
  );

  testWidgets(
    "Given History open on the phone at its largest text, the second commit's docs/backups.md open as its page, its paragraphs four lines apart in the file, the 29th starting behind the foot of the file's pinned row and the 30th whole under it, "
    "when the button to its Markdown is tapped on the file's row, "
    "then the 30th paragraph's line stands where the paragraph stood.",
    (tester) async {
      setTextScale(tester, largestText);
      await openHistoryOnPhone(
        tester,
        historyOfBackups(
          '${[for (var n = 1; n <= 60; n++) copyStays(n)].join('\n\n\n\n')}\n',
        ),
      );
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);
      final position = codeScrollIn(tester, phoneCode);
      while (pageBlock(copyStays(30)).evaluate().isEmpty) {
        position.jumpTo(position.pixels + 200);
        await tester.pump();
      }
      await letPageSettle(tester);
      // Behind the row's foot by less than the row has grown with its words.
      position.jumpTo(
        position.pixels + _underPinnedRow(tester, pageBlock(copyStays(29))) + 8,
      );
      await letPageSettle(tester);
      final stood = _underPinnedRow(tester, pageBlock(copyStays(30)));

      await tester.tap(_otherReading);
      await letPageSettle(tester);

      expect(
        _underPinnedRow(tester, historyLine(copyStays(30))),
        closeTo(stood, 1),
      );
    },
  );

  group(
    "Given History open on the phone, the second commit's docs/backups.md open as its page, 60 paragraphs long, the 30th the first whole one under the file's pinned row,",
    () {
      Future<void> openAtThirtieth(WidgetTester tester) async {
        await openHistoryOnPhone(tester, historyOfBackups(copiesText(60)));
        await tester.tap(historyFileRow(BackupsPage.path));
        await letPageSettle(tester);
        final position = codeScrollIn(tester, phoneCode);
        while (pageBlock(copyStays(30)).evaluate().isEmpty) {
          position.jumpTo(position.pixels + 200);
          await tester.pump();
        }
        await letPageSettle(tester);
        // Clear of the row, whose words end a little over its foot: as far in
        // the code's own points, which the phone draws larger.
        position.jumpTo(
          position.pixels +
              _underPinnedRow(tester, pageBlock(copyStays(30))) /
                  PhoneShell.zoom -
              10,
        );
        await letPageSettle(tester);
      }

      testWidgets(
        "when the button to its Markdown is tapped on the file's row, "
        "then the 30th paragraph's line stands where the paragraph stood.",
        (tester) async {
          await openAtThirtieth(tester);
          final stood = _underPinnedRow(tester, pageBlock(copyStays(30)));

          await tester.tap(_otherReading);
          await letPageSettle(tester);

          expect(
            _underPinnedRow(tester, historyLine(copyStays(30))),
            closeTo(stood, 1),
          );
        },
      );

      testWidgets(
        "when the button to its Markdown is tapped on the file's row, and then the one back to its page, "
        'then the 30th paragraph stands where it stood.',
        (tester) async {
          await openAtThirtieth(tester);
          final stood = _underPinnedRow(tester, pageBlock(copyStays(30)));
          await tester.tap(_otherReading);
          await letPageSettle(tester);

          await tester.tap(_otherReading);
          await letPageSettle(tester);

          expect(
            _underPinnedRow(tester, pageBlock(copyStays(30))),
            closeTo(stood, 1),
          );
        },
      );
    },
  );
}
