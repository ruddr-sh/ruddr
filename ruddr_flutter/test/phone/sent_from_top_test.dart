import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueTalk;

import '../shell/one_card_test.dart' show latestDotShown, latestShown;
import '../shell/review_notes_test.dart' show noteBackend;
import '../shell/sent_shows_cards_test.dart' show gitHubBackend;
import '../shell/sent_shows_threads_test.dart' show talkedIssue;
import '../shell/thread_stays_test.dart' show reply;
import '../support/app.dart' show deliver;
import '../support/decision_read.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart' show theSheet;
import '../support/phone_decision.dart';
import '../support/phone_issues.dart' show openLocalDatabaseOnPhone;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart' show reviewSheet;
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_fixtures.dart';
import 'answer_lost_test.dart' show openGitHubThreadOnPhone;
import 'review_github_threads_test.dart' show sheetGitHubThread;
import 'sent_shows_test.dart'
    show
        gitHubView,
        openN1OnPhone,
        openN4OnPhone,
        reviewSheetView,
        screenView,
        sendInDecision,
        sendInReviews,
        sendInSheet,
        sheetView;
import 'sent_shows_threads_test.dart'
    show issueTalkView, postReply, sendInThread, threadView;
import 'thread_queue_back_test.dart' show openContextWholeOnPhone;

// On the phone, what you send takes a thread's view to its foot from its top
// too, where it opened, unless you scrolled it since (A768), as on the desktop
// (test/shell/sent_from_top_test.dart): in a decision on its screen, in a page's
// and a review's note in their sheets, which open at their top, in an issue and
// in a chat's thread on its own screen. A view that held all of its thread, or
// that you scrolled up from its foot, in sent_shows_test.dart and
// sent_shows_threads_test.dart.

/// Its agent's answer to your note [note], twelve paragraphs long, longer than
/// a sheet holds.
PageEntry longAnswer(String note) => PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, 40),
  id: 'n60',
  note: note,
  words: paragraphs('Reply 1', 12),
);

/// The page's server with that answer to your note n4.
FakeBackend n4LongBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [...PagesPage.v1TwoNotes.thread, longAnswer('n4')],
  ),
  questions: [PagesPage.p9],
);

