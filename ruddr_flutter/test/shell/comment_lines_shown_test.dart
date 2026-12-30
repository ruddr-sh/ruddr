import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show EditableText, EditableTextState, Size, TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/github_lines.dart' show nearAChange, suggestionCut;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot, DraftCommentChip, NoteCard, OpensCard;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../support/begun_rows.dart' show bringHere, newNotePlace;
import '../support/keys.dart' show pressKey;
import '../support/pages.dart' show letPageSettle;
import '../support/post_cards.dart' show postLine;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_comment_test.dart' show switchedIn;
import 'review_note_card_test.dart'
    show
        clickInNewNote,
        inNewNote,
        newNoteBox,
        newNoteWords,
        suggestInNewNote,
        writeInNewNote;
import 'review_notes_test.dart'
    show ctrlClick, dragGutter, newNote, removedLine;

// A comment for GitHub stands on lines GitHub takes (A723; review.md): of
// those you selected, the ones its diff shows in one hunk, a change and the
// three lines around it. A note for the agent takes them all. The picker's
// hunks show its lines 10 to 14 and 41 to 45. The phone's are in
// test/phone/comment_lines_shown_test.dart.

/// The picker's line [number] at the head, as its row reads.
String _line(int number) => ReviewPage.pickerAtHead[number - 1];

/// The tip of a comment GitHub would take on none of its lines, in [card].
Finder _tipIn(Finder card) => find.descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) => widget is Tip && widget.tip == nearAChange,
  ),
);

/// Shows PR #212's review of [backend] on picker.dart whole, in a window
/// that holds every line of it.
Future<void> _openWhole(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend, size: const Size(1440, 2400));
  await openReviewOnFile(tester, 'picker.dart');
  await tester.tap(wholeFileButton);
  await letPageSettle(tester);
}

/// Selects all the new note's box holds.
Future<void> _selectAll(WidgetTester tester) async {
  final box = tester.state<EditableTextState>(newNoteBox);
  box.widget.controller.selection = TextSelection(
    baseOffset: 0,
    extentOffset: box.widget.controller.text.length,
  );
  await tester.pump();
}

/// Presses Ctrl+Z in the new note's box, or Ctrl+Shift+Z for a [redo], what was
/// done there before it in the field's history.
Future<void> _undo(WidgetTester tester, {bool redo = false}) async {
  await tester.pump(const Duration(seconds: 1));
  await pressKey(tester, LogicalKeyboardKey.keyZ, ctrl: true, shift: redo);
  await letPageSettle(tester);
}

/// What GitHub was sent of your comments on lines: where, and at which
/// commit.
List<String> _sentTo(FakeBackend backend) => [
  for (final (_, path, address, _, now: _) in backend.reviewLineComments)
    '${path.split('/').last} $address',
];

