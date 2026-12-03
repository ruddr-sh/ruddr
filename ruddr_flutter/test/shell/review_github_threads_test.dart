import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show
        DraftCommentChip,
        GitHubThreadCard,
        GitHubThreadFold,
        NoteCard,
        NoteFold,
        ThreadDraft;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_go_to_test.dart' show openInCode;
import 'review_notes_test.dart' show line43, line44, standsBetween;
import 'review_outdated_test.dart' show showThreads;

// A PR's threads on GitHub inline among the review's own (A197; review.md,
// *A GitHub thread*): GitHub on each one's head and on its comments, folded
// under its lines until a click opens it; Ask about it quotes a comment
// into its box, Draft comment asks the agent for your reply, which stands
// in the thread until Post review, and Resolve resolves it here alone; an
// outdated one piles at its file's foot.

/// tvaldez's thread on GitHub in the code, folded and open.
Finder get gitHubFold => inReviewCode(find.byType(GitHubThreadFold));
Finder get gitHubCard => inReviewCode(find.byType(GitHubThreadCard));
Finder inGitHubCard(Finder finder) =>
    find.descendant(of: gitHubCard, matching: finder);

/// The box of the thread open, and what it holds.
Finder get cardBox => inGitHubCard(find.byType(EditableText));
String boxWords(WidgetTester tester) =>
    tester.widget<EditableText>(cardBox).controller.text;

/// Clicks the folded thread open, and waits out what that moves.
Future<void> openGitHubThread(WidgetTester tester) async {
  await tester.tap(gitHubFold);
  await letPageSettle(tester);
}

/// Writes [words] in the open thread's box.
Future<void> writeInCard(WidgetTester tester, String words) async {
  await tester.enterText(cardBox, words);
  await tester.pump();
}

/// Writes [words] in the open thread's box, clicks Draft comment under
/// it, and waits out what that moves.
Future<void> askDraftWith(WidgetTester tester, String words) async {
  await writeInCard(tester, words);
  await tester.tap(inGitHubCard(find.text(DraftCommentChip.label)));
  await letPageSettle(tester);
}

