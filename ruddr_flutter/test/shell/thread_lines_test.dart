import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show ThreadWhole, ThreadsFind;
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardLook;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PendingReply;

import '../support/decision_read.dart' show allAt, topsOf;
import '../support/descendant.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_lines.dart';
import '../support/threads.dart';
import 'review_github_threads_test.dart' show gitHubCard;
import 'review_notes_test.dart' show line44;
import 'review_outdated_test.dart' show short;
import 'review_threads_stand_test.dart'
    show agentDrafts, lineLaidOut, sentBackend;

// A long thread at a glance (threads.md, *A long thread, at a glance*; design
// page 144; thread-lines/p1 A), the same in the one card of a note, of
// GitHub's thread and of a chat's: its first message, your last question that
// was answered and all since stand whole, with what's new to you; each earlier
// message is a line, which a click opens where it stands; and past four lines
// the oldest go into one row. What you open stays open.

/// Your note's thread's card on the picker's lines 42 to 43.
Finder get card => noteCardOf('n1');

/// Holds Alt down, clicks [finder], and lets go.
Future<void> altClick(WidgetTester tester, Finder finder) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await tester.tap(finder);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
}

/// Opens Design pages' Threads on [thread] in them, whose messages [said]
/// tells, and waits out what that moves.
Future<ThreadedBackend> showSaid(
  WidgetTester tester,
  ChatThread thread,
  List<Said> said,
) async {
  final backend = chatSaying(thread, said);
  await showThreads(tester, backend);
  return backend;
}

