import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show AgentNote;
import 'package:ruddr_flutter/src/shell/message_frame.dart' show MessageFrame;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show
        DraftCommentChip,
        GitHubThreadCard,
        GitHubThreadFold,
        NoteCard,
        OnGitHubMark,
        PendingReply,
        PostedComment;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftChip;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;

import '../support/drafts_in_place.dart';
import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart';
import 'review_github_comment_test.dart' show inPending;
import 'review_go_to_test.dart' show openInCode;
import 'review_notes_test.dart' show line43, line44, standsBetween;
import 'review_outdated_test.dart' show showThreads;

// A PR's threads on GitHub inline among the review's own (A197; review.md, *A
// GitHub thread*), each as two cards (thread-apart/p1 A): GitHub's under its
// lines, standing open until resolved (review-threads/p1 A), with its comments and
// your reply until Post review; and under it your talk with the agent, which Ask
// about it quotes a comment into and whose Draft comment asks the agent for your
// reply. Resolve here resolves it here alone, where GitHub doesn't let you; an
// outdated one piles at its file's foot. What opens and closes each card is in
// review_two_cards_test.dart.

/// tvaldez's thread on GitHub in the code, standing open: GitHub's card, and your
/// talk's under it; and what [finder] finds in each.
Finder get gitHubCard => gitHubCardIn(reviewCode);
Finder inGitHubCard(Finder finder) =>
    find.descendant(of: gitHubCard, matching: finder);
Finder get talkCard => talkCardIn(reviewCode);
Finder inTalkCard(Finder finder) =>
    find.descendant(of: talkCard, matching: finder);

/// Opens the thread whole, which puts you in it, and waits out what that
/// moves.
Future<void> openGitHubThread(WidgetTester tester) =>
    openWhole(tester, gitHubCard);

/// Writes [words] in your talk's box, clicks Draft comment under it, and waits
/// out what that moves.
Future<void> askDraftWith(WidgetTester tester, String words) async {
  await writeIn(tester, talkCard, words);
  await tester.tap(inTalkCard(find.text(DraftCommentChip.label)));
  await letPageSettle(tester);
}

/// Clicks Edit on the open thread's draft, writes [words] in its place,
/// saves them, and waits out what each moves.
Future<void> editDraftTo(WidgetTester tester, String words) async {
  await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
  await letPageSettle(tester);
  await writeInDraft(tester, gitHubCard, words);
  await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);
}

