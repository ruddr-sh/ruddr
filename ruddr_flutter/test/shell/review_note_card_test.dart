import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show CardGround;
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show SuggestedChange, SuggestedLine;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot, DraftCommentChip, PreviewToggle, ThreadDraft;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewLineRow, notedGround;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart' show FakeFrame;
import '../support/buttons.dart' show groundUnder;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyCode, historyFileRow, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_notes_test.dart' show ctrlClick, line42, line44, n1Card, newNote;

// A note's card (A362; review.md, *Round 6*'s *A note's card*;
// review-r6/p3 A; page 93's `#note-b` to `#note-e`, rules 13 to 18): the
// app's thread card in its kind's colour, a note pink and a comment for
// GitHub blue, at its edge and on its lines; its head with Preview, and on
// a PR's review Note and Comment; the one composer, with its suggestion;
// and its buttons, each its S516 call. The phone's sheet is in
// test/phone/review_note_card_test.dart.

/// What [finder] finds in the new note's card.
Finder inNewNote(Finder finder) =>
    find.descendant(of: newNote, matching: finder);

/// The new note's box, and what it holds.
Finder get newNoteBox => inNewNote(find.byType(EditableText));
String newNoteWords(WidgetTester tester) =>
    tester.widget<EditableText>(newNoteBox).controller.text;

/// The colour [card]'s left side stands in; none for none.
Color? edgeOf(WidgetTester tester, Finder card) => tester
    .widget<CardGround>(
      find.descendant(of: card, matching: find.byType(CardGround)).first,
    )
    .edge;

/// The ground the code's line reading [text] stands on as a new note in
/// [colour] takes it, as the code shades it.
Color notedOn(WidgetTester tester, String text, Color colour) => notedGround(
  tester.widget<ReviewLineRow>(codeLine(text)).row.line,
  Palette.of(tester.element(codeLine(text))),
  colour,
);

/// The palette the review is drawn in.
Palette paletteIn(WidgetTester tester) =>
    Palette.of(tester.element(reviewCode));

/// Clicks what reads [label] in the new note's card, and waits out what
/// that moves.
Future<void> clickInNewNote(WidgetTester tester, String label) async {
  await tester.tap(inNewNote(find.text(label)));
  await letPageSettle(tester);
}

/// Writes [words] in the new note's box.
Future<void> writeInNewNote(WidgetTester tester, String words) async {
  await tester.enterText(newNoteBox, words);
  await tester.pump();
}

/// Clicks the new note's suggestion, and waits out what that moves.
Future<void> suggestInNewNote(WidgetTester tester) async {
  await tester.tap(inNewNote(find.bySemanticsLabel(CardFoot.suggestionLabel)));
  await letPageSettle(tester);
}

