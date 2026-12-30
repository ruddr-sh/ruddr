import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewGitHubComment, ReviewGitHubThread;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show footNear;

import '../support/app.dart' show deliver;
import '../support/code_read.dart' show wheelBy;
import '../support/decision_read.dart' show paragraphs;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_cards.dart' show askDesignPages;
import 'page_margin_test.dart' show n4Card, webWith;
import 'review_github_threads_test.dart' show gitHubCard, talkCard;
import 'review_notes_test.dart' show noteBackend;
import 'review_threads_stand_test.dart' show takeCodeToCardFoot;
import 'thread_foot_test.dart' show n4Talk, n4TalkedBackend, talkIn;

// What you send shows whole at its thread's foot (A579; sent_shows_test.dart),
// in the card of a page's note, in the page's margin, which scrolls its thread;
// and in those of a review's note and of your talk in a thread on GitHub, under its lines,
// each as tall as its thread, which the code's scroll carries (A708).

/// The page's server with your note n4 and [replies] messages after it.
FakeBackend n4Backend({required int replies}) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [...PagesPage.v1TwoNotes.thread, ...n4Talk.take(replies)],
  ),
  questions: [PagesPage.p9],
);

/// The review's server with your note n1 on lines 42 to 43 and [replies] of
/// its agent's.
FakeBackend n1Backend({required int replies}) => noteBackend(
  thread: [
    for (var number = 1; number <= replies; number++)
      PageEntry(
        kind: PageEntryKind.reply,
        at: DateTime(2026, 11, 6, 14, 20 + number),
        id: 'n${40 + number}',
        note: 'n1',
        words: paragraphs('Reply $number', 1),
      ),
  ],
);

/// PR #212's review with tvaldez's thread on GitHub on picker.dart, [comments]
/// comments long, the second yours, which the rest answer, so that each stands
/// whole.
FakeBackend gitHubBackend({required int comments}) => PullReview.backend(
  github: PullReview.githubOf(
    login: 'you-there',
    threads: [
      ReviewGitHubThread(
        id: PullReview.thread.id,
        path: PullReview.thread.path,
        line: PullReview.thread.line,
        startLine: PullReview.thread.startLine,
        side: PullReview.thread.side,
        commit: PullReview.thread.commit,
        comments: [
          for (var number = 1; number <= comments; number++)
            ReviewGitHubComment(
              id: PullReview.thread.id + number - 1,
              who: number == 2 ? 'you-there' : 'tvaldez',
              at: DateTime.utc(2026, 11, 22, 16, number),
              body: paragraphs('Comment $number', 1),
            ),
        ],
      ),
    ],
  ),
);

/// The scroll of the page's note's card.
Finder get n4View => talkIn(n4Card);

/// The review's note's card.
Finder get n1Card => noteCardOf('n1');

/// Writes your note [long] paragraphs long in the box of the page's note's
/// card, and sends it.
Future<void> sendInN4(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: boxIn(n4Card), view: n4View);
  await tapSend(tester, sendIn(n4Card));
}

/// Takes the code to the foot of [card], its thread open whole, and sees that
/// the code's view holds all of it, or not, as [fits] says.
Future<void> openAtFoot(
  WidgetTester tester,
  Finder card, {
  required bool fits,
}) async {
  await openWhole(tester, card);
  await takeCodeToCardFoot(tester, card);
  final over = tester.getRect(reviewCodeView).top - tester.getRect(card).top;
  if (fits != over <= 0) throw StateError('The card stands $over px over it.');
}

/// Writes your note [long] paragraphs long in the box of [card], under a
/// review's lines, and sends it.
Future<void> sendUnderLines(
  WidgetTester tester,
  int long, {
  required Finder card,
}) async {
  await tester.enterText(boxIn(card), mine(long));
  await settle(tester);
  await tapSend(tester, lastInFoot(card));
}