void main() {
  readsSemantics();

  group(
    "Given the review given the window, your note on lines 42 to 43 with its agent's answer, and two more questions of yours answered,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them(long('Yes, a second pick keeps nothing.')),
            you(long('Then should _keep come first?')),
            them(long('No, it stores the pick.')),
            you('And when the model is null?'),
            them('It never is: the list has one at least.'),
          ]),
        ),
      );

      testWidgets(
        'when it opens, '
        'then your note, your last question and its answer stand whole, and each message between them is a line (thread-lines/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(standsIn(tester, card), [
            'Return before keeping it?',
            'line Yes, a second pick keeps nothing.',
            'line Then should _keep come first?',
            'line No, it stores the pick.',
            'And when the model is null?',
            'It never is: the list has one at least.',
          ]);
        },
      );

      testWidgets('when a line is clicked, '
          'then its first line stays where it stood, frame by frame.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final first = firstWordsIn(card, 'Yes, a second pick keeps nothing.');
        final stood = tester.getTopLeft(first).dy;

        await tester.tap(first);
        final tops = await topsOf(tester, first);

        expect(tops, allAt(stood));
      });

      testWidgets(
        'when a line is clicked, '
        'then its message opens under it, whole, and the others stay lines.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(
            earlierLine(card, 'Yes, a second pick keeps nothing.'),
          );
          await letPageSettle(tester);

          expect(
            (
              stands: standsIn(tester, card).take(3).join('\n'),
              rest: descendant(
                of: openedIn(card, long('Yes, a second pick keeps nothing.')),
                matching: find.textContaining(
                  'The picker keeps the model you pick.',
                  findRichText: true,
                ),
              ).evaluate().isNotEmpty,
            ),
            (
              stands: [
                'Return before keeping it?',
                'opened Yes, a second pick keeps nothing.',
                'line Then should _keep come first?',
              ].join('\n'),
              rest: true,
            ),
          );
        },
      );

      testWidgets(
        'when a line is clicked, '
        'then line 44 glides down as its message opens, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(lineLaidOut(line44)).dy;

          await tester.tap(
            earlierLine(card, 'Yes, a second pick keeps nothing.'),
          );
          final tops = await topsOf(tester, lineLaidOut(line44));

          expect(
            (
              midway: tops.any((top) => before < top && top < tops.last),
              atLimit: tops[tops.length - 2],
            ),
            (midway: true, atLimit: tops.last),
          );
        },
      );

      testWidgets(
        'when a line is clicked, and the first line of its message then, '
        'then it stands as a line again.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(
            earlierLine(card, 'Yes, a second pick keeps nothing.'),
          );
          await letPageSettle(tester);

          await clickFirstLine(
            tester,
            openedIn(card, long('Yes, a second pick keeps nothing.')),
          );
          await letPageSettle(tester);

          expect(
            standsIn(tester, card)[1],
            'line Yes, a second pick keeps nothing.',
          );
        },
      );

      testWidgets(
        'when a line is clicked, and Escape then pressed, '
        'then its message stays open, you out of its thread (thread-lines/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(
            earlierLine(card, 'Yes, a second pick keeps nothing.'),
          );
          await letPageSettle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (stands: standsIn(tester, card)[1], inIt: inThreadOf(tester, 'n1')),
            (stands: 'opened Yes, a second pick keeps nothing.', inIt: false),
          );
        },
      );

      testWidgets(
        'when a line is clicked, the file scrolled to its foot and back, '
        'then its message is still open.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          final line = earlierLine(card, 'Yes, a second pick keeps nothing.');
          // In the view's middle, clear of its card's head over it.
          await Scrollable.ensureVisible(tester.element(line), alignment: .5);
          await letPageSettle(tester);
          await tester.tap(line);
          await letPageSettle(tester);
          final scroll = codeScrollOf(tester);
          final stood = scroll.pixels;

          scroll.jumpTo(scroll.maxScrollExtent);
          await letPageSettle(tester);
          final away = card.evaluate().isEmpty;
          scroll.jumpTo(stood);
          await letPageSettle(tester);

          expect(
            (away: away, stands: standsIn(tester, card)[1]),
            (away: true, stands: 'opened Yes, a second pick keeps nothing.'),
          );
        },
      );

      testWidgets("when a line is clicked, and its agent's next answer comes, "
          'then its message stays open, and what stood whole stands whole.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(
          earlierLine(card, 'Yes, a second pick keeps nothing.'),
        );
        await letPageSettle(tester);

        backend.replyInPageNote(ReviewPage.id, 'n1', 'Kept once, in v2.');
        await letPageSettle(tester);

        expect(standsIn(tester, card), [
          'Return before keeping it?',
          'opened Yes, a second pick keeps nothing.',
          'line Then should _keep come first?',
          'line No, it stores the pick.',
          'And when the model is null?',
          'It never is: the list has one at least.',
          'Kept once, in v2.',
        ]);
      });

      testWidgets('when a line is clicked with Alt held, '
          'then every earlier message opens.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await altClick(
          tester,
          earlierLine(card, 'Yes, a second pick keeps nothing.'),
        );
        await letPageSettle(tester);

        expect(standsIn(tester, card).skip(1).take(3), [
          'opened Yes, a second pick keeps nothing.',
          'opened Then should _keep come first?',
          'opened No, it stores the pick.',
        ]);
      });

      testWidgets(
        'when a line is clicked, and its first line then with Alt held, '
        'then every earlier message is a line.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(
            earlierLine(card, 'Yes, a second pick keeps nothing.'),
          );
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await clickFirstLine(
            tester,
            openedIn(card, long('Yes, a second pick keeps nothing.')),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await letPageSettle(tester);

          expect(standsIn(tester, card).skip(1).take(3), [
            'line Yes, a second pick keeps nothing.',
            'line Then should _keep come first?',
            'line No, it stores the pick.',
          ]);
        },
      );

      testWidgets(
        'when your next words go in its box, and its agent answers them, '
        'then the question that stood whole as you came in stands whole still.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.enterText(
            descendant(of: card, matching: find.byType(EditableText)),
            'Then say so in its doc.',
          );
          await letFootOpen(tester);

          await tester.tap(lastInFoot(card));
          await letPageSettle(tester);
          backend.replyInPageNote(ReviewPage.id, 'n1', 'Said, in v2.');
          await letPageSettle(tester);

          expect(standsIn(tester, card).skip(4), [
            'And when the model is null?',
            'It never is: the list has one at least.',
            'Then say so in its doc.',
            'Said, in v2.',
          ]);
        },
      );
    },
  );

  group(
    'Given the review given the window, your note on lines 42 to 43 answered, two questions you asked in a row, and one answer to both,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them(long('Yes, a second pick keeps nothing.')),
            you('Does _keep come first?'),
            you('And when the model is null?'),
            them('_keep runs after, and it never is.'),
          ]),
        ),
      );

      testWidgets('when it opens, '
          'then both questions stand whole over their answer.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(standsIn(tester, card), [
          'Return before keeping it?',
          'line Yes, a second pick keeps nothing.',
          'Does _keep come first?',
          'And when the model is null?',
          '_keep runs after, and it never is.',
        ]);
      });
    },
  );

  group(
    'Given the review given the window, your note on lines 42 to 43 answered, a picture alone from you, and its answer, then a question and its answer,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them('Yes.'),
            you('[image 1]', pictures: 1),
            them('That one keeps it twice.'),
            you('And when the model is null?'),
            them('It never is: the list has one at least.'),
          ]),
        ),
      );

      testWidgets('when it opens, '
          "then the picture's line says Picture.", (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(earlierLine(card, 'Picture'), findsOneWidget);
      });

      testWidgets('when the line of the answer that fits it is clicked, '
          'then it stands as it stood, with nothing to open.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final answer = descendant(
          of: card,
          matching: find.text('That one keeps it twice.', findRichText: true),
        ).first;
        final stood = tester.getRect(answer);

        await tester.tap(answer);
        await letPageSettle(tester);

        expect(
          (rect: tester.getRect(answer), stands: standsIn(tester, card)[3]),
          (rect: stood, stands: 'line That one keeps it twice.'),
        );
      });
    },
  );

  group(
    'Given the review given the window, and your note on lines 42 to 43 with five messages between it and your last question that was answered,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them(long('One.')),
            you(long('Two.')),
            them(long('Three.')),
            you(long('Four.')),
            them(long('Five.')),
            you('And when the model is null?'),
            them('It never is.'),
          ]),
        ),
      );

      testWidgets('when it opens, '
          'then each of the five is a line, no row holding the oldest alone.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(standsIn(tester, card), [
          'Return before keeping it?',
          'line One.',
          'line Two.',
          'line Three.',
          'line Four.',
          'line Five.',
          'And when the model is null?',
          'It never is.',
        ]);
      });
    },
  );

  group(
    'Given the review given the window, and your note on lines 42 to 43 with five messages between it and your last question that was answered, the oldest opened from its line, and you out of its thread,',
    () {
      final said = [
        you('Return before keeping it?'),
        them(long('One.')),
        you(long('Two.')),
        them(long('Three.')),
        you(long('Four.')),
        them(long('Five.')),
        you('And when the model is null?'),
        them('It never is.'),
      ];

      Future<FakeBackend> leaveItOpened(WidgetTester tester) async {
        final backend = sentBackend(noteSaying(said));
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(earlierLine(card, 'One.'));
        await letPageSettle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);
        return backend;
      }

      /// Your next question and its answer, asked on your phone.
      Future<void> askOnPhone(WidgetTester tester, FakeBackend backend) async {
        backend.tellPage(
          ReviewPage.id,
          ReviewPage.viewOf(
            noteSaying([
              ...said,
              you('Does the effort follow?'),
              them('It does, as one pick.'),
            ]),
          ),
        );
        await letPageSettle(tester);
      }

      testWidgets(
        'when a question you ask on your phone is answered, so that the three oldest go into one row, '
        'then the row stands open, the message you opened in it still open (thread-lines/p1 A).',
        (tester) async {
          final backend = await leaveItOpened(tester);

          await askOnPhone(tester, backend);

          expect(standsIn(tester, card), [
            'Return before keeping it?',
            '3 earlier messages',
            'opened One.',
            'line Two.',
            'line Three.',
            'line Four.',
            'line Five.',
            'line And when the model is null?',
            'line It never is.',
            'Does the effort follow?',
            'It does, as one pick.',
          ]);
        },
      );

      testWidgets(
        'when a question you ask on your phone is answered, so that the three oldest go into one row, and the first line of the message you opened is clicked, '
        'then it is a line again where it stood, the others in the row still under it.',
        (tester) async {
          final backend = await leaveItOpened(tester);
          await askOnPhone(tester, backend);

          await clickFirstLine(tester, openedIn(card, long('One.')));
          await letPageSettle(tester);

          expect(standsIn(tester, card).take(5), [
            'Return before keeping it?',
            '3 earlier messages',
            'line One.',
            'line Two.',
            'line Three.',
          ]);
        },
      );

      testWidgets(
        'when a question you ask on your phone is answered, so that the three oldest go into one row, and the row is clicked twice, '
        'then the message you had opened in it is a line, folded with it.',
        (tester) async {
          final backend = await leaveItOpened(tester);
          await askOnPhone(tester, backend);

          await tester.tap(rowIn(card));
          await letPageSettle(tester);
          final folded = standsIn(tester, card)[2];
          await tester.tap(rowIn(card));
          await letPageSettle(tester);

          expect(
            (folded: folded, again: standsIn(tester, card)[2]),
            (folded: 'line Four.', again: 'line One.'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and your thread on lines 42 to 43 begun with Draft comment and no words, two messages of its agent's in it, then your question and its answer, "
    'when it opens, '
    "then its agent's first message stands whole, as its first, and the second is a line.",
    (tester) async {
      final backend = PullReview.backend(
        thread: noteSaying([
          youAskForDraft,
          them(long('It returns early, so I would say why.')),
          them(long('Its test says it too.')),
          you('Which line of it?'),
          them('The one on a second pick.'),
        ]),
      );
      await startWithReview(tester, backend);

      await openReviewOnFile(tester, 'picker.dart');

      expect(standsIn(tester, card), [
        'It returns early, so I would say why.',
        'line Its test says it too.',
        'Which line of it?',
        'The one on a second pick.',
      ]);
    },
  );

  group(
    'Given the review given the window, and your note on lines 42 to 43 with six messages between it and your last question that was answered,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them(long('One.')),
            you(long('Two.')),
            them(long('Three.')),
            you(long('Four.')),
            them(long('Five.')),
            them(long('Six.')),
            you('And when the model is null?'),
            them('It never is.'),
          ]),
        ),
      );

      testWidgets('when it opens, '
          'then the two oldest are one row, over the four lines after them.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(standsIn(tester, card), [
          'Return before keeping it?',
          '2 earlier messages',
          'line Three.',
          'line Four.',
          'line Five.',
          'line Six.',
          'And when the model is null?',
          'It never is.',
        ]);
      });

      testWidgets('when the row is clicked, '
          'then its two messages stand as lines under it.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(rowIn(card));
        await letPageSettle(tester);

        expect(standsIn(tester, card).take(5), [
          'Return before keeping it?',
          '2 earlier messages',
          'line One.',
          'line Two.',
          'line Three.',
        ]);
      });

      testWidgets('when the row is clicked twice, '
          'then its two messages are in it again.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(rowIn(card));
        await letPageSettle(tester);

        await tester.tap(rowIn(card));
        await letPageSettle(tester);

        expect(standsIn(tester, card).take(3), [
          'Return before keeping it?',
          '2 earlier messages',
          'line Three.',
        ]);
      });

      testWidgets('when a line is clicked with Alt held, '
          'then those in the row open too.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await altClick(tester, earlierLine(card, 'Three.'));
        await letPageSettle(tester);

        expect(standsIn(tester, card).skip(1).take(4), [
          '2 earlier messages',
          'opened One.',
          'opened Two.',
          'opened Three.',
        ]);
      });

      testWidgets(
        'when a line is clicked with Alt held, and then the first line of a message in the row, with Alt held too, '
        'then every earlier message is a line, that one still in sight under its row.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await altClick(tester, earlierLine(card, 'Three.'));
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await clickFirstLine(tester, openedIn(card, long('One.')));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await letPageSettle(tester);

          expect(standsIn(tester, card).skip(1).take(4), [
            '2 earlier messages',
            'line One.',
            'line Two.',
            'line Three.',
          ]);
        },
      );
    },
  );

  group(
    "Given the review given the window, and its agent's own note on lines 42 to 43 with four more messages of its own, the last two unread, you never having written in it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          [
            ...noteSaying([
              them('A second pick keeps it again.'),
              them(long('It writes the same model twice.')),
              them(long('The test for it fails.')),
              them(long('I have a mend.')),
              them('It returns first.'),
            ]),
            readUpTo(3),
          ],
          unread: {'n1'},
        ),
      );

      testWidgets(
        'when it opens, '
        'then its first message and the two unread stand whole, and the read ones between are lines.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(standsIn(tester, card), [
            'A second pick keeps it again.',
            'line It writes the same model twice.',
            'line The test for it fails.',
            'I have a mend.',
            'It returns first.',
          ]);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub on lines 42 to 43 with your comments there and their answers,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = gitHubSaying([
          them('Why return when the model is picked already?'),
          you(long('So that it keeps nothing.')),
          them(long('Then it could come first.')),
          you('It does now. Better?'),
          them('Much better, thanks.'),
        ]),
      );

      testWidgets(
        'when it opens, '
        'then its first comment, your last and its answer stand whole, and each between them is a line.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          expect(standsIn(tester, gitHubCard), [
            'Why return when the model is picked already?',
            'line So that it keeps nothing.',
            'line Then it could come first.',
            'It does now. Better?',
            'Much better, thanks.',
          ]);
        },
      );

      testWidgets('when a line is clicked, '
          'then its comment opens where it stood.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await tester.tap(earlierLine(gitHubCard, 'Then it could come first.'));
        await letPageSettle(tester);

        expect(standsIn(tester, gitHubCard).skip(1).take(2), [
          'line So that it keeps nothing.',
          'opened Then it could come first.',
        ]);
      });
    },
  );

  group(
    "Given PR #212's review given the window, and tvaldez's comment on GitHub on lines 42 to 43, with two questions of yours here only, each answered by its agent,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = gitHubSaying(
          [them('Why return when the model is picked already?')],
          here: [
            you(long('What do we answer?')),
            them(long('That a second pick keeps nothing.')),
            you('Is it so?'),
            them('It is, by its test.'),
          ],
        ),
      );

      testWidgets(
        'when it opens, '
        "then what says that they're here only stands once, over the first of them, a line.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          final says = descendant(
            of: gitHubCard,
            matching: find.textContaining('Here only', findRichText: true),
          );
          expect(
            (
              stands: standsIn(tester, gitHubCard).join('\n'),
              says: says.evaluate().length,
              over:
                  tester.getBottomLeft(says).dy <=
                  tester
                      .getTopLeft(earlierLine(gitHubCard, 'What do we answer?'))
                      .dy,
            ),
            (
              stands: [
                'Why return when the model is picked already?',
                'line What do we answer?',
                'line That a second pick keeps nothing.',
                'Is it so?',
                'It is, by its test.',
              ].join('\n'),
              says: 1,
              over: true,
            ),
          );
        },
      );

      testWidgets('when its agent drafts a reply for GitHub, '
          'then the draft stands whole in it (thread-lines/p1 A).', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        agentDrafts(backend, 'n1', 'A second pick keeps nothing.');
        await letPageSettle(tester);

        expect(
          descendant(
            of: gitHubCard,
            matching: find.descendant(
              of: find.byType(PendingReply),
              matching: find.text(
                'A second pick keeps nothing.',
                findRichText: true,
              ),
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages' threads, one that waits on you with your question, two more after its answer, and the last one's answer,",
    () {
      final said = [
        you(long('Does the picker keep the pick?')),
        them(long('Yes, once.')),
        you(long('And a second pick?')),
        them(long('It keeps nothing.')),
        you('And when the model is null?'),
        them('It never is: the list has one at least.'),
      ];
      final thread = chatThreadSaying(said);

      testWidgets(
        'when its chat shows them, '
        'then its first message, your last question and its answer stand whole, and each between them is a line.',
        (tester) async {
          await showSaid(tester, thread, said);

          expect(standsIn(tester, cardOf(thread)), [
            'Does the picker keep the pick?',
            'line Yes, once.',
            'line And a second pick?',
            'line It keeps nothing.',
            'And when the model is null?',
            'It never is: the list has one at least.',
          ]);
        },
      );

      testWidgets('when a line is clicked, '
          'then its message opens under the pointer, you in its thread.', (
        tester,
      ) async {
        await showSaid(tester, thread, said);
        final line = earlierLine(cardOf(thread), 'Yes, once.');

        await tester.tap(line);
        await settle(tester);

        expect(
          (
            stands: standsIn(tester, cardOf(thread))[1],
            look: lookOf(tester, thread),
          ),
          (stands: 'opened Yes, once.', look: ThreadCardLook.whole),
        );
      });

      testWidgets('when a line is clicked, and another thread then, '
          'then its message is still open in the one you left.', (
        tester,
      ) async {
        await showSaid(tester, thread, said);
        await tester.tap(earlierLine(cardOf(thread), 'Yes, once.'));
        await settle(tester);

        await tester.ensureVisible(headOfCard(Threaded.context));
        await tester.tap(headOfCard(Threaded.context));
        await settle(tester);

        expect(standsIn(tester, cardOf(thread)), contains('opened Yes, once.'));
      });

      testWidgets('when Find looks for words in an earlier message, '
          'then that message stands open, and the others are lines.', (
        tester,
      ) async {
        await showSaid(tester, thread, said);

        await tester.enterText(
          find.descendant(
            of: find.byType(ThreadsFind),
            matching: find.byType(EditableText),
          ),
          'keeps nothing',
        );
        await settle(tester);

        expect(standsIn(tester, cardOf(thread)).skip(1).take(3), [
          'line Yes, once.',
          'line And a second pick?',
          'opened It keeps nothing.',
        ]);
      });

      testWidgets('when it opens in the panel, '
          'then every message of it stands whole.', (tester) async {
        await showSaid(tester, thread, said);
        await tester.tap(headOfCard(thread));
        await settle(tester);

        await tester.tap(iconNamed('Open in the panel'));
        await settle(tester);

        expect(standsIn(tester, find.byType(ThreadWhole)), [
          for (final each in said) each.words.split('\n').first,
        ]);
      });
    },
  );
}
