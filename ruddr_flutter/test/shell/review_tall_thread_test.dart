import 'package:flutter/widgets.dart' show EditableText, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, ReviewGitHubComment, ReviewGitHubThread;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/margin.dart'
    show CardHead, ResolveButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show GitHubThreadFold, NoteFold;

import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, paragraphs, topsOf;
import '../support/draft_first.dart' show talkHead;
import '../support/motion.dart' show midMotion, motionLimit, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setWindowSize;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, inTalkCard, talkCard;
import 'review_outdated_test.dart' show clickRowInThreads;
import 'review_threads_stand_test.dart'
    show inCard, readsOf, sentBackend, takeCodeToCardFoot;

// A thread under a review's lines stands whole, however tall, and the code's
// scroll carries it (A708; review.md, *Threads inline*): its head stays in
// sight as it passes, the code goes to what's new in it, else to its foot, and
// what you read of it stands still as a reply comes.

/// Your note on mooring 60, in [note] lines, and its card.
PageEntry noteOf({required int note}) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 50),
  id: 'n1',
  note: 'n1',
  words: [
    for (var line = 1; line <= note; line++) 'Line $line of your note.',
  ].join('\n'),
  path: '$mooringsPath:60',
  text: mooring(60),
  address: ReviewPage.second,
);
Finder get card => noteCardOf('n1');

/// Its agent's reply [id], [long] paragraphs about [about].
PageEntry replyOf(String id, {required String about, required int long}) =>
    PageEntry(
      kind: PageEntryKind.reply,
      at: DateTime(2026, 11, 6, 13, 55),
      id: id,
      note: 'n1',
      words: paragraphs(about, long),
    );

/// You read its thread up to its entry [upTo].
PageEntry readTo(int upTo) => PageEntry(
  kind: PageEntryKind.read,
  at: DateTime(2026, 11, 6, 13, 56),
  note: 'n1',
  upTo: upTo,
);

/// The moorings' review with [thread] on it, its note's unread or not.
FakeBackend tallThread(List<PageEntry> thread, {required bool unread}) =>
    sentBackend(
      thread,
      unread: {if (unread) 'n1'},
      review: mooringsReview(on: {'n1': 60}),
    );

/// The words of the card that start with [words].
Finder inIt(String words) => inCard(card, find.textContaining(words)).first;

/// Its head; its line once folded; and its row in Threads.
Finder get head => inCard(card, find.byType(CardHead));
Finder get fold => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is NoteFold && widget.note.id == 'n1',
  ),
);
const rowInThreads = 'Line 60  moorings.dart';

/// Whether what [what] finds stands whole in the code's view.
bool inSight(WidgetTester tester, Finder what) {
  final view = tester.getRect(reviewCodeView);
  final stands = tester.getRect(what);
  return stands.top >= view.top - .5 && stands.bottom <= view.bottom + .5;
}

/// Whether the card ends over the pill, in the code's view.
bool footOverPill(WidgetTester tester) {
  final foot = tester.getRect(card).bottom;
  return foot <= tester.getRect(reviewPill).top + .5 &&
      foot > tester.getRect(reviewCodeView).top;
}

/// Opens the review and takes the code halfway through the card.
Future<void> openHalfway(WidgetTester tester, FakeBackend backend) async {
  await openMoorings(tester, backend);
  await clickRowInThreads(tester, rowInThreads);
  await scrollPast(
    tester,
    reviewCode,
    card,
    left: tester.getSize(card).height / 2,
  );
}