/// Writes your note [long] paragraphs long in the box of [card], turns the
/// wheel up until all of the box is under the code's view, and sends it by
/// Enter. Gives where what [read] finds, which you read there, stood as you
/// sent it.
Future<double> sendFromOver(
  WidgetTester tester,
  int long, {
  required Finder card,
  required Finder read,
}) async {
  await tester.enterText(boxIn(card), mine(long));
  await settle(tester);
  final box = tester.getRect(boxIn(card)).top;
  final foot = tester.getRect(reviewCodeView).bottom;
  await wheelBy(tester, reviewCode, box - foot);
  final stood = tester.getRect(read).top;
  await pressKey(tester, LogicalKeyboardKey.enter);
  await deliver(tester);
  await settle(tester);
  return stood;
}

/// Whether your note, [long] paragraphs long, ends in sight in the code's view,
/// over the pill, in [card]; and whether the card's foot does, its box in it.
({bool endInSight, bool footInSight}) noteStandsIn(
  WidgetTester tester,
  int long, {
  required Finder card,
}) {
  final view = tester.getRect(reviewCodeView);
  final pill = tester.getRect(reviewPill).top;
  bool inSight(Finder what) {
    final foot = tester.getRect(what).bottom;
    return foot > view.top && foot <= pill + footNear;
  }

  return (
    endInSight: inSight(saidIn(card, 'Mine, $long:')),
    footInSight: inSight(card),
  );
}

/// Where what [read] finds stands, and whether your note in [card] is all under
/// the code's view.
({double at, bool noteUnder}) readsIn(
  WidgetTester tester, {
  required Finder card,
  required Finder read,
}) => (
  at: tester.getRect(read).top,
  noteUnder:
      tester.getRect(saidIn(card, 'Mine, 1:')).top >=
      tester.getRect(reviewCodeView).bottom - footNear,
);