void main() {
  readsSemantics();

  group(
    "Given PR #212's review shown whole on picker.dart, whose changes GitHub shows on lines 10 to 14 and 41 to 45, no note on it yet,",
    () {
      late FakeBackend backend;

      // Its texts come as the server gives them: a suggestion takes from them
      // the lines that no change shows.
      setUp(
        () => backend = PullReview.backend(
          github: PullReview.githubOf(threads: const []),
        )..sendsTexts = true,
      );

      testWidgets(
        'when lines 42 to 44 are dragged down the gutter, Comment is clicked and "Keep it once." starts a review, '
        'then its head names the lines selected, and the comment goes on them (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await dragGutter(tester, _line(42), _line(44));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          final head = inNewNote(
            find.text('On “picker.dart 42–44”'),
          ).evaluate().length;
          await writeInNewNote(tester, 'Keep it once.');
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            (head: head, sent: _sentTo(backend).join()),
            (head: 1, sent: 'picker.dart:42-44 ${ReviewPage.second}'),
          );
        },
      );

      testWidgets(
        'when lines 36 to 43 are dragged down the gutter, Comment is clicked and "Keep it once." starts a review, '
        'then its head says the comment is on lines 41 to 43, the ones GitHub shows, and it goes on those (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          final head = inNewNote(
            find.text('On lines 41–43, the ones GitHub shows'),
          ).evaluate().length;
          await writeInNewNote(tester, 'Keep it once.');
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            (head: head, sent: _sentTo(backend).join()),
            (head: 1, sent: 'picker.dart:41-43 ${ReviewPage.second}'),
          );
        },
      );

      testWidgets(
        'when lines 12 to 42 are dragged down the gutter, Comment is clicked and "Keep it once." starts a review, '
        'then the comment goes on lines 12 to 14, those of the change that shows most of them (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await dragGutter(tester, _line(12), _line(42));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:12-14 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when lines 36 to 43 are dragged down the gutter and "Why here?" is added as a note, '
        'then its head names the lines selected, and the note goes on them all (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await dragGutter(tester, _line(36), _line(43));
          final head = inNewNote(
            find.text('On “picker.dart 36–43”'),
          ).evaluate().length;
          await writeInNewNote(tester, 'Why here?');
          await clickInNewNote(tester, CardFoot.addNoteLabel);

          expect(
            (head: head, on: backend.pageNotes.single.$2.path),
            (head: 1, on: '${ReviewPage.picker}:36-43'),
          );
        },
      );

      testWidgets(
        'when line 20 is clicked with Ctrl held, and Comment on the new note\'s head, '
        'then the note stays a note, and Comment and Draft comment say GitHub takes comments only near a change (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await ctrlClick(tester, _line(20));
          await clickInNewNote(tester, BoxSwitch.commentLabel);

          expect(
            (
              box: switchedIn(tester, newNote),
              tips: _tipIn(newNote).evaluate().length,
              draft: tester
                  .widget<Button>(
                    inNewNote(
                      find.widgetWithText(Button, DraftCommentChip.label),
                    ),
                  )
                  .onPressed,
            ),
            (box: ReviewBox.note, tips: 2, draft: null),
          );
        },
      );

      testWidgets(
        'when the removed line 12 is clicked with Ctrl held, Comment is clicked and "Why not keep it?" starts a review, '
        "then the comment goes on line 12 of the review's base (A723).",
        (tester) async {
          await _openWhole(tester, backend);

          await ctrlClick(tester, removedLine);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Why not keep it?');
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:12 ${ReviewPage.base}']);
        },
      );

      testWidgets(
        "when the last line of picker_test.dart, a new file, is clicked with Ctrl held, Comment is clicked and \"Name it.\" starts a review, "
        'then the comment goes on that line (A723).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker_test.dart');

          await ctrlClick(tester, '}');
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Name it.');
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker_test.dart:3 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, and it starts a review, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43, whole (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          final suggested = newNoteWords(tester);

          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await clickInNewNote(tester, CardFoot.startLabel);

          final (_, path, _, words, now: _) = backend.reviewLineComments.single;
          expect(
            (path: path, whole: words == suggested),
            (path: '${ReviewPage.picker}:36-43', whole: true),
          );
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, the review it starts is refused once, and it starts one again, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43, both times (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);

          backend.pageRefusals[ReviewPage.id] = 'Not now.';
          await clickInNewNote(tester, CardFoot.startLabel);
          backend.pageRefusals.remove(ReviewPage.id);
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), [
            'picker.dart:36-43 ${ReviewPage.second}',
            'picker.dart:36-43 ${ReviewPage.second}',
          ]);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, and it is added as a single comment, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);

          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await clickInNewNote(tester, 'Add single comment');

          expect(
            [
              for (final (_, path, _, _, :now) in backend.reviewLineComments)
                (path, now),
            ],
            [('${ReviewPage.picker}:36-43', true)],
          );
        },
      );

      testWidgets(
        'when a suggestion is put in a comment on lines 36 to 43, replaced by one put in on Note in one edit, Comment is clicked, and it starts a review, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.noteLabel);
          await _selectAll(tester);
          await suggestInNewNote(tester);

          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:36-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a comment on lines 36 to 43, replaced by one put in on Note in one edit, Comment is clicked, and it is added as a single comment, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.noteLabel);
          await _selectAll(tester);
          await suggestInNewNote(tester);

          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await clickInNewNote(tester, 'Add single comment');

          expect(_sentTo(backend), ['picker.dart:36-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, another put in in its place in one edit, and it starts a review, '
        'then the comment holds lines 41 to 43 alone, and goes on them (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await _selectAll(tester);
          await suggestInNewNote(tester);

          await clickInNewNote(tester, CardFoot.startLabel);

          final (_, path, _, words, now: _) = backend.reviewLineComments.single;
          expect(
            (path: path, words: words),
            (
              path: '${ReviewPage.picker}:41-43',
              words:
                  '```suggestion\n${_line(41)}\n${_line(42)}\n${_line(43)}\n```',
            ),
          );
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, the suggestion cut by hand to lines 41 to 43, and it starts a review, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(
            tester,
            '```suggestion\n${_line(41)}\n${_line(42)}\n${_line(43)}\n```',
          );

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:36-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, the suggestion deleted and brought back with Ctrl+Z, and it starts a review, '
        'then the comment goes on all the lines the suggestion replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, '');
          await _undo(tester);

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:36-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, another put in in its place, taken back with Ctrl+Z, and it starts a review, '
        'then the comment goes on all the lines the first replaces, 36 to 43 (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await _selectAll(tester);
          await suggestInNewNote(tester);
          await _undo(tester);

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:36-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, Comment is clicked, another put in in its place, taken back with Ctrl+Z and put back with Ctrl+Shift+Z, and it starts a review, '
        'then the comment goes on lines 41 to 43, those the second replaces (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await _selectAll(tester);
          await suggestInNewNote(tester);
          await _undo(tester);
          await _undo(tester, redo: true);

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:41-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, deleted, and written again by hand, Comment is clicked, and it starts a review, '
        'then the comment goes on lines 41 to 43, those its head says (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          final suggested = newNoteWords(tester);
          await writeInNewNote(tester, '');
          await writeInNewNote(tester, suggested);

          await clickInNewNote(tester, BoxSwitch.commentLabel);
          final head = inNewNote(
            find.text('On lines 41–43, the ones GitHub shows'),
          ).evaluate().length;
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            (head: head, sent: _sentTo(backend).join()),
            (head: 1, sent: 'picker.dart:41-43 ${ReviewPage.second}'),
          );
        },
      );

      testWidgets(
        'when a suggestion is put in a note on lines 36 to 43, its box closed, a comment begun on lines 38 to 44, the words brought there, and it starts a review, '
        'then the comment goes on all the lines selected there, 38 to 44 (A723; A704).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await suggestInNewNote(tester);
          await clickInNewNote(tester, 'Cancel');

          await dragGutter(tester, _line(38), _line(44));
          await bringHere(tester, newNote);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            _sentTo(backend).last,
            'picker.dart:38-44 ${ReviewPage.second}',
          );
        },
      );

      testWidgets(
        'when a comment is begun on lines 36 to 43, a suggestion put in it, and it starts a review, '
        'then the comment goes on lines 41 to 43, those its suggestion replaces (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await suggestInNewNote(tester);

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(_sentTo(backend), ['picker.dart:41-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a comment is begun on lines 36 to 43, a suggestion put in it, a third commit that leaves picker.dart as it was let in, and it is added as a single comment, '
        'then the comment goes on lines 41 to 43, those its suggestion replaces, at the commit you read (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await suggestInNewNote(tester);
          backend.tellReview(
            PullReview.atThird(github: PullReview.githubOf(threads: const [])),
          );
          // The review keeps your choice of Comment as its commits come.
          await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
          await letPageSettle(tester);
          await tester.tap(commitWaits);
          await letPageSettle(tester);

          await clickInNewNote(tester, 'Add single comment');

          expect(_sentTo(backend), ['picker.dart:41-43 ${ReviewPage.second}']);
        },
      );

      testWidgets(
        'when a comment is begun on lines 36 to 43, and another of your devices sends it, on lines 41 to 43, '
        'then its card closes here (A723).',
        (tester) async {
          await _openWhole(tester, backend);
          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');
          await tester.pump(draftPause);
          await letPageSettle(tester);

          await backend.commentOnLines(
            ReviewPage.id,
            '${ReviewPage.picker}:41-43',
            ReviewPage.second,
            'Keep it once.',
            sendId: 'from-the-phone',
            box: newNotePlace(tester),
          );
          await letPageSettle(tester);

          expect(newNote, findsNothing);
        },
      );

      testWidgets(
        'when lines 36 to 43 are dragged down the gutter, Comment is clicked and its suggestion, '
        'then the suggestion holds lines 41 to 43 alone, those the comment goes on (A723).',
        (tester) async {
          await _openWhole(tester, backend);

          await dragGutter(tester, _line(36), _line(43));
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await suggestInNewNote(tester);

          expect(
            newNoteWords(tester),
            '```suggestion\n${_line(41)}\n${_line(42)}\n${_line(43)}\n```',
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review shown whole on picker.dart, your note on line 20, which GitHub shows nothing of, "
    'when its box is clicked, '
    'then the Draft comment under it is faded, as Comment on its head is, and each says GitHub takes comments only near a change (A723; thread-apart/p1 A).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.foldedNote],
        github: PullReview.githubOf(threads: const []),
      );
      await _openWhole(tester, backend);
      final card = inReviewCode(find.byType(NoteCard));

      await tester.tap(
        find.descendant(of: card, matching: find.byType(EditableText)),
      );
      await letFootOpen(tester);

      expect(
        (
          tips: _tipIn(card).evaluate().length,
          draft: tester
              .widget<Button>(
                find.descendant(
                  of: card,
                  matching: find.widgetWithText(Button, DraftCommentChip.label),
                ),
              )
              .onPressed,
          comment: tester
              .widget<Button>(
                find.descendant(
                  of: card,
                  matching: find.widgetWithText(Button, OpensCard.commentLabel),
                ),
              )
              .onPressed,
        ),
        (tips: 2, draft: null, comment: null),
      );
    },
  );

  group(
    "Given PR #212's review with two comments drafted, \"Keep it once.\" on lines 42 to 43, and one on line 20 that GitHub can't take,",
    () {
      /// The review, [says] drafted on line 20, of whose lines Post's sheet
      /// says GitHub shows [shown] alone; none for none of them.
      FakeBackend given(String says, {({int first, int last})? shown}) {
        final at = DateTime(2026, 11, 23, 11);
        return PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.lineDrafted,
            ReviewPage.foldedNote,
            PageEntry(
              kind: PageEntryKind.draft,
              at: at,
              id: 'n11',
              note: 'n3',
              words: says,
              byYou: true,
            ),
          ],
          github: PullReview.githubOf(threads: const []),
          sheet: PullReview.sheetOf(
            comments: [
              ReviewPostComment(
                note: 'n3',
                path: ReviewPage.picker,
                line: 20,
                side: CodeSide.head,
                body: says,
                outside: true,
                shown: shown,
              ),
              const ReviewPostComment(
                note: 'n1',
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                body: 'Keep it once.',
              ),
            ],
            replies: const [],
            summary: null,
          ),
        );
      }

      testWidgets(
        "when Post's sheet opens, "
        'then it says why the one on line 20 stays a draft, and Post review can be clicked for the rest (A723).',
        (tester) async {
          await startWithReview(tester, given('Is this still used?'));
          await openReviewOnFile(tester, 'picker.dart');

          await openPostSheet(tester);

          expect(
            (
              why: inPostSheet(
                find.textContaining(nearAChange),
              ).evaluate().length,
              posts: tester.widget<Button>(postOnSheet).onPressed != null,
            ),
            (why: 1, posts: true),
          );
        },
      );

      testWidgets(
        "when Post's sheet opens, the one on line 20 a suggestion of which GitHub shows lines 42 to 45 alone, "
        'then it says so, and to draft it again (A723).',
        (tester) async {
          await startWithReview(
            tester,
            given(
              '```suggestion\n${_line(20)}\n```',
              shown: (first: 42, last: 45),
            ),
          );
          await openReviewOnFile(tester, 'picker.dart');

          await openPostSheet(tester);

          expect(inPostSheet(find.text(suggestionCut(42, 45))), findsOneWidget);
        },
      );

      testWidgets(
        'when Post review is clicked on its sheet, '
        'then the one on line 20 is a draft still, and the other is posted (A723).',
        (tester) async {
          final backend = given('Is this still used?');
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openPostSheet(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            (
              posts: backend.reviewsPosted.length,
              drafts: [
                for (final draft in reviewDraftsOf(
                  backend.pageViewOf(ReviewPage.id)!.thread,
                ).entries)
                  '${draft.key} ${draft.value.words}',
              ].join(),
            ),
            (posts: 1, drafts: 'n3 Is this still used?'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review with two comments drafted, one on lines 12 to 13, and \"Is this still used?\" on line 20, which GitHub can't take, "
    "when Post's sheet opens, "
    'then the one on line 20 stands first (A723; post-review/p1 A).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.foldedNote],
        github: PullReview.githubOf(threads: const []),
        sheet: PullReview.sheetOf(
          comments: const [
            PullReview.firstComment,
            ReviewPostComment(
              note: 'n3',
              path: ReviewPage.picker,
              line: 20,
              side: CodeSide.head,
              body: 'Is this still used?',
              outside: true,
            ),
          ],
          replies: const [],
          summary: null,
        ),
      );
      backend.draftInPageNote(ReviewPage.id, 'n3', 'Is this still used?');
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openPostSheet(tester);

      expect(
        tester.getTopLeft(postLine('Is this still used?')).dy,
        lessThan(tester.getTopLeft(postLine(PullReview.firstComment.body)).dy),
      );
    },
  );

  testWidgets(
    "Given PR #212's review with one comment drafted, on line 20, which GitHub can't take, "
    "when Post's sheet opens, "
    'then Post review is faded, as nothing can go (A723).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.foldedNote],
        github: PullReview.githubOf(threads: const []),
        sheet: PullReview.sheetOf(
          comments: const [
            ReviewPostComment(
              note: 'n3',
              path: ReviewPage.picker,
              line: 20,
              side: CodeSide.head,
              body: 'Is this still used?',
              outside: true,
            ),
          ],
          replies: const [],
          summary: null,
        ),
      );
      backend.draftInPageNote(ReviewPage.id, 'n3', 'Is this still used?');
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openPostSheet(tester);

      expect(tester.widget<Button>(postOnSheet).onPressed, isNull);
    },
  );
}