/// Clicks Edit on the open thread's draft, writes [words] in its box in
/// place of the draft's, sends them, and waits out what each moves.
Future<void> editDraftTo(WidgetTester tester, String words) async {
  await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
  await letPageSettle(tester);
  await writeInCard(tester, words);
  await tester.tap(inGitHubCard(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

/// Rests a mouse on [finder], and waits out what that moves.
Future<void> restOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(finder));
  await mouse.moveTo(tester.getCenter(finder));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when it opens, '
        "then the thread stands folded between line 43 and line 44, on GitHub's lines 42 to 43.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              lines: find
                  .descendant(
                    of: gitHubFold,
                    matching: find.text('Lines 42–43'),
                  )
                  .evaluate()
                  .length,
              between: standsBetween(
                tester,
                gitHubFold,
                above: line43,
                below: line44,
              ),
            ),
            (lines: 1, between: true),
          );
        },
      );

      testWidgets(
        'when its folded line is clicked, '
        "then its card opens with GitHub on its head and tvaldez's comment on GitHub.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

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
            (tag: 1, comment: 1, onGitHub: 1),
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
        'when Draft comment is clicked with "Say it keeps nothing" in the thread\'s box, and its agent drafts your reply, '
        'then Post review waits with your reply, and nothing goes to GitHub.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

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
        'when Draft comment is clicked with "Say it keeps nothing" in the thread\'s box, and "And why here?" written while the server takes it, '
        "then the thread's box holds And why here?.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);
          final takes = Completer<void>();
          backend.notedAfter = takes.future;

          await writeInCard(tester, 'Say it keeps nothing');
          await tester.tap(inGitHubCard(find.text(DraftCommentChip.label)));
          await tester.pump();
          await writeInCard(tester, 'And why here?');
          takes.complete();
          await letPageSettle(tester);

          expect(boxWords(tester), 'And why here?');
        },
      );

      testWidgets(
        "when its folded line is clicked, and the review is read again before GitHub's part, as after the server restarts, and then with it, "
        'then its card stands open.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openGitHubThread(tester);
          backend.tellReview(PullReview.beforeGitHub());
          await letPageSettle(tester);
          backend.tellReview(PullReview.reviewOf());
          await letPageSettle(tester);

          expect(gitHubCard, findsOneWidget);
        },
      );

      testWidgets("when Ask about it is clicked on tvaldez's comment, "
          "then the thread's box holds the comment, quoted.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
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
          boxWords(tester).trim(),
          '> @tvaldez:\n> Why return when the model is picked already?',
        );
      });

      group(
        'when Draft comment is clicked with "Say it keeps nothing" in the thread\'s box,',
        () {
          testWidgets(
            'then the server takes your words as Draft comment in the thread, its note begun with them.',
            (tester) async {
              await startWithReview(tester, backend);
              await openReviewExpanded(tester);
              await openGitHubThread(tester);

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
            await openReviewExpanded(tester);
            await openGitHubThread(tester);

            await askDraftWith(tester, 'Say it keeps nothing');

            expect(backend.reviewsPosted, isEmpty);
          });

          testWidgets(
            "then the thread's box is empty, and your words stand under tvaldez's comment.",
            (tester) async {
              await startWithReview(tester, backend);
              await openReviewExpanded(tester);
              await openGitHubThread(tester);

              await askDraftWith(tester, 'Say it keeps nothing');

              expect(
                (
                  box: boxWords(tester),
                  words: inGitHubCard(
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
        'when its folded line is clicked, '
        'then its card says you asked for a draft, and shows the draft as your reply, drafted by its agent.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openGitHubThread(tester);

          expect(
            (
              asked: inGitHubCard(
                find.text('You asked for a draft'),
              ).evaluate().length,
              whose: inGitHubCard(
                find.textContaining('your reply, drafted by '),
              ).evaluate().length,
              words: find
                  .descendant(
                    of: inGitHubCard(find.byType(ThreadDraft)),
                    matching: find.textContaining(
                      'a second pick keeps nothing',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (asked: 1, whose: 1, words: 1),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then Post review waits with your reply, and the folded line says Draft.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              post: tester.widget<Button>(postOnHead).count,
              draft: find
                  .descendant(of: gitHubFold, matching: find.text('DRAFT'))
                  .evaluate()
                  .length,
            ),
            (post: 1, draft: 1),
          );
        },
      );

      testWidgets('when Edit is clicked on the draft, '
          "then the thread's box holds its words.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openGitHubThread(tester);

        await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
        await letPageSettle(tester);

        expect(
          boxWords(tester),
          'It returns so that a second pick keeps nothing.',
        );
      });

      testWidgets(
        'when Edit is clicked on the draft and its words are sent changed, '
        'then the server keeps them as your edit of the draft.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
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
        'when Edit is clicked on the draft and its words are sent changed, '
        "then the draft reads as your reply as you edited it, and the thread's box is empty.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

          await editDraftTo(tester, 'A second pick keeps nothing.');

          expect(
            (
              whose: inGitHubCard(
                find.text('your reply, as you edited it'),
              ).evaluate().length,
              box: boxWords(tester),
            ),
            (whose: 1, box: ''),
          );
        },
      );

      testWidgets(
        'when Edit is clicked on the draft, then Discard, and "Why keep it?" sent from its box, '
        'then the server takes your words for its agent, and keeps no draft of yours.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
          await letPageSettle(tester);
          await tester.tap(inGitHubCard(find.bySemanticsLabel('Discard')));
          await letPageSettle(tester);
          await writeInCard(tester, 'Why keep it?');
          await tester.tap(inGitHubCard(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.kind, entry.note, entry.words),
            ],
            [(PageEntryKind.write, 'n4', 'Why keep it?')],
          );
          expect(backend.reviewDrafts, isEmpty);
        },
      );

      testWidgets(
        'when Edit is clicked on the draft, its words sent changed are refused, and sent again, '
        'then the server keeps them as your edit of the draft, and nothing goes to its agent.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Edit')));
          await letPageSettle(tester);
          await writeInCard(tester, 'A second pick keeps nothing.');
          backend.pageRefusals[ReviewPage.id] = 'the review moved on';
          await tester.tap(inGitHubCard(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);
          backend.pageRefusals.remove(ReviewPage.id);
          await tester.tap(inGitHubCard(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);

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

      testWidgets('when Discard is clicked on the draft, '
          'then the server discards it, and the card shows no draft.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openGitHubThread(tester);

        await tester.tap(inGitHubCard(find.bySemanticsLabel('Discard')));
        await letPageSettle(tester);

        expect(backend.reviewDraftsDiscarded, [(ReviewPage.id, 'n4')]);
        expect(inGitHubCard(find.byType(ThreadDraft)), findsNothing);
      });

      testWidgets('when Post review sent the draft, '
          'then the card says it is posted on GitHub, and shows no draft.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openGitHubThread(tester);

        backend.postedInPageNote(
          ReviewPage.id,
          'n4',
          url: 'https://github.com/acme/rocket-sled/pull/212#r601',
        );
        await letPageSettle(tester);

        expect(
          (
            posted: inGitHubCard(
              find.textContaining('Posted on GitHub'),
            ).evaluate().length,
            draft: inGitHubCard(find.byType(ThreadDraft)).evaluate().length,
          ),
          (posted: 1, draft: 0),
        );
      });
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
          await openReviewExpanded(tester);
          await openGitHubThread(tester);
          await restOn(
            tester,
            inGitHubCard(
              find.textContaining(
                'So that a second pick keeps nothing.',
                findRichText: true,
              ),
            ),
          );

          await tester.tap(
            inGitHubCard(find.bySemanticsLabel('Make it the draft')),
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
        'when Resolve is clicked on its head, '
        "then the server resolves it here, GitHub's thread stays unresolved, and nothing goes to GitHub.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openGitHubThread(tester);
          await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve')));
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

      testWidgets('when Resolve is clicked on its head, '
          "then its row stands under Resolved in the list's Threads.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openGitHubThread(tester);
        await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

        await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve')));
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
          'then your question stands folded under its lines.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          find.descendant(
            of: inReviewCode(find.byType(NoteFold)),
            matching: find.textContaining(
              'Why return here?',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its folded line is clicked, "And why here?" written in its box, and GitHub\'s part comes, '
        "then the open thread's box holds And why here?.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewCode(find.byType(NoteFold)));
          await letPageSettle(tester);

          await tester.enterText(
            find.descendant(
              of: inReviewCode(find.byType(NoteCard)),
              matching: find.byType(EditableText),
            ),
            'And why here?',
          );
          await tester.pump();
          backend.tellReview(PullReview.reviewOf());
          await letPageSettle(tester);

          expect(boxWords(tester), 'And why here?');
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
        'then the thread stands folded in it, on lines 42 to 43 as they were, outdated.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await takeCodeToFoot(tester);

          await tester.tap(
            inReviewCode(find.text('1 outdated, its lines since changed')),
          );
          await letPageSettle(tester);

          expect(
            find
                .descendant(
                  of: gitHubFold,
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

      testWidgets('when its folded line is clicked, '
          'then your comment on GitHub is drawn as You.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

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
          await openReviewExpanded(tester);
          await tester.tap(inReviewCode(find.byType(NoteFold)));
          await letPageSettle(tester);

          await tester.enterText(
            find.descendant(
              of: inReviewCode(find.byType(NoteCard)),
              matching: find.byType(EditableText),
            ),
            'Say it twice',
          );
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
    'when its folded line is clicked, '
    'then its card shows the draft as your comment, drafted by its agent.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(inReviewCode(find.byType(NoteFold)));
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: inReviewCode(find.byType(ThreadDraft)),
          matching: find.textContaining('your comment, drafted by '),
        ),
        findsOneWidget,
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
      await tester.tap(inConversation(find.byType(NoteFold)));
      await letPageSettle(tester);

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
