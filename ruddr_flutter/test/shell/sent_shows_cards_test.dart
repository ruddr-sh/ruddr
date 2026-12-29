import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewGitHubComment, ReviewGitHubThread;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;

import '../support/decision_read.dart' show paragraphs;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import 'page_margin_test.dart' show n4Card, webWith;
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_notes_test.dart' show noteBackend;
import 'thread_foot_test.dart' show n4Talk, n4TalkedBackend, talkIn;

// What you send shows whole at its thread's foot (A579; sent_shows_test.dart),
// in the cards of a page's and a review's margins: a page's note's, a
// review's note's, and that of a thread on GitHub.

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
/// comments long.
FakeBackend gitHubBackend({required int comments}) => PullReview.backend(
  github: PullReview.githubOf(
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
              who: 'tvaldez',
              at: DateTime.utc(2026, 11, 22, 16, number),
              body: paragraphs('Comment $number', 1),
            ),
        ],
      ),
    ],
  ),
);

/// The scrolls of the page's note's card, the review's note's, and the card of
/// the thread on GitHub.
Finder get n4View => talkIn(n4Card);
Finder get n1View => talkIn(noteCardOf('n1'));
Finder get gitHubView => talkIn(gitHubCard);

/// Writes your note [long] paragraphs long in the box of the page's note's
/// card, and sends it.
Future<void> sendInN4(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: boxIn(n4Card), view: n4View);
  await tapSend(tester, sendIn(n4Card));
}

/// Writes your note [long] paragraphs long in the box of the review's note's
/// card, and sends it.
Future<void> sendInN1(WidgetTester tester, int long) async {
  final card = noteCardOf('n1');
  await writeMine(tester, long, box: boxIn(card), view: n1View);
  await tapSend(tester, lastInFoot(card));
}

/// Writes your note [long] paragraphs long in the box of the card of the
/// thread on GitHub, and sends it.
Future<void> sendInGitHubs(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: boxIn(gitHubCard), view: gitHubView);
  await tapSend(tester, lastInFoot(gitHubCard));
}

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
    "Given a review's note and its agent's four replies, whole in its card,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, n1Backend(replies: 4));
        await openReviewExpanded(tester);
        await openWhole(tester, noteCardOf('n1'));
        holdsAll(tester, n1View);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN1(tester, 1);

        expect(noteStands(tester, 1, view: n1View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN1(tester, 4);

        expect(noteStands(tester, 4, view: n1View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInN1(tester, 12);

        expect(noteStands(tester, 12, view: n1View), (
          endInSight: true,
          atFoot: true,
        ));
      });

      group('and the pointer at rest on its first reply,', () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1View, 'Reply 1, 1:'));

          await sendInN1(tester, 1);

          expect(noteStands(tester, 1, view: n1View), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1View, 'Reply 1, 1:'));

          await sendInN1(tester, 4);

          expect(noteStands(tester, 4, view: n1View), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(n1View, 'Reply 1, 1:'));

          await sendInN1(tester, 12);

          expect(noteStands(tester, 12, view: n1View), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });
    },
  );

  group(
    "Given a review's note whole in its card, its talk longer than that holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await startWithReview(tester, n1Backend(replies: 10));
        await openReviewExpanded(tester);
        await openWhole(tester, noteCardOf('n1'));
        return scrolledUp(tester, noteCardOf('n1'));
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN1(tester, 1);

        expect(readsAt(tester, n1View), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN1(tester, 4);

        expect(readsAt(tester, n1View), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInN1(tester, 12);

        expect(readsAt(tester, n1View), (at: stood, noteUnder: true));
      });
    },
  );

  group(
    "Given a review's thread on GitHub, its four comments whole in its card,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, gitHubBackend(comments: 4));
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        holdsAll(tester, gitHubView);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInGitHubs(tester, 1);

        expect(noteStands(tester, 1, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInGitHubs(tester, 4);

        expect(noteStands(tester, 4, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInGitHubs(tester, 12);

        expect(noteStands(tester, 12, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      group('and the pointer at rest on its first comment,', () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubView, 'Comment 1, 1:'));

          await sendInGitHubs(tester, 1);

          expect(noteStands(tester, 1, view: gitHubView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubView, 'Comment 1, 1:'));

          await sendInGitHubs(tester, 4);

          expect(noteStands(tester, 4, view: gitHubView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(gitHubView, 'Comment 1, 1:'));

          await sendInGitHubs(tester, 12);

          expect(noteStands(tester, 12, view: gitHubView), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });
    },
  );

  group(
    "Given a review's thread on GitHub, longer than its card holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await startWithReview(tester, gitHubBackend(comments: 10));
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        return scrolledUp(tester, gitHubCard);
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInGitHubs(tester, 1);

        expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInGitHubs(tester, 4);

        expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInGitHubs(tester, 12);

        expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
      });
    },
  );
}