void main() {
  readsSemantics();

  group('Given a decision longer than its screen, opened at its top,', () {
    Future<void> open(WidgetTester tester) async {
      await showPhoneDecision(
        tester,
        lampsBackend(
          lampsView(
            context: 4,
            a: 2,
            b: 2,
            c: 2,
            talk: [lampsReply(2, long: 4)],
          ),
        ),
        lamps.id,
      );
      standsAtTop(tester, screenView);
    }

    testWidgets('when you send one paragraph over the keyboard, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInDecision(tester, 1);

      expect(noteStands(tester, 1, view: screenView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInDecision(tester, 12);

      expect(noteStands(tester, 12, view: screenView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets(
      'when you drag it up and send one paragraph over the keyboard, '
      'then the view stays where you scrolled it, To the latest over your words under it.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, screenView);
        await sendInDecision(tester, 1);

        expect(readsOver(tester, find.byType(DecisionScreen)), (
          at: stood,
          noteUnder: true,
          latest: true,
        ));
      },
    );

    testWidgets(
      'when you drag it up and send twelve paragraphs over the keyboard, '
      'then the view stays where you scrolled it, To the latest over your words under it.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, screenView);
        await sendInDecision(tester, 12);

        expect(readsOver(tester, find.byType(DecisionScreen)), (
          at: stood,
          noteUnder: true,
          latest: true,
        ));
      },
    );
  });

  group(
    "Given a page's note and its agent's answer, longer than the sheet holds, opened at its top,",
    () {
      late FakeBackend backend;

      setUp(() => backend = n4LongBackend());

      Future<void> open(WidgetTester tester) async {
        await openN4OnPhone(tester, backend);
        standsAtTop(tester, sheetView);
      }

      testWidgets(
        'when a message you sent in it from your PC comes in, '
        'then the view stays at its top, To the latest showing at its foot with no dot.',
        (tester) async {
          await open(tester);

          backend.tellPage(
            PagesPage.id,
            backend
                .pageViewOf(PagesPage.id)!
                .gained(
                  PageEntry(
                    kind: PageEntryKind.write,
                    at: DateTime(2026, 11, 6, 14, 45),
                    id: 'n61',
                    note: 'n4',
                    words: 'And on the PC?',
                  ),
                ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (
              at: standsAt(tester, sheetView).pixels,
              latest: latestShown(tester, theSheet),
              dot: latestDotShown(tester, theSheet),
            ),
            (at: 0, latest: 1, dot: 0),
          );
        },
      );

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInSheet(tester, 1);

        expect(noteStands(tester, 1, view: sheetView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInSheet(tester, 12);

        expect(noteStands(tester, 12, view: sheetView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets(
        'when you drag it up and send one paragraph over the keyboard, '
        'then the view stays where you scrolled it, To the latest over your words under it.',
        (tester) async {
          await open(tester);

          final stood = await dragFromTop(tester, sheetView);
          await sendInSheet(tester, 1);

          expect(readsOver(tester, theSheet), (
            at: stood,
            noteUnder: true,
            latest: true,
          ));
        },
      );

      testWidgets(
        'when you drag it up and send twelve paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest over your words under it.',
        (tester) async {
          await open(tester);

          final stood = await dragFromTop(tester, sheetView);
          await sendInSheet(tester, 12);

          expect(readsOver(tester, theSheet), (
            at: stood,
            noteUnder: true,
            latest: true,
          ));
        },
      );
    },
  );

  group(
    "Given a review's note and its agent's answer, longer than the sheet holds, opened at its top,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openN1OnPhone(tester, noteBackend(thread: [longAnswer('n1')]));
        standsAtTop(tester, reviewSheetView);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInReviews(tester, 1);

        expect(noteStands(tester, 1, view: reviewSheetView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInReviews(tester, 12);

        expect(noteStands(tester, 12, view: reviewSheetView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets(
        'when you drag it up and send one paragraph over the keyboard, '
        'then the view stays where you scrolled it, To the latest over your words under it.',
        (tester) async {
          await open(tester);

          final stood = await dragFromTop(tester, reviewSheetView);
          await sendInReviews(tester, 1);

          expect(readsOver(tester, reviewSheet), (
            at: stood,
            noteUnder: true,
            latest: true,
          ));
        },
      );

      testWidgets(
        'when you drag it up and send twelve paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest over your words under it.',
        (tester) async {
          await open(tester);

          final stood = await dragFromTop(tester, reviewSheetView);
          await sendInReviews(tester, 12);

          expect(readsOver(tester, reviewSheet), (
            at: stood,
            noteUnder: true,
            latest: true,
          ));
        },
      );
    },
  );

  testWidgets(
    "Given a review's thread on GitHub, longer than the sheet holds, opened at its top, "
    'when a reply you wrote in it from your PC comes in, waiting for Post, '
    'then the view stays at its top, To the latest showing at its foot with no dot.',
    (tester) async {
      final backend = gitHubBackend(comments: 10);
      await openGitHubThreadOnPhone(tester, backend);
      standsAtTop(tester, gitHubView);

      backend.tellPage(
        ReviewPage.id,
        backend
            .pageViewOf(ReviewPage.id)!
            .gained(
              PageEntry(
                kind: PageEntryKind.note,
                at: DateTime(2026, 11, 23, 11),
                id: 'n4',
                note: 'n4',
                words: '',
                path: '${ReviewPage.picker}:42-43',
                github: PullReview.thread.id,
              ),
            )
            .gained(
              PageEntry(
                kind: PageEntryKind.draft,
                at: DateTime(2026, 11, 23, 11, 2),
                id: 'n5',
                note: 'n4',
                words: 'It returns so that a second pick keeps nothing.',
                byYou: true,
              ),
            ),
      );
      await deliver(tester);
      await settle(tester);

      expect(
        (
          at: standsAt(tester, gitHubView).pixels,
          latest: latestShown(tester, sheetGitHubThread),
          dot: latestDotShown(tester, sheetGitHubThread),
        ),
        (at: 0, latest: 1, dot: 0),
      );
    },
  );

  group("Given harbor's #6150 longer than its screen, opened at its top,", () {
    Future<void> open(WidgetTester tester) async {
      await openLocalDatabaseOnPhone(tester, talkedIssue(comments: 8, long: 3));
      standsAtTop(tester, issueTalkView);
    }

    testWidgets(
      'when you send one paragraph over the keyboard to GitHub by Post reply, '
      "then it ends at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await postReply(tester, 1);

        expect(noteStands(tester, 1, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );

    testWidgets(
      'when you send twelve paragraphs over the keyboard to GitHub by Post reply, '
      "then they end at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await postReply(tester, 12);

        expect(noteStands(tester, 12, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );

    testWidgets(
      'when you drag it up and send one paragraph over the keyboard to GitHub by Post reply, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, issueTalkView);
        await postReply(tester, 1);

        expect(
          (
            at: standsAt(tester, issueTalkView).pixels,
            latest: latestShown(tester, find.byType(IssueTalk)),
          ),
          (at: stood, latest: 1),
        );
      },
    );

    testWidgets(
      'when you drag it up and send twelve paragraphs over the keyboard to GitHub by Post reply, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, issueTalkView);
        await postReply(tester, 12);

        expect(
          (
            at: standsAt(tester, issueTalkView).pixels,
            latest: latestShown(tester, find.byType(IssueTalk)),
          ),
          (at: stood, latest: 1),
        );
      },
    );
  });

  group("Given a chat's thread longer than its own screen, opened at its top,", () {
    Future<void> open(WidgetTester tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [
          for (var number = 1; number <= 20; number++) reply(number, long: 1),
        ]);
      await openContextWholeOnPhone(tester, backend);
      standsAtTop(tester, threadView);
    }

    testWidgets('when you send one paragraph over the keyboard, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 1);

      expect(noteStands(tester, 1, view: threadView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 12);

      expect(noteStands(tester, 12, view: threadView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets(
      'when you drag it up and send one paragraph over the keyboard, '
      'then the view stays where you scrolled it, To the latest marking your words under it.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, threadView);
        await sendInThread(tester, 1);

        expect(readsUp(tester, find.byType(ThreadWhole)), (
          at: stood,
          marked: true,
        ));
      },
    );

    testWidgets(
      'when you drag it up and send twelve paragraphs over the keyboard, '
      'then the view stays where you scrolled it, To the latest marking your words under it.',
      (tester) async {
        await open(tester);

        final stood = await dragFromTop(tester, threadView);
        await sendInThread(tester, 12);

        expect(readsUp(tester, find.byType(ThreadWhole)), (
          at: stood,
          marked: true,
        ));
      },
    );
  });
}