/// The picker's lines a suggestion on line 44 holds, and the block it
/// puts in.
const line44Suggestion = '```suggestion\n$line44\n```';

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review given the window, "
    "when the picker's line 44 is clicked with Ctrl held, "
    "then line 44 stands shaded in a note's pink, and the new note's card's left side is pink (page 93, rule 13).",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await ctrlClick(tester, line44);

      final palette = paletteIn(tester);
      expect(
        (ground: groundOn(tester, line44), edge: edgeOf(tester, newNote)),
        (ground: notedOn(tester, line44, palette.kind3), edge: palette.kind3),
      );
    },
  );

  group(
    "Given PR #212's review given the window, a new note begun on the picker's line 44 by a click with Ctrl held,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        "when Comment is clicked on its head, then line 44 stands shaded in GitHub's blue, and the card's left side is blue.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);

          await clickInNewNote(tester, BoxSwitch.commentLabel);

          final palette = paletteIn(tester);
          expect(
            (ground: groundOn(tester, line44), edge: edgeOf(tester, newNote)),
            (
              ground: notedOn(tester, line44, palette.github),
              edge: palette.github,
            ),
          );
        },
      );

      testWidgets(
        'when its suggestion is clicked, then its box holds line 44 in a suggestion block.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);

          await suggestInNewNote(tester);

          expect(newNoteWords(tester), line44Suggestion);
        },
      );

      testWidgets(
        'when its box holds line 44 changed in a suggestion block and Preview is clicked, '
        'then Preview shows the change, line 44 removed and the changed line added, under Suggested change.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await writeInNewNote(
            tester,
            '```suggestion\n  if (model != state) _keep(model);\n```',
          );

          await tester.tap(
            inNewNote(find.bySemanticsLabel(PreviewToggle.label)),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final line in tester.widgetList<SuggestedLine>(
                inNewNote(find.byType(SuggestedLine)),
              ))
                (line.added, line.text),
            ],
            [(false, line44), (true, '  if (model != state) _keep(model);')],
          );
        },
      );

      testWidgets(
        'when its box holds words over line 44 changed in a suggestion block and Preview is clicked, '
        "then Suggested change's head stands on the composer's grey, as the words over it do (review-r6/p3 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await writeInNewNote(
            tester,
            'Only once it changed:\n'
            '```suggestion\n  if (model != state) _keep(model);\n```',
          );

          await tester.tap(
            inNewNote(find.bySemanticsLabel(PreviewToggle.label)),
          );
          await letPageSettle(tester);

          expect(
            groundUnder(tester, inNewNote(find.text(SuggestedChange.label))),
            groundUnder(tester, inNewNote(find.text('Only once it changed:'))),
          );
        },
      );

      testWidgets('when "Keep it once." is written and Add note is clicked, '
          'then one note goes, on line 44, and no comment for GitHub.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line44);
        await writeInNewNote(tester, 'Keep it once.');

        await clickInNewNote(tester, 'Add note');

        expect(
          [
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.path, entry.words, entry.asksDraft),
            ],
            backend.reviewLineComments,
          ],
          [
            [('${ReviewPage.picker}:44', 'Keep it once.', false)],
            isEmpty,
          ],
        );
      });

      testWidgets(
        'when "Keep it once." is written and Draft comment is clicked, '
        "then one note goes on line 44, asking its agent for your comment on GitHub, and no comment of yours.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, DraftCommentChip.label);

          expect(
            [
              [
                for (final (_, path, _, words) in backend.reviewLineDrafts)
                  (path, words),
              ],
              backend.reviewLineComments,
            ],
            [
              [('${ReviewPage.picker}:44', 'Keep it once.')],
              isEmpty,
            ],
          );
        },
      );

      testWidgets(
        'when Comment is clicked on its head, "Keep it once." is written and Add single comment is clicked, '
        'then one comment on line 44 goes to GitHub now.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, 'Add single comment');

          expect(
            [
              for (final (_, path, _, words, :now)
                  in backend.reviewLineComments)
                (path, words, now),
            ],
            [('${ReviewPage.picker}:44', 'Keep it once.', true)],
          );
        },
      );

      testWidgets(
        'when Comment is clicked on its head, "Keep it once." is written, and Add single comment is clicked, its draft streaming in before GitHub refuses it, '
        "then the card says GitHub's refusal, its words kept in its box (S516).",
        (tester) async {
          final gitHub = Completer<void>();
          backend
            ..singleCommentRefusal = 'GitHub took no comment now'
            ..singleCommentAnsweredAfter = gitHub.future;
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, 'Add single comment');
          gitHub.complete();
          await letPageSettle(tester);

          expect(
            [
              inNewNote(
                find.text('Not sent · GitHub took no comment now'),
              ).evaluate().length,
              newNoteWords(tester),
            ],
            [1, 'Keep it once.'],
          );
        },
      );

      testWidgets(
        'when Comment is clicked on its head, "Keep it once." is written and Start a review is clicked, '
        'then one comment on line 44 goes into your review, for Post review.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            [
              for (final (_, path, _, words, :now)
                  in backend.reviewLineComments)
                (path, words, now),
            ],
            [('${ReviewPage.picker}:44', 'Keep it once.', false)],
          );
        },
      );

      testWidgets(
        'when Comment is clicked on its head, "Keep it once." is written and Start a review is clicked, '
        'then its thread shows your comment Pending, as GitHub will, not as a draft you edited (S516).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, CardFoot.startLabel);

          expect(
            [
              inReview(find.text('Pending')).evaluate().length,
              inReview(find.byType(ThreadDraft)).evaluate().length,
            ],
            [1, 0],
          );
        },
      );

      testWidgets('when "Keep it once." is written and Cancel is clicked, '
          'then the card closes, and nothing goes.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line44);
        await writeInNewNote(tester, 'Keep it once.');

        await clickInNewNote(tester, 'Cancel');

        expect(
          [
            newNote.evaluate().length,
            backend.pageNotes,
            backend.reviewLineDrafts,
            backend.reviewLineComments,
          ],
          [0, isEmpty, isEmpty, isEmpty],
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, your note on the picker's lines 42 to 43 holding the comment its agent drafted for GitHub,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        'when its thread is opened whole, '
        'then its box says that what you write there is a note for Design pages (L729).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openWhole(tester, n1Card);

          expect(
            find.descendant(
              of: n1Card,
              matching: find.text('Write a note for Design pages'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when "Say why, too." is written in its box, '
          "then the box's button says Add note (L729).", (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, n1Card);

        await tester.enterText(
          find.descendant(of: n1Card, matching: find.byType(EditableText)),
          'Say why, too.',
        );
        await letFootOpen(tester);

        expect(tester.widget<Button>(lastInFoot(n1Card)).label, 'Add note');
      });

      testWidgets(
        'when "Say it twice." is written in its box and Draft again clicked, '
        'then its agent is asked for another draft with those words, and the box still offers Draft again (L735).',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewOnFile(tester, 'picker.dart');
          await openWhole(tester, n1Card);
          await tester.enterText(
            find.descendant(of: n1Card, matching: find.byType(EditableText)),
            'Say it twice.',
          );
          await letFootOpen(tester);

          await tester.tap(
            find.descendant(
              of: n1Card,
              matching: find.text(DraftCommentChip.againLabel),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              asked: [
                for (final (_, entry) in backend.pageNotes)
                  (entry.note, entry.words, entry.asksDraft),
              ].toString(),
              again: find
                  .descendant(
                    of: n1Card,
                    matching: find.text(DraftCommentChip.againLabel),
                  )
                  .evaluate()
                  .length,
            ),
            (asked: '[(n1, Say it twice., true)]', again: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on the picker's lines 42 to 43 opened whole, and \"Say why, too.\" written in its box, "
    "when Design pages' draft of your comment comes, "
    'then the box keeps your words, and its Draft comment reads Draft again (L735).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note],
        github: PullReview.githubOf(threads: const []),
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, n1Card);
      Finder inCard(Finder finder) =>
          find.descendant(of: n1Card, matching: finder);
      final box = inCard(find.byType(EditableText));
      await tester.enterText(box, 'Say why, too.');
      await letFootOpen(tester);

      backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');
      await letPageSettle(tester);

      expect(
        (
          words: tester.widget<EditableText>(box).controller.text,
          first: inCard(find.text(DraftCommentChip.label)).evaluate().length,
          again: inCard(
            find.text(DraftCommentChip.againLabel),
          ).evaluate().length,
        ),
        (words: 'Say why, too.', first: 0, again: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43 opened whole, its box on Note, "
    'when "I will take a look." is written in its box, '
    "then the box's button says Add note (L729).",
    (tester) async {
      await startWithReview(tester, PullReview.backend());
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      await tester.enterText(
        find.descendant(of: gitHubCard, matching: find.byType(EditableText)),
        'I will take a look.',
      );
      await letFootOpen(tester);

      expect(tester.widget<Button>(lastInFoot(gitHubCard)).label, 'Add note');
    },
  );

  group(
    "Given PR #212's review given the window, a comment of yours waiting for Post review, and a new note begun on the picker's line 44 by a click with Ctrl held,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        'when Comment is clicked on its head, '
        'then it offers Add review comment, and no Add single comment (S516).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);

          await clickInNewNote(tester, BoxSwitch.commentLabel);

          expect(
            (
              add: inNewNote(find.text(CardFoot.addLabel)).evaluate().length,
              single: inNewNote(
                find.text('Add single comment'),
              ).evaluate().length,
            ),
            (add: 1, single: 0),
          );
        },
      );

      testWidgets(
        'when Comment is clicked on its head, "Keep it once." is written and Add review comment is clicked, '
        'then one comment on line 44 goes into the review that waits, for Post review (S516).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');

          await clickInNewNote(tester, CardFoot.addLabel);

          expect(
            [
              for (final (_, path, _, words, :now)
                  in backend.reviewLineComments)
                (path, words, now),
            ],
            [('${ReviewPage.picker}:44', 'Keep it once.', false)],
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, your note on the picker's lines 42 to 43 waiting for Send notes, and a new note begun on its line 44 by a click with Ctrl held,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        "when Comment is clicked on the new note's head, "
        "then your note's card keeps its pink left side while the new card's is blue (n16).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line44);

          await clickInNewNote(tester, BoxSwitch.commentLabel);

          final palette = paletteIn(tester);
          expect(
            (note: edgeOf(tester, n1Card), card: edgeOf(tester, newNote)),
            (note: palette.kind3, card: palette.github),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review of its branch given the window, "
    'when its line 44 is clicked with Ctrl held, '
    "then the new note's head has no Comment, and its foot no Draft comment (page 93, rule 15).",
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);

      await ctrlClick(tester, line44);

      expect(
        (
          comment: inNewNote(
            find.text(BoxSwitch.commentLabel),
          ).evaluate().length,
          draft: inNewNote(find.text(DraftCommentChip.label)).evaluate().length,
          note: inNewNote(find.text('Add note')).evaluate().length,
        ),
        (comment: 0, draft: 0, note: 1),
      );
    },
  );

  group(
    "Given PR #212's review given a full-HD window, your note on the picker's lines 42 to 43, its card standing open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        'when its box is left alone, then its foot stands folded, no suggestion in sight.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(
            find.descendant(of: n1Card, matching: find.byType(CardFoot)),
            findsNothing,
          );
        },
      );

      testWidgets(
        "when its box is clicked and its suggestion is clicked, then its box holds lines 42 and 43 in a suggestion block.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewOnFile(tester, 'picker.dart');
          final box = find.descendant(
            of: n1Card,
            matching: find.byType(EditableText),
          );
          await tester.tap(box);
          await letFootOpen(tester);

          await tester.tap(
            find.descendant(
              of: n1Card,
              matching: find.bySemanticsLabel(CardFoot.suggestionLabel),
            ),
          );
          await letPageSettle(tester);

          expect(
            tester.widget<EditableText>(box).controller.text,
            '```suggestion\n$line42\n    state = model;\n```',
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given a full-HD window, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when the thread is opened, '
        "then Note and Comment stand on its card's head, and no words stand under its box (gh-reply/p1 A, as review-r6/p3 A moves them).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);

          expect(
            (
              tabs: find
                  .descendant(of: gitHubCard, matching: find.byType(BoxSwitch))
                  .evaluate()
                  .length,
              under: find
                  .descendant(
                    of: gitHubCard,
                    matching: find.textContaining('Here only'),
                  )
                  .evaluate()
                  .length,
            ),
            (tabs: 1, under: 0),
          );
        },
      );

      testWidgets(
        'when the thread is opened, Comment is clicked on its head, "It keeps nothing." is written and Start a review is clicked, '
        "then your reply goes into your review once, on tvaldez's thread.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await tester.tap(
            find
                .descendant(
                  of: gitHubCard,
                  matching: find.text(BoxSwitch.commentLabel),
                )
                .first,
          );
          await letPageSettle(tester);
          await tester.enterText(
            find.descendant(
              of: gitHubCard,
              matching: find.byType(EditableText),
            ),
            'It keeps nothing.',
          );
          await letFootOpen(tester);

          await tester.tap(
            find.descendant(
              of: gitHubCard,
              matching: find.text(CardFoot.startLabel),
            ),
          );
          await letPageSettle(tester);

          expect(backend.reviewComments, [
            (ReviewPage.id, 501, 'It keeps nothing.'),
          ]);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, git reading what its second commit alone changed, the picker's line 13 at the first commit removed there, and History open on that commit's picker.dart,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: PullReview.reviewOf(),
          commitDiffs: [secondRewritingItsEnd],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      testWidgets(
        'when the removed line is clicked with Ctrl held, '
        "then the new note's head offers no Comment, GitHub placing it against the PR's base (S516).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tap(removedIn(historyCode));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              card: newNote.evaluate().length,
              comment: inNewNote(
                find.text(BoxSwitch.commentLabel),
              ).evaluate().length,
            ),
            (card: 1, comment: 0),
          );
        },
      );

      testWidgets(
        'when its line 13, which it wrote, is clicked with Ctrl held, '
        "then the new note's head offers Comment.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tap(
            codeLineAt(ReviewPage.picker, 13, code: historyCode),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(inNewNote(find.text(BoxSwitch.commentLabel)), findsOneWidget);
        },
      );
    },
  );
}

