import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourMessage;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;

import '../support/calls.dart' show containerOf;
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_itself_test.dart' show cardAlone, noteOnTheReview;
import 'review_outdated_test.dart'
    show card, clickRowInThreads, inIt, line44, pile, standsRightUnder;

// A review's card open off screen holds nothing (A513; review.md, *The
// thread you're in holds still*): under the docked panel's list, or behind
// Conversation, an agent's new head goes in as it comes, the card still
// open, at its new place as you come back to it.

/// The review with your note on the picker's line 41, pushed down to 44 by
/// the third commit, which adds helpers.dart.
Review pushedTo44() => ReviewPage.atThird(
  files: [...ReviewPage.reviewOf().files, ReviewPage.helpersFile],
  places: {'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head)},
);

/// The review with your note on the picker's line 41, pushed down to 101 by
/// the third commit, which writes sixty lines at the picker's top.
Review sixtyOverIt() => ReviewPage.atThird(
  files: [
    ReviewFile(
      path: ReviewPage.picker,
      changes: [
        ReviewChange(
          id: 'top',
          newStart: 1,
          newCount: 60,
          commits: const [ReviewPage.third],
          lines: [
            for (var line = 1; line <= 60; line++)
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: line,
                text: '// Note $line of sixty.',
                commit: ReviewPage.third,
              ),
          ],
        ),
        ReviewPage.pushedDown(ReviewPage.pickChange, 60),
        ReviewPage.pushedDown(ReviewPage.keepChange, 60),
      ],
    ),
  ],
  places: {'n1': (path: '${ReviewPage.picker}:101', side: CodeSide.head)},
);

/// The row of helpers.dart, which the third commit adds, in the review's
/// list on Files.
Finder get helpersRow => inReviewList(find.text('helpers.dart'));