void main() {
  readsSemantics();

  group(
    "Given the moorings' review given the window, and your note of forty lines on mooring 60 with its agent's reply, read, taller than the code's view,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = tallThread([
          noteOf(note: 40),
          replyOf('n2', about: 'Lamps', long: 12),
          readTo(2),
        ], unread: false),
      );

      testWidgets('when you turn the wheel 200 px down over its card, '
          'then the card goes 200 px up with the code.', (tester) async {
        await openHalfway(tester, backend);
        final stood = topOf(tester, card);

        await wheelBy(tester, reviewCode, 200);

        expect(stood - topOf(tester, card), moreOrLessEquals(200, epsilon: 1));
      });

      testWidgets('when the code is scrolled halfway through its card, '
          "then its head stands in the code's view, its card's top over it.", (
        tester,
      ) async {
        await openHalfway(tester, backend);

        expect(
          (
            head: inSight(tester, head),
            topOver: topOf(tester, card) < tester.getRect(reviewCodeView).top,
          ),
          (head: true, topOver: true),
        );
      });

      testWidgets(
        "when the code is scrolled until the card's last 10 px are in sight, "
        "then its foot has pushed its head out of the code's view.",
        (tester) async {
          await openHalfway(tester, backend);

          await scrollPast(tester, reviewCode, card, left: 10);

          expect(
            tester.getRect(head).top,
            lessThan(tester.getRect(reviewCodeView).top),
          );
        },
      );

      testWidgets(
        'when the code is scrolled halfway through its card, and its ✓ is clicked, '
        "then it stands folded to its line, in the code's view.",
        (tester) async {
          await openHalfway(tester, backend);

          await tester.tap(inCard(card, find.byType(ResolveButton)));
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (folded: card.evaluate().isEmpty, line: inSight(tester, fold)),
            (folded: true, line: true),
          );
        },
      );

      testWidgets('when its row in Threads is clicked, '
          'then its foot stands over the pill.', (tester) async {
        await openMoorings(tester, backend);

        await clickRowInThreads(tester, rowInThreads);

        expect(footOverPill(tester), isTrue);
      });

      testWidgets(
        'when the code is scrolled halfway through its card, and its agent replies, '
        'then what you read stands where it stood in every frame.',
        (tester) async {
          await openHalfway(tester, backend);
          final stood = topOf(tester, card);

          await agentReplies(tester, backend, 'n1', long: 3);
          final tops = await topsOf(tester, card);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        "when the code is scrolled to the card's foot, and its agent replies in a line, "
        'then the reply is read, the foot over the pill still.',
        (tester) async {
          await openHalfway(tester, backend);
          await takeCodeToCardFoot(tester, card);

          backend.replyInPageNote(ReviewPage.id, 'n1', 'Lit since Monday.');
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              reply: inSight(tester, inIt('Lit since Monday.')),
              foot: footOverPill(tester),
              reads: readsOf(backend),
            ),
            (reply: true, foot: true, reads: 'n1'),
          );
        },
      );

      testWidgets(
        "when the code is scrolled to the card's foot, and its agent replies in more than the code's view holds, "
        "then the reply's first line stands in sight under the card's head.",
        (tester) async {
          await openHalfway(tester, backend);
          await takeCodeToCardFoot(tester, card);

          await agentReplies(tester, backend, 'n1', long: 14);
          await settle(tester);

          final first = tester.getRect(inIt('Reply, 1:'));
          expect(
            (
              underHead: first.top >= tester.getRect(head).bottom - .5,
              inSight: first.top < tester.getRect(reviewPill).top,
            ),
            (underHead: true, inSight: true),
          );
        },
      );

      testWidgets(
        'when words are written in its box, and the window gets 160 px shorter, '
        'then its box stands over the pill still.',
        (tester) async {
          await openMoorings(tester, backend, tall: 800);
          await clickRowInThreads(tester, rowInThreads);
          await tester.tap(
            inCard(card, find.text('Write a note for Design pages')),
          );
          await letPageSettle(tester);
          await tester.enterText(
            inCard(card, find.byType(EditableText)),
            'Which quay?',
          );
          await letPageSettle(tester);

          setWindowSize(tester, const Size(1280, 640));
          await letPageSettle(tester);

          expect(footOverPill(tester), isTrue);
        },
      );
    },
  );

  testWidgets(
    "Given your note of forty lines on mooring 60, read, and its agent's reply in more than the code's view holds, which you haven't, "
    'when its row in Threads is clicked, '
    "then the reply's first line stands in sight under the card's head, your note's last over it.",
    (tester) async {
      await openMoorings(
        tester,
        tallThread([
          noteOf(note: 40),
          replyOf('n2', about: 'Lamps', long: 14),
        ], unread: true),
      );

      await clickRowInThreads(tester, rowInThreads);

      final under = tester.getRect(head).bottom - .5;
      expect(
        (
          first: tester.getRect(inIt('Lamps, 1:')).top >= under,
          inSight:
              topOf(tester, inIt('Lamps, 1:')) <
              tester.getRect(reviewCodeView).center.dy,
          note: tester.getRect(inIt('Line 40 of your note.')).bottom <= under,
        ),
        (first: true, inSight: true, note: true),
      );
    },
  );

  testWidgets(
    "Given your note of forty lines on mooring 60, and two replies of its agent's in more than the code's view holds, neither read, "
    'when its row in Threads is clicked, '
    "then the first reply's first line stands in sight under the card's head, your note's last over it.",
    (tester) async {
      await openMoorings(
        tester,
        tallThread([
          noteOf(note: 40),
          replyOf('n2', about: 'Lamps', long: 14),
          replyOf('n3', about: 'Ropes', long: 14),
        ], unread: true),
      );

      await clickRowInThreads(tester, rowInThreads);

      final under = tester.getRect(head).bottom - .5;
      expect(
        (
          first: tester.getRect(inIt('Lamps, 1:')).top >= under,
          inSight:
              topOf(tester, inIt('Lamps, 1:')) <
              tester.getRect(reviewCodeView).center.dy,
          note: tester.getRect(inIt('Line 40 of your note.')).bottom <= under,
        ),
        (first: true, inSight: true, note: true),
      );
    },
  );

  group(
    "Given your note of forty lines on mooring 60, taller than the code's view, and its agent's reply of one line, which you haven't read, the code under it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = tallThread([
          noteOf(note: 40),
          PageEntry(
            kind: PageEntryKind.reply,
            at: DateTime(2026, 11, 6, 13, 55),
            id: 'n2',
            note: 'n1',
            words: 'Lit since Monday.',
          ),
        ], unread: true),
      );

      /// Scrolls the code up until the reply stands [under] the foot of the
      /// card's head.
      Future<void> scrollUpToReply(
        WidgetTester tester, {
        required double under,
      }) async {
        for (var pass = 0; pass < 3; pass++) {
          final scroll = codeScrollOf(tester);
          final reply = tester.getRect(inIt('Lit since Monday.'));
          final foot = tester.getRect(head).bottom;
          scroll.jumpTo(scroll.pixels + reply.bottom - foot - under);
          await tester.pump();
        }
        await letPageSettle(tester);
      }

      testWidgets(
        "when the code is scrolled up until all of the reply stands behind the card's head, "
        "then it isn't read.",
        (tester) async {
          await openMoorings(tester, backend);
          await readUnderThread(tester, 'n1', under: 20);

          await scrollUpToReply(tester, under: 0);

          expect(
            (
              behind:
                  tester.getRect(inIt('Lit since Monday.')).bottom <=
                  tester.getRect(head).bottom + .5,
              reads: readsOf(backend),
            ),
            (behind: true, reads: ''),
          );
        },
      );

      testWidgets(
        "when the code is scrolled up until the reply stands clear of the card's head, "
        "then your note's thread is read.",
        (tester) async {
          await openMoorings(tester, backend);
          await readUnderThread(tester, 'n1', under: 20);

          await scrollUpToReply(tester, under: 60);

          expect(readsOf(backend), 'n1');
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub on the picker's lines 42 to 43, his comment in words longer than the code's view holds,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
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
                  ReviewGitHubComment(
                    id: 501,
                    who: 'tvaldez',
                    at: DateTime.utc(2026, 11, 22, 16),
                    body: List.filled(
                      160,
                      'Why return before keeping the model you picked?',
                    ).join(' '),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      Future<void> openHalfwayOnGitHub(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await scrollPast(
          tester,
          reviewCode,
          gitHubCard,
          left: tester.getSize(gitHubCard).height / 2,
        );
      }

      testWidgets('when you turn the wheel 200 px down over its card, '
          'then the card goes 200 px up with the code.', (tester) async {
        await openHalfwayOnGitHub(tester);
        final stood = topOf(tester, gitHubCard);

        await wheelBy(tester, reviewCode, 200);

        expect(
          stood - topOf(tester, gitHubCard),
          moreOrLessEquals(200, epsilon: 1),
        );
      });

      testWidgets('when the code is scrolled halfway through its card, '
          "then its head stands in the code's view, its card's top over it.", (
        tester,
      ) async {
        await openHalfwayOnGitHub(tester);

        expect(
          (
            head: inSight(tester, inGitHubCard(find.byType(CardHead))),
            topOver:
                topOf(tester, gitHubCard) < tester.getRect(reviewCodeView).top,
          ),
          (head: true, topOver: true),
        );
      });

      testWidgets(
        'when the code is scrolled halfway through its card, and its ✓ is clicked, '
        "then it stands folded to its line, in the code's view.",
        (tester) async {
          await openHalfwayOnGitHub(tester);

          await tester.tap(inGitHubCard(find.byType(ResolveButton)));
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              folded: gitHubCard.evaluate().isEmpty,
              line: inSight(
                tester,
                inReviewCode(find.byType(GitHubThreadFold)),
              ),
            ),
            (folded: true, line: true),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and your question in tvaldez's thread on GitHub on the picker's lines 42 to 43, in words longer than the code's view holds, the code scrolled halfway through your talk's card,",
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
              words: List.filled(
                160,
                'Why return before keeping the model you picked?',
              ).join(' '),
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ],
        ),
      );

      Future<void> openHalfwayInTalk(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await scrollPast(
          tester,
          reviewCode,
          talkCard,
          left: tester.getSize(talkCard).height / 2,
        );
      }

      testWidgets(
        'when you turn the wheel 40 px down over it, '
        "then its head stands in the code's view, its card's top over it, and GitHub's card is out of sight (thread-apart/p1 A).",
        (tester) async {
          await openHalfwayInTalk(tester);

          await wheelBy(tester, reviewCode, 40);

          final top = tester.getRect(reviewCodeView).top;
          expect(
            (
              head: inSight(tester, inTalkCard(find.byType(CardHead))),
              topOver: topOf(tester, talkCard) < top,
              gitHubs: tester.getRect(gitHubCard).bottom <= top,
            ),
            (head: true, topOver: true, gitHubs: true),
          );
        },
      );

      testWidgets(
        'when its head is clicked, '
        "then it folds to its head alone, which stands in the code's view (thread-apart/p1 A).",
        (tester) async {
          await openHalfwayInTalk(tester);

          await tester.tap(inTalkCard(find.text(talkHead)));
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              boxes: inTalkCard(find.byType(EditableText)).evaluate().length,
              head: inSight(tester, inTalkCard(find.byType(CardHead))),
            ),
            (boxes: 0, head: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given your note of one line on mooring 60, and its agent's reply of one paragraph, "
    'when its row in Threads is clicked, '
    'then its card stands whole over the pill, its line above it.',
    (tester) async {
      await openMoorings(
        tester,
        tallThread([
          noteOf(note: 1),
          replyOf('n2', about: 'Lamps', long: 1),
          readTo(2),
        ], unread: false),
      );

      await clickRowInThreads(tester, rowInThreads);

      expect(
        (
          foot: footOverPill(tester),
          top: inSight(tester, head),
          line: inSight(tester, codeLine(mooring(60))),
        ),
        (foot: true, top: true, line: true),
      );
    },
  );

  group(
    "Given your note of forty lines on mooring 60, resolved, its thread opened from its line, taller than the code's view,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = tallThread([
          noteOf(note: 40),
          replyOf('n2', about: 'Lamps', long: 12),
          readTo(2),
          PageEntry(
            kind: PageEntryKind.resolve,
            at: DateTime(2026, 11, 6, 14),
            note: 'n1',
            upTo: 2,
            byYou: true,
          ),
        ], unread: false),
      );

      Future<void> openFromLine(WidgetTester tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(58), under: 0);
        await tester.tap(fold);
        await letPageSettle(tester);
        await settle(tester);
        await scrollPast(
          tester,
          reviewCode,
          card,
          left: tester.getSize(card).height / 2,
        );
      }

      testWidgets(
        'when the code is scrolled halfway through its card, and its head is clicked, '
        "then it stands folded to its line, in the code's view.",
        (tester) async {
          await openFromLine(tester);

          await tester.tap(inCard(card, find.byType(CardOn)));
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (folded: card.evaluate().isEmpty, line: inSight(tester, fold)),
            (folded: true, line: true),
          );
        },
      );

      testWidgets(
        'when the code is scrolled halfway through its card, and its head is clicked, '
        "then midway it folds, there by motion.md's limit.",
        (tester) async {
          await openFromLine(tester);
          double foot() => topOf(tester, codeLine(mooring(61)));

          await tester.tap(inCard(card, find.byType(CardOn)));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = card.evaluate().isNotEmpty;
          await tester.pump(motionLimit - midMotion);
          final byLimit = foot();
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (midway: midway, there: (byLimit - foot()).abs() < .5),
            (midway: true, there: true),
          );
        },
      );
    },
  );
}