/// The removed line of the code [code] shows.
Finder removedIn(Finder code) => find.descendant(
  of: code,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is ReviewLineRow &&
        widget.row.line.kind == ReviewLineKind.removed,
  ),
);

/// What the second commit alone changed in the picker, as git can read
/// it: its first change rewriting the line that ends the build, line 13 at
/// the first commit, removed, and lines 13 and 14 added.
final secondRewritingItsEnd = ReviewCommitDiff(
  key: ReviewPage.second,
  sha: ReviewPage.second,
  parent: ReviewPage.first,
  files: const [
    ReviewFile(
      path: ReviewPage.picker,
      oldBlob: ReviewPage.pickerAtFirstBlob,
      newBlob: ReviewPage.pickerAtSecondBlob,
      changes: [
        ReviewChange(
          id: 'second-1',
          oldStart: 12,
          oldCount: 2,
          newStart: 12,
          newCount: 3,
          commits: [ReviewPage.second],
          lines: [
            ReviewLine(
              kind: ReviewLineKind.context,
              oldLine: 12,
              newLine: 12,
              text: '    final picked = ref.watch(pickedProvider);',
            ),
            ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: 13,
              text: '  }',
              commit: ReviewPage.second,
            ),
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: 13,
              text: '    return ModelList(models, picked: picked);',
              commit: ReviewPage.second,
            ),
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: 14,
              text: '  }',
              commit: ReviewPage.second,
            ),
          ],
        ),
      ],
    ),
  ],
);