/// Rests a mouse on [finder], and waits out what that moves.
Future<void> restOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(finder));
  await mouse.moveTo(tester.getCenter(finder));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review, your GitHub login not known, and your reply waiting in tvaldez's thread on the picker's lines 42 to 43, "
    'when the thread is opened whole, '
    'then your reply says You, with no face (L742).',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
              byYou: true,
            ),
          ],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);

      Finder inReply(Finder finder) => inPending(gitHubCard, finder);
      expect(
        (
          you: inReply(find.textContaining('You · ')).evaluate().length,
          faces:
              inReply(find.byType(Avatar)).evaluate().length +
              inReply(find.byType(GitHubFace)).evaluate().length,
        ),
        (you: 1, faces: 0),
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when it opens, '
        "then the thread stands open between line 43 and line 44, on GitHub's lines 42 to 43.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          expect(
            (
              lines: find
                  .descendant(
                    of: gitHubCard,
                    matching: find.text('Lines 42–43'),
                  )
                  .evaluate()
                  .length,
              between: standsBetween(
                tester,
                gitHubCard,
                above: line43,
                below: line44,
              ),
            ),
            (lines: 1, between: true),
          );
        },
      );

      testWidgets(
        'when it is opened whole, '
        "then its card says GitHub on its head, and tvaldez's comment doesn't again (thread-apart/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);

          expect(
            (
              tag: inGitHubCard(find.text('GitHub')).evaluate().length,
              comment: inGitHubCard(
                find.textContaining(
                  'Why return when the model is picked already?',
                  findRichText: true,
                ),
              ).evaluate().length,
              onGitHub: inGitHubCard(find.text('on GitHub')).evaluate().length,
            ),
            (tag: 1, comment: 1, onGitHub: 0),
          );
        },
      );

      testWidgets(
        'when Threads is clicked in its list, '
        "then the thread stands under Waiting on you, on its row GitHub's lines 42 to 43 of picker.dart.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await showThreads(tester);

          expect(
            reviewListed(
              tester,
            ).skipWhile((each) => each != 'WAITING ON YOU').take(3),
            ['WAITING ON YOU', '1', 'Lines 42–43  picker.dart'],
          );
        },
      );

      testWidgets(
        'when Ctrl K is pressed and why return typed, '
        "then Go to lists tvaldez's thread under Threads, by its lines and its first comment.",
        (tester) async {
          await openInCode(tester, backend);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'why return');

          expect(goToShown(tester), [
            'THREADS',
            '> Lines 42–43 · picker.dart | tvaldez: [Why return] when the model is picked already?',
          ]);
        },
      );

      testWidgets('when Ctrl K is pressed, why return typed and Enter pressed, '
          "then tvaldez's thread opens inline under its lines.", (
        tester,
      ) async {
        await openInCode(tester, backend);

        await pressCtrlK(tester);
        await typeInGoTo(tester, 'why return');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(gitHubCard, findsOneWidget);
      });

      testWidgets(
        'when Ask Design pages is clicked on its head, then Draft comment with "Say it keeps nothing" in the box that opens, and its agent drafts your reply, '
        'then Post review waits with your reply, and nothing goes to GitHub.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);

          await askDraftWith(tester, 'Say it keeps nothing');
          backend.draftInPageNote(
            ReviewPage.id,
            backend.pageNotes.single.$2.note!,
            'It returns so that a second pick keeps nothing.',
          );
          await letPageSettle(tester);

          expect(
            (
              post: tester.widget<Button>(postOnHead).count,
              posted: backend.reviewsPosted.length,
            ),
            (post: 1, posted: 0),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is clicked on its head, then Draft comment with "Say it keeps nothing" in the box that opens, and "And why here?" written there while the server takes it, '
        'then that box holds And why here?.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);
          final takes = Completer<void>();
          backend.notedAfter = takes.future;

          await writeIn(tester, talkCard, 'Say it keeps nothing');
          await tester.tap(inTalkCard(find.text(DraftCommentChip.label)));
          await tester.pump();
          await writeIn(tester, talkCard, 'And why here?');
          takes.complete();
          await letPageSettle(tester);

          expect(heldIn(tester, talkCard), 'And why here?');
        },
      );

      testWidgets(
        "when it is opened whole, and the review is read again before GitHub's part, as after the server restarts, and then with it, "
        "then you're still in its thread, its card in its ring.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);
          backend.tellReview(PullReview.beforeGitHub());
          await letPageSettle(tester);
          backend.tellReview(PullReview.reviewOf());
          await letPageSettle(tester);

          expect(tester.widget<GitHubThreadCard>(gitHubCard).focused, isTrue);
        },
      );

      testWidgets(
        "when Ask about it is clicked on tvaldez's comment, "
        "then your talk opens under it, its box holding the comment, quoted.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await restOn(
            tester,
            inGitHubCard(
              find.textContaining(
                'Why return when the model is picked already?',
                findRichText: true,
              ),
            ),
          );

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Ask about it')));
          await letPageSettle(tester);

          expect(
            heldIn(tester, talkCard)?.trim(),
            '> @tvaldez:\n> Why return when the model is picked already?',
          );
        },
      );

      testWidgets(
        "when the pointer rests on tvaldez's comment, "
        "then Ask about it, Open on GitHub and Copy stand after its author and when, covering neither (L431; thread-apart/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await restOn(
            tester,
            inGitHubCard(
              find.textContaining(
                'Why return when the model is picked already?',
                findRichText: true,
              ),
            ),
          );

          final note = inGitHubCard(find.byType(AgentNote)).first;
          final frame = find.ancestor(
            of: note,
            matching: find.byType(MessageFrame),
          );
          final who = tester.getRect(
            find.descendant(of: note, matching: find.textContaining('tvaldez')),
          );
          final icons = [
            for (final label in ['Ask about it', OnGitHubMark.opens, 'Copy'])
              tester.getRect(
                find.descendant(
                  of: frame.first,
                  matching: find.bySemanticsLabel(label),
                ),
              ),
          ];
          expect([
            for (final icon in icons)
              (covers: who.overlaps(icon), after: icon.left >= who.right),
          ], List.filled(3, (covers: false, after: true)));
        },
      );

      group(
        'when Ask Design pages is clicked on its head, and Draft comment with "Say it keeps nothing" in the box that opens,',
        () {
          testWidgets(
            'then the server takes your words as Draft comment in the thread, its note begun with them.',
            (tester) async {
              await startWithReview(tester, backend);
              await openReviewOnFile(tester, 'picker.dart');
              await askDesignPages(tester, reviewCode);

              await askDraftWith(tester, 'Say it keeps nothing');

              expect(
                [
                  for (final (_, entry) in backend.pageNotes)
                    (entry.kind, entry.github, entry.words, entry.asksDraft),
                ],
                [(PageEntryKind.note, 501, 'Say it keeps nothing', true)],
              );
            },
          );

          testWidgets('then nothing goes to GitHub.', (tester) async {
            await startWithReview(tester, backend);
            await openReviewOnFile(tester, 'picker.dart');
            await askDesignPages(tester, reviewCode);

            await askDraftWith(tester, 'Say it keeps nothing');

            expect(backend.reviewsPosted, isEmpty);
          });

          testWidgets(
            'then its box is empty, and your words stand over it, in your talk.',
            (tester) async {
              await startWithReview(tester, backend);
              await openReviewOnFile(tester, 'picker.dart');
              await askDesignPages(tester, reviewCode);

              await askDraftWith(tester, 'Say it keeps nothing');

              expect(
                (
                  box: heldIn(tester, talkCard),
                  words: inTalkCard(
                    find.textContaining(
                      'Say it keeps nothing',
                      findRichText: true,
                    ),
                  ).evaluate().length,
                ),
                (box: '', words: 1),
              );
            },
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and the reply its agent drafted in tvaldez's thread, where you asked for one with no words,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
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
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
            ),
          ],
        );
      });

      testWidgets(
        'when it is opened whole, '
        "then your talk says you asked for a draft, and GitHub's card shows it as your reply in your review, Pending, drafted by Design pages (gh-reply/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);

          expect(
            (
              asked: inTalkCard(
                find.text('You asked for a draft'),
              ).evaluate().length,
              whose: inPending(
                gitHubCard,
                find.textContaining('drafted by Design pages · '),
              ).evaluate().length,
              pending: inPending(
                gitHubCard,
                find.text(DraftChip.pendingLabel),
              ).evaluate().length,
              words: inPending(
                gitHubCard,
                find.textContaining(
                  'a second pick keeps nothing',
                  findRichText: true,
                ),
              ).evaluate().length,
            ),
            (asked: 1, whose: 1, pending: 1, words: 1),
          );
        },
      );

      testWidgets('when it opens, '
          'then Post review waits with your reply, and its card shows it.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker.dart');

        expect(
          (
            post: tester.widget<Button>(postOnHead).count,
            reply: inGitHubCard(find.byType(PendingReply)).evaluate().length,
          ),
          (post: 1, reply: 1),
        );
      });

      testWidgets(
        'when Edit is clicked on the draft and its words are saved changed, '
        'then the server keeps them as your edit of the draft.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await editDraftTo(tester, 'A second pick keeps nothing.');

          expect(
            [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.note, entry.words, entry.byYou),
            ],
            [('n4', 'A second pick keeps nothing.', true)],
          );
        },
      );

      testWidgets(
        'when Edit is clicked on the draft and its words are saved changed, '
        "then your reply reads as yours, from You, in the box's place (gh-reply/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await editDraftTo(tester, 'A second pick keeps nothing.');

          expect(
            (
              whose: inPending(
                gitHubCard,
                find.textContaining('You · '),
              ).evaluate().length,
              boxes: fieldOf(gitHubCard).evaluate().length,
            ),
            (whose: 1, boxes: 0),
          );
        },
      );

      testWidgets(
        'when Delete is clicked on the draft, and "Why keep it?" sent from the box that takes its place, '
        'then the server takes your words as your reply on GitHub, and nothing for its agent (gh-reply/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await tester.tap(
            inPending(gitHubCard, find.bySemanticsLabel('Delete')),
          );
          await letPageSettle(tester);
          await sendIn(tester, gitHubCard, 'Why keep it?');

          expect(
            [
              backend.reviewDraftsDiscarded,
              backend.reviewComments,
              backend.pageNotes,
            ],
            [
              [(ReviewPage.id, 'n4')],
              [(ReviewPage.id, 501, 'Why keep it?')],
              isEmpty,
            ],
          );
        },
      );

      testWidgets(
        'when Edit is clicked on the draft, its words saved changed are refused, and saved again, '
        'then the server keeps them as your edit of the draft, and nothing goes to its agent.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
          await letPageSettle(tester);
          await writeInDraft(
            tester,
            gitHubCard,
            'A second pick keeps nothing.',
          );
          backend.pageRefusals[ReviewPage.id] = 'the review moved on';
          await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);
          backend.pageRefusals.remove(ReviewPage.id);
          await pressInDraft(tester, gitHubCard, DraftInPlace.saveLabel);

          expect(
            [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.note, entry.words, entry.byYou),
            ],
            [('n4', 'A second pick keeps nothing.', true)],
          );
          expect(backend.pageNotes, isEmpty);
        },
      );

      testWidgets(
        'when Delete is clicked on the draft, '
        'then the server discards it, and the card shows no reply of yours (gh-reply/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await tester.tap(
            inPending(gitHubCard, find.bySemanticsLabel('Delete')),
          );
          await letPageSettle(tester);

          expect(
            [
              backend.reviewDraftsDiscarded,
              inGitHubCard(find.byType(PendingReply)).evaluate().length,
            ],
            [
              [(ReviewPage.id, 'n4')],
              0,
            ],
          );
        },
      );

      testWidgets(
        'when Post review sent the draft, '
        "then GitHub's card holds it as your comment, under tvaldez's, and no reply of yours waits (A724).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          backend.postedInPageNote(
            ReviewPage.id,
            'n4',
            url: 'https://github.com/acme/rocket-sled/pull/212#r601',
          );
          await letPageSettle(tester);

          expect(
            (
              posted: find
                  .descendant(
                    of: inGitHubCard(find.byType(PostedComment)),
                    matching: find.textContaining(
                      'a second pick keeps nothing',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              reply: inGitHubCard(find.byType(PendingReply)).evaluate().length,
              under:
                  tester
                      .getTopLeft(inGitHubCard(find.byType(PostedComment)))
                      .dy >
                  tester
                      .getTopLeft(
                        inGitHubCard(
                          find.textContaining(
                            'Why return when the model is picked already?',
                            findRichText: true,
                          ),
                        ),
                      )
                      .dy,
            ),
            (posted: 1, reply: 0, under: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its notes going together, the reply its agent drafted in tvaldez's thread where you asked for one, and your write after the draft not sent yet, "
    'when Threads is clicked in its list, '
    "then the thread's row says it waits for Send notes, your write its last word, not Draft.",
    (tester) async {
      final backend = PullReview.backend(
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
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime(2026, 11, 23, 11, 2),
            id: 'n5',
            note: 'n4',
            words: 'It returns so that a second pick keeps nothing.',
          ),
          PageEntry(
            kind: PageEntryKind.write,
            at: DateTime(2026, 11, 23, 11, 5),
            id: 'n6',
            note: 'n4',
            words: 'Or say a second pick never comes.',
          ),
        ],
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await showThreads(tester);

      expect(
        (
          waits: reviewListed(tester).contains('Waits for Send notes'),
          draft: reviewListed(tester).contains('DRAFT'),
        ),
        (waits: true, draft: false),
      );
    },
  );

  group(
    "Given PR #212's review given the window, your question in tvaldez's thread and its agent's answer, opened,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'Why return here?',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'So that a second pick keeps nothing.',
            ),
          ],
        );
      });

      testWidgets(
        'when Make it the draft is clicked on its answer, '
        "then the server makes the answer the thread's draft, drafted by its agent.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await restOn(
            tester,
            inTalkCard(
              find.textContaining(
                'So that a second pick keeps nothing.',
                findRichText: true,
              ),
            ),
          );

          await tester.tap(
            inTalkCard(find.bySemanticsLabel('Make it the draft')),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.note, entry.words, entry.byYou),
            ],
            [('n4', 'So that a second pick keeps nothing.', false)],
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub with no words of yours in it, opened,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when Resolve here is clicked on its head, '
        "then the server resolves it here, GitHub's thread stays unresolved, and nothing goes to GitHub.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
          await letPageSettle(tester);

          expect(backend.reviewThreadsResolved, [(ReviewPage.id, 501)]);
          expect(
            (
              onGitHub: backend
                  .reviewOf(ReviewPage.id)
                  ?.github
                  ?.threadOf(501)
                  ?.resolved,
              posted: backend.reviewsPosted.length,
            ),
            (onGitHub: false, posted: 0),
          );
        },
      );

      testWidgets(
        'when Resolve here is clicked on its head, the server holding it, and 10 s pass, '
        "then its row in the list's Threads says On its way (A425's answer 2).",
        (tester) async {
          backend.notedAfter = Completer<void>().future;
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
          await tester.pump();
          await tester.pump(Acts.wait);
          await letPageSettle(tester);
          await showThreads(tester);

          expect(reviewListed(tester), contains('On its way'));
        },
      );

      testWidgets(
        'when Resolve here is clicked on its head, then the line it folds to, and Ask Design pages on its head, '
        'then the box that opens says that writing there reopens it (L732).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
          await letPageSettle(tester);
          await tester.tap(find.byType(GitHubThreadFold));
          await letPageSettle(tester);
          await askDesignPages(tester, reviewCode);

          expect(inTalkCard(find.text('Write to reopen it')), findsOneWidget);
        },
      );

      testWidgets('when Resolve here is clicked on its head, '
          "then its row stands under Resolved in the list's Threads.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

        await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
        await letPageSettle(tester);
        await showThreads(tester);

        expect(
          (
            resolved: reviewListed(tester).contains('RESOLVED'),
            waiting: reviewListed(tester).contains('WAITING ON YOU'),
          ),
          (resolved: true, waiting: false),
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread resolved on GitHub, "
    'when the line it folds to is clicked, and Ask Design pages on its head, '
    'then the box that opens asks for a note for Design pages, as writing there leaves it resolved (L732).',
    (tester) async {
      final thread = PullReview.thread;
      await startWithReview(
        tester,
        PullReview.backend(
          github: PullReview.githubOf(
            threads: [
              ReviewGitHubThread(
                id: thread.id,
                path: thread.path,
                line: thread.line,
                startLine: thread.startLine,
                side: thread.side,
                commit: thread.commit,
                resolved: true,
                comments: thread.comments,
              ),
            ],
          ),
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await tester.tap(find.byType(GitHubThreadFold));
      await letPageSettle(tester);
      await askDesignPages(tester, reviewCode);

      expect(
        inTalkCard(find.text('Write a note for Design pages')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its notes going together, and your reply in tvaldez's thread on the picker's lines 42 to 43 not sent yet, "
    'when Threads is clicked in its list, '
    "then the thread stands under Answered, its row saying it waits for Send notes, none under Waiting on you.",
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime(2026, 11, 23, 11),
            id: 'n4',
            note: 'n4',
            words: 'It returns so that a second pick keeps nothing.',
            path: '${ReviewPage.picker}:42-43',
            github: 501,
          ),
        ],
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await showThreads(tester);

      expect(
        (
          waiting: reviewListed(tester).contains('WAITING ON YOU'),
          answered: reviewListed(
            tester,
          ).skipWhile((each) => each != 'ANSWERED').take(3).join(' / '),
          waits: reviewListed(tester).contains('Waits for Send notes'),
        ),
        (
          waiting: false,
          answered: 'ANSWERED / 1 / Lines 42–43  picker.dart',
          waits: true,
        ),
      );
    },
  );

  group(
    "Given PR #212's review given the window, its notes going together, your reply in tvaldez's thread on the picker's lines 42 to 43 not sent yet, and his comment on GitHub after it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime.utc(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ],
          github: PullReview.githubOf(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                commit: ReviewPage.second,
                comments: [
                  ...PullReview.thread.comments,
                  ReviewGitHubComment(
                    id: 502,
                    who: 'tvaldez',
                    at: DateTime.utc(2026, 11, 23, 12),
                    body: 'Does a second pick ever come?',
                  ),
                ],
              ),
            ],
          ),
        );
      });

      testWidgets('when Threads is clicked in its list, '
          'then the thread stands under Waiting on you, none under Answered.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await showThreads(tester);

        expect(
          (
            waiting: reviewListed(
              tester,
            ).skipWhile((each) => each != 'WAITING ON YOU').take(3).join(' / '),
            answered: reviewListed(tester).contains('ANSWERED'),
          ),
          (
            waiting: 'WAITING ON YOU / 1 / Lines 42–43  picker.dart',
            answered: false,
          ),
        );
      });

      testWidgets(
        'when Threads is clicked in its list, '
        "then the thread's row doesn't say it waits for Send notes, his comment its last word.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await showThreads(tester);

          expect(
            (
              row: reviewListed(tester).contains('Lines 42–43  picker.dart'),
              waits: reviewListed(tester).contains('Waits for Send notes'),
            ),
            (row: true, waits: false),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then its Threads key counts the thread waiting on you, as the phone\'s Threads does.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(reviewKeysRead(tester), contains('Threads 1'));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window as you-there, its notes going together, your reply in tvaldez's thread on the picker's lines 42 to 43 not sent yet, and your own comment on GitHub after it, "
    'when Threads is clicked in its list, '
    "then the thread stands under Answered, its row not saying it waits for Send notes.",
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime.utc(2026, 11, 23, 11),
            id: 'n4',
            note: 'n4',
            words: 'It returns so that a second pick keeps nothing.',
            path: '${ReviewPage.picker}:42-43',
            github: 501,
          ),
        ],
        github: ReviewGitHub(
          talk: PullReview.githubOf().talk,
          login: 'you-there',
          threads: [
            ReviewGitHubThread(
              id: 501,
              path: ReviewPage.picker,
              line: 43,
              startLine: 42,
              side: CodeSide.head,
              commit: ReviewPage.second,
              comments: [
                ...PullReview.thread.comments,
                ReviewGitHubComment(
                  id: 502,
                  who: 'you-there',
                  at: DateTime.utc(2026, 11, 23, 12),
                  body: 'It never keeps a second pick.',
                ),
              ],
            ),
          ],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await showThreads(tester);

      expect(
        (
          answered: reviewListed(
            tester,
          ).skipWhile((each) => each != 'ANSWERED').take(3).join(' / '),
          waits: reviewListed(tester).contains('Waits for Send notes'),
        ),
        (answered: 'ANSWERED / 1 / Lines 42–43  picker.dart', waits: false),
      );
    },
  );

  group(
    "Given PR #212's review given the window before GitHub's part of it is read, and your question in tvaldez's thread on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'Why return here?',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ]),
          review: ReviewPage.reviewOf(
            source: ReviewSource.pr,
            url: PullReview.url,
            title: PullReview.title,
          ),
        ),
      );

      testWidgets('when it opens, '
          'then your question stands open under its lines.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker.dart');

        expect(
          find.descendant(
            of: inReviewCode(find.byType(NoteCard)),
            matching: find.textContaining(
              'Why return here?',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when "And why here?" is written in its box, and GitHub\'s part comes, '
        "then your talk's box still holds And why here?, under GitHub's card.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await tester.enterText(fieldOf(talkCard), 'And why here?');
          await tester.pump();
          backend.tellReview(PullReview.reviewOf());
          await letPageSettle(tester);

          expect(
            (
              box: heldIn(tester, talkCard),
              under:
                  tester.getTopLeft(talkCard).dy >=
                  tester.getBottomLeft(gitHubCard).dy,
            ),
            (box: 'And why here?', under: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note in tvaldez's thread asking to discuss the alphabetical index, and the picker's line 12 clicked, "
    'when Ctrl K is pressed and alphabetical index typed, '
    "then Go to lists tvaldez's thread under Threads, by its lines and your note's words.",
    (tester) async {
      await openInCode(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'Please discuss the alphabetical index.',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ],
        ),
      );

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'alphabetical index');

      expect(goToShown(tester), [
        'THREADS',
        '> Lines 42–43 · picker.dart | Please discuss the [alphabetical index].',
      ]);
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub outdated, its lines since changed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: ReviewGitHub(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                originalLine: 43,
                originalStartLine: 42,
                side: CodeSide.head,
                commit: ReviewPage.first,
                outdated: true,
                comments: PullReview.thread.comments,
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when its pile at the picker's foot is clicked, "
        'then the thread stands open in it, on lines 42 to 43 as they were, outdated.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await takeCodeToFoot(tester);

          await tester.tap(
            inReviewCode(
              find.text('1 outdated thread: its lines have changed'),
            ),
          );
          await letPageSettle(tester);

          expect(
            find
                .descendant(
                  of: gitHubCard,
                  matching: find.text('Lines 42–43 · outdated'),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, you as you-there on GitHub, and tvaldez's thread, with your answer after tvaldez's comment,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: ReviewGitHub(
            login: 'you-there',
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                commit: ReviewPage.second,
                comments: [
                  ...PullReview.thread.comments,
                  ReviewGitHubComment(
                    id: 502,
                    who: 'You-There',
                    at: DateTime.utc(2026, 11, 22, 17),
                    body: 'So that a second pick keeps nothing.',
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets('when Threads is clicked in its list, '
          'then the thread stands under Answered.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await showThreads(tester);

        expect(
          (
            answered: reviewListed(tester).contains('ANSWERED'),
            waiting: reviewListed(tester).contains('WAITING ON YOU'),
          ),
          (answered: true, waiting: false),
        );
      });

      testWidgets('when it is opened whole, '
          'then your comment on GitHub is drawn as You.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await openGitHubThread(tester);

        expect(
          inGitHubCard(
            find.textContaining(RegExp('^You · ')),
          ).evaluate().length,
          1,
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, and your note on the picker's lines 42 to 43, opened,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: [ReviewPage.note]));

      testWidgets(
        'when Draft comment is clicked with "Say it twice" in its box, '
        "then the server asks its agent for your comment in your note's thread, with your words.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openWhole(tester, inReviewCode(find.byType(NoteCard)));

          await tester.enterText(
            find.descendant(
              of: inReviewCode(find.byType(NoteCard)),
              matching: find.byType(EditableText),
            ),
            'Say it twice',
          );
          await letFootOpen(tester);
          await tester.tap(
            find.descendant(
              of: inReviewCode(find.byType(NoteCard)),
              matching: find.text(DraftCommentChip.label),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.kind, entry.note, entry.words, entry.asksDraft),
            ],
            [(PageEntryKind.write, 'n1', 'Say it twice', true)],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note on the picker's lines 42 to 43 and the comment its agent drafted on them, "
    'when it is opened whole, '
    "then GitHub's card stands over it, the draft in it as your comment, drafted by its agent (thread-apart/p1 A).",
    (tester) async {
      final backend = PullReview.backend(
        github: PullReview.githubOf(threads: const []),
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openWhole(tester, inReviewCode(find.byType(NoteCard)));

      // tvaldez's own thread stands on those lines too.
      final card = find.ancestor(
        of: inPending(
          gitHubCard,
          find.textContaining('drafted by Design pages · '),
        ),
        matching: find.byType(GitHubThreadCard),
      );
      expect(
        (
          cards: card.evaluate().length,
          over: tester.getBottomLeft(card).dy <= tester.getTopLeft(talkCard).dy,
        ),
        (cards: 1, over: true),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and your note on the review itself, "
    'when Conversation and the note are opened, '
    'then its card has no Draft comment.',
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.itselfNote]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);
      await openWhole(tester, inConversation(find.byType(NoteCard)));

      expect(
        (
          card: inConversation(find.byType(NoteCard)).evaluate().length,
          draft: find
              .descendant(
                of: inConversation(find.byType(NoteCard)),
                matching: find.text(DraftCommentChip.label),
              )
              .evaluate()
              .length,
        ),
        (card: 1, draft: 0),
      );
    },
  );
}