void main() {
  readsSemantics();

  group(
    "Given a page's note and four messages after it, whole in its card,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithPage(tester, n4Backend(replies: 4), webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        holdsAll(tester, n4View);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN4(tester, 1);

        expect(noteStands(tester, 1, view: n4View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN4(tester, 4);

        expect(noteStands(tester, 4, view: n4View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN4(tester, 12);

        expect(noteStands(tester, 12, view: n4View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      group('and the pointer at rest on your note,', () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n4View, 'Should the card say'));

          await sendInN4(tester, 1);

          expect(noteStands(tester, 1, view: n4View), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n4View, 'Should the card say'));

          await sendInN4(tester, 4);

          expect(noteStands(tester, 4, view: n4View), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n4View, 'Should the card say'));

          await sendInN4(tester, 12);

          expect(noteStands(tester, 12, view: n4View), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });
    },
  );

  group(
    "Given a page's note whole in its card, its talk longer than that holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await startWithPage(tester, n4TalkedBackend(), webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        return scrolledUp(tester, n4Card);
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN4(tester, 1);

        expect(readsAt(tester, n4View), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN4(tester, 4);

        expect(readsAt(tester, n4View), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN4(tester, 12);

        expect(readsAt(tester, n4View), (at: stood, noteUnder: true));
      });
    },
  );

  group(
    "Given a review's note and its agent's four replies, whole in the code's view,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, n1Backend(replies: 4));
        await openReviewExpanded(tester);
        await openAtFoot(tester, n1Card, fits: true);
      }

      testWidgets('when you send one paragraph, '
          'then it ends in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 1, card: n1Card);

        expect(noteStandsIn(tester, 1, card: n1Card), (
          endInSight: true,
          footInSight: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          'then they end in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 4, card: n1Card);

        expect(noteStandsIn(tester, 4, card: n1Card), (
          endInSight: true,
          footInSight: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          'then they end in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 12, card: n1Card);

        expect(noteStandsIn(tester, 12, card: n1Card), (
          endInSight: true,
          footInSight: true,
        ));
      });

      group('and the pointer at rest on its first reply,', () {
        testWidgets('when you send one paragraph, '
            'then it ends in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1Card, 'Reply 1, 1:'));

          await sendUnderLines(tester, 1, card: n1Card);

          expect(noteStandsIn(tester, 1, card: n1Card), (
            endInSight: true,
            footInSight: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            'then they end in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1Card, 'Reply 1, 1:'));

          await sendUnderLines(tester, 4, card: n1Card);

          expect(noteStandsIn(tester, 4, card: n1Card), (
            endInSight: true,
            footInSight: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            'then they end in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1Card, 'Reply 1, 1:'));

          await sendUnderLines(tester, 12, card: n1Card);

          expect(noteStandsIn(tester, 12, card: n1Card), (
            endInSight: true,
            footInSight: true,
          ));
        });
      });
    },
  );

  group(
    "Given a review's note, its talk longer than the code's view holds, the code at its foot,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, n1Backend(replies: 10));
        await openReviewExpanded(tester);
        await openAtFoot(tester, n1Card, fits: false);
      }

      final read = saidIn(n1Card, 'Reply 10, 1:');

      testWidgets(
        'when you write one paragraph, scroll the code up until the box is out of sight, and send it by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(tester, 1, card: n1Card, read: read);

          expect(readsIn(tester, card: n1Card, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );

      testWidgets(
        'when you write four paragraphs, scroll the code up until the box is out of sight, and send them by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(tester, 4, card: n1Card, read: read);

          expect(readsIn(tester, card: n1Card, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );

      testWidgets(
        'when you write twelve paragraphs, scroll the code up until the box is out of sight, and send them by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(
            tester,
            12,
            card: n1Card,
            read: read,
          );

          expect(readsIn(tester, card: n1Card, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );
    },
  );

  group(
    "Given a review's thread on GitHub, its four comments whole in the code's view, and your talk under it opened by Ask,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, gitHubBackend(comments: 4));
        await openReviewOnFile(tester, 'picker.dart');
        await openAtFoot(tester, gitHubCard, fits: true);
        await askDesignPages(tester, reviewCode);
      }

      testWidgets('when you send one paragraph, '
          'then it ends in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 1, card: talkCard);

        expect(noteStandsIn(tester, 1, card: talkCard), (
          endInSight: true,
          footInSight: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          'then they end in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 4, card: talkCard);

        expect(noteStandsIn(tester, 4, card: talkCard), (
          endInSight: true,
          footInSight: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          'then they end in sight, over the box.', (tester) async {
        await open(tester);

        await sendUnderLines(tester, 12, card: talkCard);

        expect(noteStandsIn(tester, 12, card: talkCard), (
          endInSight: true,
          footInSight: true,
        ));
      });

      group('and the pointer at rest on its first comment,', () {
        testWidgets('when you send one paragraph, '
            'then it ends in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubCard, 'Comment 1, 1:'));

          await sendUnderLines(tester, 1, card: talkCard);

          expect(noteStandsIn(tester, 1, card: talkCard), (
            endInSight: true,
            footInSight: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            'then they end in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubCard, 'Comment 1, 1:'));

          await sendUnderLines(tester, 4, card: talkCard);

          expect(noteStandsIn(tester, 4, card: talkCard), (
            endInSight: true,
            footInSight: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            'then they end in sight, over the box.', (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubCard, 'Comment 1, 1:'));

          await sendUnderLines(tester, 12, card: talkCard);

          expect(noteStandsIn(tester, 12, card: talkCard), (
            endInSight: true,
            footInSight: true,
          ));
        });
      });
    },
  );

  group(
    "Given a review's thread on GitHub, longer than the code's view holds, the code at its foot, and your talk under it opened by Ask,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, gitHubBackend(comments: 10));
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, gitHubCard);
        await askDesignPages(tester, reviewCode);
        await openAtFoot(tester, talkCard, fits: true);
      }

      final read = saidIn(gitHubCard, 'Comment 10, 1:');

      testWidgets(
        'when you write one paragraph, scroll the code up until the box is out of sight, and send it by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(
            tester,
            1,
            card: talkCard,
            read: read,
          );

          expect(readsIn(tester, card: talkCard, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );

      testWidgets(
        'when you write four paragraphs, scroll the code up until the box is out of sight, and send them by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(
            tester,
            4,
            card: talkCard,
            read: read,
          );

          expect(readsIn(tester, card: talkCard, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );

      testWidgets(
        'when you write twelve paragraphs, scroll the code up until the box is out of sight, and send them by Enter, '
        'then what you read stays, your words under it.',
        (tester) async {
          await open(tester);

          final stood = await sendFromOver(
            tester,
            12,
            card: talkCard,
            read: read,
          );

          expect(readsIn(tester, card: talkCard, read: read), (
            at: stood,
            noteUnder: true,
          ));
        },
      );
    },
  );
}