void main() {
  readsSemantics();

  group('Given the review docked beside Design pages, no note on it yet,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when a note on the review is written with Note and sent, Send notes is clicked, an agent's third commit then adds helpers.dart, and Files is clicked, "
      'then its list holds helpers.dart, no commit waiting.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);

        await noteOnTheReview(tester, 'Split it in two?');
        await tester.tap(inReview(findTip(RegExp('^Send notes'))));
        await letPageSettle(tester);
        backend.tellReview(pushedTo44());
        await settle(tester);
        await tester.tap(inReviewList(find.text('Files')));
        await letPageSettle(tester);

        expect(
          (
            helpers: helpersRow.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (helpers: 1, waits: 0),
        );
      },
    );

    testWidgets(
      "when a note on the review is written with Note and sent, an agent's third commit then comes, and the list's button is clicked, folding it, "
      "then the note's card stands alone in the code's place, no commit waiting.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);

        await noteOnTheReview(tester, 'Split it in two?');
        backend.tellReview(pushedTo44());
        await settle(tester);
        await tester.tap(listButton);
        await settle(tester);

        expect(
          (
            alone: cardAlone.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (alone: 1, waits: 0),
        );
      },
    );
  });

  group(
    "Given the review docked beside Design pages, your note on the picker's line 41, and its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
        ),
      );

      /// Opens the review docked, its list shown, and the thread from its
      /// row in Threads.
      Future<void> openDocked(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showReviewList(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
      }

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and the list is then shown over it, "
        'then no commit waits.',
        (tester) async {
          await openDocked(tester);

          backend.tellReview(pushedTo44());
          await settle(tester);
          await showReviewList(tester);
          await settle(tester);

          expect(commitWaits, findsNothing);
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, the list is shown over it and folded again, and a force-push then takes the branch back to its second commit, "
        'then its card stands open right under line 44, a commit waiting.',
        (tester) async {
          await openDocked(tester);

          backend.tellReview(pushedTo44());
          await settle(tester);
          await showReviewList(tester);
          await settle(tester);
          await tester.tap(listButton);
          await settle(tester);
          backend.tellReview(
            ReviewPage.reviewOf(
              state: ReviewPage.stateOf(
                places: {
                  'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
                },
              ),
            ),
          );
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              under: standsRightUnder(tester, card, line44),
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, under: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when the list is shown over it, an agent's third commit rewrites its lines, and the list is folded again, "
        "then its card stands open in the pile at the picker's foot, in the code's view, no commit waiting.",
        (tester) async {
          await openDocked(tester);

          await showReviewList(tester);
          backend.tellReview(
            ReviewPage.atThird(
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);
          await tester.tap(listButton);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              inPile: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, inPile: true, inView: true, waits: 0),
          );
        },
      );

      testWidgets(
        "when And here? is typed in its box, the list is shown over it, an agent's third commit pushes its lines down to 44, and the list is folded again, "
        'then its card stands open right under line 44 with your words in its box, no commit waiting.',
        (tester) async {
          await openDocked(tester);

          await tester.enterText(
            find.descendant(of: card, matching: find.byType(EditableText)),
            'And here?',
          );
          await showReviewList(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);
          await tester.tap(listButton);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              under: standsRightUnder(tester, card, line44),
              words: find
                  .descendant(of: card, matching: find.text('And here?'))
                  .evaluate()
                  .length,
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, under: true, words: 1, waits: 0),
          );
        },
      );
    },
  );

  group(
    "Given the review docked beside Design pages, its card scrolled out of the chat by forty messages after it, your note on the picker's line 41, and its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.movedNote]),
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              places: {
                'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
              },
            ),
          ),
          lines: [
            for (var n = 1; n <= 40; n++)
              YourMessage(
                id: 'after-$n',
                at: DateTime(2026, 11, 6, 14, n),
                text: 'Ask $n of forty.',
              ),
          ],
        ),
      );

      /// Opens the review docked, its list shown, and the thread from its
      /// row in Threads.
      Future<void> openDocked(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showReviewList(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
      }

      testWidgets(
        "when the chat's Decisions is clicked, an agent's third commit pushes its lines down to 44 while they show, and the review is then opened again in their place, "
        'then its card stands open right under line 44, no commit waiting.',
        (tester) async {
          await openDocked(tester);

          await tester.tap(doorTo(PanelKind.decisions));
          await letPageSettle(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);
          await openReviewDocked(tester);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              under: standsRightUnder(tester, card, line44),
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, under: true, waits: 0),
          );
        },
      );

      testWidgets(
        "when the chat's Decisions is clicked, an agent's third commit writes sixty lines over its own while they show, and the review is then opened again in their place, "
        "then its card stands where it stood in the code's view, no commit waiting.",
        (tester) async {
          await openDocked(tester);
          final stood = tester.getTopLeft(card).dy;

          await tester.tap(doorTo(PanelKind.decisions));
          await letPageSettle(tester);
          backend.tellReview(sixtyOverIt());
          await settle(tester);
          await openReviewDocked(tester);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
              stands: tester.getTopLeft(card).dy,
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, inView: true, stands: stood, waits: 0),
          );
        },
      );

      testWidgets(
        "when the chat's Decisions is clicked, an agent's third commit writes sixty lines over its own while they show, and the panel then goes back to Code, "
        "then its card stands where it stood in the code's view, no commit waiting.",
        (tester) async {
          await openDocked(tester);
          final stood = tester.getTopLeft(card).dy;

          await tester.tap(doorTo(PanelKind.decisions));
          await letPageSettle(tester);
          backend.tellReview(sixtyOverIt());
          await settle(tester);
          containerOf(
            tester,
          ).read(sidePanelProvider.notifier).choose(PanelKind.code);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
              stands: tester.getTopLeft(card).dy,
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, inView: true, stands: stood, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the PR's review given the window, no thread on GitHub, and your note on lines 42 to 43 open from its row in Threads, "
    'when Conversation is clicked in its list, and an agent pushes a third commit to the PR as it shows, '
    'then Conversation still shows, no commit waiting.',
    (tester) async {
      final noThreads = PullReview.githubOf(threads: const []);
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note]),
        review: PullReview.reviewOf(github: noThreads),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await clickRowInThreads(tester, 'Lines 42–43  picker.dart');

      await openConversation(tester);
      backend.tellReview(PullReview.atThird(github: noThreads));
      await settle(tester);

      expect(
        (
          conversation: conversation.evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (conversation: 1, waits: 0),
      );
    },
  );
}
