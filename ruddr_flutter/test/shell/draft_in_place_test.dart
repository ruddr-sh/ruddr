import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/app.dart' show holdPageActs;
import '../support/code_read.dart' show bringToMiddle;
import '../support/drafts_in_place.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/keys.dart';
import '../support/motion.dart' show eachFrame, motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart';
import 'page_notes_test.dart' show restOn;
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, inTalkCard;

// A draft for GitHub in a review's thread edited where it stands (L727; the
// owner, 2026-12-28: "Instead of editing on the draft box in place, it opens
// a second one that can slide over the draft"): it turns into the box, GitHub's
// card holding no other (thread-apart/p1 A).

/// The fields in [card], each box's.
int _boxesIn(Finder card) => fieldOf(card).evaluate().length;

void main() {
  readsSemantics();

  group(
    "Given PR #212's review, tvaldez's thread open on the reply its agent drafted there, It returns early.,",
    () {
      late FakeBackend backend;

      setUp(() => backend = replyDraftedReading('It returns early.'));

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, gitHubCard);
      }

      Future<void> edit(WidgetTester tester) async {
        await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
        await letPageSettle(tester);
      }

      testWidgets(
        'when its Edit is clicked, '
        "then its words stand in GitHub's card's one box, the cursor at their end (L727).",
        (tester) async {
          await open(tester);

          await edit(tester);

          final field = tester.widget<EditableText>(draftFieldIn(gitHubCard));
          expect(
            (
              boxes: _boxesIn(gitHubCard),
              holds: field.controller.text,
              cursor: field.controller.selection,
              inIt: field.focusNode.hasFocus,
            ),
            (
              boxes: 1,
              holds: 'It returns early.',
              cursor: const TextSelection.collapsed(offset: 17),
              inIt: true,
            ),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, '
        "then its words stand where they stood, and so does its card's head (L727).",
        (tester) async {
          await open(tester);
          final words = wordsAt(tester, gitHubCard, 'It returns');
          final card = tester.getTopLeft(gitHubCard);

          await edit(tester);

          expect(
            (
              words: wordsAt(tester, gitHubCard, 'It returns'),
              card: tester.getTopLeft(gitHubCard),
            ),
            (words: words, card: card),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed and Save clicked, '
        "then the server keeps them as your edit, and they stand as your reply, in no box (L727).",
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

          await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);

          expect(
            (
              kept: [
                for (final (_, entry) in backend.reviewDrafts)
                  (entry.note, entry.words, entry.byYou),
              ].toString(),
              boxes: _boxesIn(gitHubCard),
            ),
            (kept: '[(n4, It keeps nothing., true)]', boxes: 0),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed and Escape pressed, '
        'then the draft stands as it was, and its Edit opens on what you had changed (L727).',
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

          await pressKey(tester, LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          final stands = inGitHubCard(
            find.textContaining('It returns early.', findRichText: true),
          ).evaluate().length;
          await edit(tester);

          expect(
            (
              stands: stands,
              saved: backend.reviewDrafts.length,
              again: draftHolds(tester, gitHubCard),
            ),
            (stands: 1, saved: 0, again: 'It keeps nothing.'),
          );
        },
      );

      testWidgets('when its Edit is clicked, it is emptied and Save clicked, '
          'then the draft stands as it was, nothing sent (L727).', (
        tester,
      ) async {
        await open(tester);
        await edit(tester);
        await writeInDraft(tester, gitHubCard, '');
        final open_ = draftHolds(tester, gitHubCard);

        await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);

        expect(
          (
            emptied: open_,
            stands: inGitHubCard(
              find.textContaining('It returns early.', findRichText: true),
            ).evaluate().length,
            saved: backend.reviewDrafts.length,
          ),
          (emptied: '', stands: 1, saved: 0),
        );
      });

      testWidgets(
        'when its Edit is clicked, its words changed, and Design pages drafts it anew, '
        'then yours stay in its place, and it says Design pages changed the draft (L727).',
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

          backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns at once.');
          await letPageSettle(tester);

          expect(
            (
              holds: draftHolds(tester, gitHubCard),
              says: inDraftBox(
                gitHubCard,
                find.text(DraftInPlace.changedLabel('Design pages')),
              ).evaluate().length,
            ),
            (holds: 'It keeps nothing.', says: 1),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed, and it is posted from another device, '
        "then what you had changed waits in GitHub's card's box (L727).",
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

          backend.postedInPageNote(
            ReviewPage.id,
            'n4',
            url: 'https://github.com/acme/rocket-sled/pull/212#r601',
          );
          await letPageSettle(tester);

          expect(
            (
              editing: draftHolds(tester, gitHubCard),
              box: heldIn(tester, gitHubCard),
            ),
            (editing: null, box: 'It keeps nothing.'),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed, Cancel clicked, and it is posted from another device, '
        "then what you had changed waits in GitHub's card's box (A702).",
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');
          await pressInDraft(tester, gitHubCard, DraftInPlace.cancelLabel);

          backend.postedInPageNote(
            ReviewPage.id,
            'n4',
            url: 'https://github.com/acme/rocket-sled/pull/212#r601',
          );
          await letPageSettle(tester);

          expect(heldIn(tester, gitHubCard), 'It keeps nothing.');
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed, Cancel clicked, and Make it the draft clicked on an answer of its agent, the server yet to take it, '
        "then the answer stands as the draft, what you had changed in no box (A702).",
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');
          await pressInDraft(tester, gitHubCard, DraftInPlace.cancelLabel);
          backend.replyInPageNote(ReviewPage.id, 'n4', 'It returns nothing.');
          await letPageSettle(tester);
          holdPageActs(backend);

          await restOn(
            tester,
            inTalkCard(
              find.textContaining('It returns nothing.', findRichText: true),
            ),
          );
          await tester.tap(
            inTalkCard(find.bySemanticsLabel('Make it the draft')),
          );
          await letPageSettle(tester);

          expect(
            (
              draft: inGitHubCard(
                find.textContaining('It returns nothing.', findRichText: true),
              ).evaluate().length,
              boxes: _boxesIn(gitHubCard),
            ),
            (draft: 1, boxes: 0),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed, Cancel clicked, Design pages drafts it anew in the same words, and that is posted from another device, '
        "then GitHub's card's box is empty (A702).",
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');
          await pressInDraft(tester, gitHubCard, DraftInPlace.cancelLabel);
          backend.draftInPageNote(ReviewPage.id, 'n4', 'It keeps nothing.');
          await letPageSettle(tester);

          backend.postedInPageNote(
            ReviewPage.id,
            'n4',
            url: 'https://github.com/acme/rocket-sled/pull/212#r601',
          );
          await letPageSettle(tester);

          expect(heldIn(tester, gitHubCard), isEmpty);
        },
      );

      testWidgets(
        'when its Edit is clicked, its words changed, Design pages drafts it anew, and Cancel and its Edit are clicked, '
        'then it opens on what you had changed, saying that Design pages changed the draft (L727).',
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');
          backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns at once.');
          // A screen's frame at a time: the card follows what opens in it from
          // each to the next, its foot with it.
          await eachFrame(tester, motionLimit, () => null);

          await pressInDraft(tester, gitHubCard, DraftInPlace.cancelLabel);
          await edit(tester);

          expect(
            (
              holds: draftHolds(tester, gitHubCard),
              says: inDraftBox(
                gitHubCard,
                find.text(DraftInPlace.changedLabel('Design pages')),
              ).evaluate().length,
            ),
            (holds: 'It keeps nothing.', says: 1),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, nothing changed, Design pages drafts it anew, and that is posted from another device, '
        "then GitHub's card's box is empty (L727).",
        (tester) async {
          await open(tester);
          await edit(tester);
          backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns at once.');
          await letPageSettle(tester);

          backend.postedInPageNote(
            ReviewPage.id,
            'n4',
            url: 'https://github.com/acme/rocket-sled/pull/212#r601',
          );
          await letPageSettle(tester);

          expect(
            (
              editing: draftHolds(tester, gitHubCard),
              box: heldIn(tester, gitHubCard),
            ),
            (editing: null, box: ''),
          );
        },
      );

      testWidgets(
        'when its Edit is clicked, nothing changed, and it is deleted from another device, '
        "then it goes, and GitHub's card's box is empty (L727).",
        (tester) async {
          await open(tester);
          await edit(tester);

          await backend.dropDraft(ReviewPage.id, 'n4');
          await letPageSettle(tester);

          expect(
            (
              editing: draftHolds(tester, gitHubCard),
              box: heldIn(tester, gitHubCard),
            ),
            (editing: null, box: ''),
          );
        },
      );

      testWidgets('when its Edit is clicked, its words changed and saved, '
          'then nothing goes to its agent (L727).', (tester) async {
        await open(tester);
        await edit(tester);
        await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

        await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);

        expect(
          (edits: backend.reviewDrafts.length, notes: backend.pageNotes.length),
          (edits: 1, notes: 0),
        );
      });
    },
  );

  group(
    'Given PR #212\'s review, tvaldez\'s thread open, "Never say It keeps nothing." written in GitHub\'s card\'s box, and the reply its agent drafted there since, It returns early.,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
              asksDraft: true,
            ),
          ],
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, gitHubCard);
        await writeIn(tester, gitHubCard, 'Never say It keeps nothing.');
        backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns early.');
        await letPageSettle(tester);
      }

      Future<void> edit(WidgetTester tester) async {
        await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
        await letPageSettle(tester);
      }

      testWidgets("when the draft's Edit is clicked, and Cancel, "
          'then the box is away meanwhile, and back with your words (L727).', (
        tester,
      ) async {
        await open(tester);

        await edit(tester);
        final meanwhile = (
          boxes: _boxesIn(gitHubCard),
          holds: heldIn(tester, gitHubCard),
        );
        await pressInDraft(tester, gitHubCard, DraftInPlace.cancelLabel);

        expect(
          (meanwhile: meanwhile, back: heldIn(tester, gitHubCard)),
          (
            meanwhile: (boxes: 1, holds: 'It returns early.'),
            back: 'Never say It keeps nothing.',
          ),
        );
      });

      testWidgets(
        "when the draft's Edit is clicked, its words changed to It keeps nothing., and it is deleted from another device, "
        'then the box holds yours over what waited (L727).',
        (tester) async {
          await open(tester);
          await edit(tester);
          await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

          await backend.dropDraft(ReviewPage.id, 'n4');
          await letPageSettle(tester);

          expect(
            heldIn(tester, gitHubCard),
            'It keeps nothing.\n\nNever say It keeps nothing.',
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, tvaldez's thread taller than the code's view, open on the reply its agent drafted there, "
    'when its Edit is clicked and twelve lines are written after its words, '
    "then the cursor's line shows in the code's view, over the pill, the thread holding one box (L727).",
    (tester) async {
      await startWithReview(
        tester,
        replyDraftedReading(
          [
            for (var line = 1; line <= 30; line++) 'Line $line of the reply.',
          ].join('\n'),
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      final edit = inGitHubCard(find.bySemanticsLabel('Edit'));
      await bringToMiddle(tester, edit);
      await tester.tap(edit);
      await letPageSettle(tester);

      final field = tester.state<EditableTextState>(draftFieldIn(gitHubCard));
      field.updateEditingValue(
        TextEditingValue(
          text:
              '${field.textEditingValue.text}${[for (var line = 1; line <= 12; line++) '\nMore $line.'].join()}',
        ).copyWith(
          selection: TextSelection.collapsed(
            offset:
                field.textEditingValue.text.length +
                [
                  for (var line = 1; line <= 12; line++) '\nMore $line.',
                ].join().length,
          ),
        ),
      );
      await letPageSettle(tester);
      await letPageSettle(tester);

      final render = field.renderEditable;
      final caret = render
          .getLocalRectForCaret(field.textEditingValue.selection.extent)
          .shift(render.localToGlobal(Offset.zero));
      expect(
        (
          boxes: _boxesIn(gitHubCard),
          inSight:
              caret.top >= tester.getRect(reviewCodeView).top &&
              caret.bottom <= tester.getRect(reviewPill).top,
          scrolls: render.maxScrollExtent,
        ),
        (boxes: 1, inSight: true, scrolls: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, and the comment its agent drafted on the picker's lines 42 to 43, in your note's thread, opened, "
    "when its Edit is clicked, its words changed and saved, "
    'then the server keeps them as your edit, nothing going to its agent (L727).',
    (tester) async {
      final backend = PullReview.backend(
        github: PullReview.githubOf(threads: const []),
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, inReviewCode(find.byType(NoteCard)));

      await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      final boxes = _boxesIn(gitHubCard);
      await writeInDraft(tester, gitHubCard, 'Return first.');
      await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);

      expect(
        (
          boxes: boxes,
          kept: [
            for (final (_, entry) in backend.reviewDrafts)
              (entry.note, entry.words, entry.byYou),
          ].toString(),
          notes: backend.pageNotes.length,
        ),
        (
          boxes: 1,
          kept: '[(${ReviewPage.note.id}, Return first., true)]',
          notes: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, the reply its agent drafted in tvaldez's thread, its Edit clicked and its words changed, "
    'when you quit Ruddr and open the thread again, '
    'then the draft stands open on what you had changed (L727).',
    (tester) async {
      final backend = replyDraftedReading('It returns early.');
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      await writeInDraft(tester, gitHubCard, 'It keeps nothing.');

      await closeRuddr(tester);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      expect(draftHolds(tester, gitHubCard), 'It keeps nothing.');
    },
  );
}
