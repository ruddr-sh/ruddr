import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show CardFoot;

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/sent_shows_cards_test.dart'
    show gitHubBackend, n1Backend, n4Backend;
import '../shell/sent_shows_test.dart' show p9Backend;
import '../shell/thread_foot_test.dart' show n4TalkedBackend, talkIn;
import '../support/app.dart';
import '../support/decision_read.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/motion.dart' show settle;
import '../support/thread_cards.dart'
    show askDesignPages, fieldOf, gitHubCardIn, talkCardIn;
import 'answer_lost_test.dart' show openGitHubThreadOnPhone;
import 'decision_keyboard_test.dart' show showP9InItsSheet;
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone;
import 'review_github_threads_test.dart' show sheetGitHubThread;
import 'sheet_pulls_down_test.dart' show pullUp;

// On the phone, what you send shows whole at its thread's foot, though the
// keyboard and the box you wrote it in took the room (A579), as on the
// desktop (test/shell/sent_shows_test.dart); once you scrolled up, the view
// stays where you scrolled it, where its box stands clear of it. Here a decision's thread, on its screen and in
// its page's sheet, a page's note's, a review's and GitHub's; a chat's thread,
// a file's, an issue and the chat in sent_shows_threads_test.dart.

/// Opens your note n4 whole in the page's sheet, on [backend].
Future<void> openN4OnPhone(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(
    tester,
    backend,
    webWith(n4: n4OnPhone, n1: n1OnPhone),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
  await tester.tap(n4Row);
  await letPageSettle(tester);
}

/// Opens your note n1 whole in the review's sheet, on [backend].
Future<void> openN1OnPhone(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.textContaining('42')).first);
  await letPageSettle(tester);
}

/// The scrolls of the decision's screen, of what the page's sheet holds, and of
/// what the review's holds, its note's thread and GitHub's.
Finder get screenView => talkIn(find.byType(DecisionScreen));
Finder get sheetView => talkIn(theSheet);
Finder get reviewSheetView => talkIn(reviewSheet);
Finder get gitHubView => talkIn(sheetGitHubThread);

/// Writes your note [long] paragraphs long over the keyboard, in the box of
/// the decision's screen, and sends it.
Future<void> sendInDecision(WidgetTester tester, int long) => sendOverKeyboard(
  tester,
  long,
  thread: find.byType(DecisionScreen),
  send: sendIn(find.byType(DecisionScreen)),
);

/// The same, in the box of what the page's sheet holds.
Future<void> sendInSheet(WidgetTester tester, int long) =>
    sendOverKeyboard(tester, long, thread: theSheet, send: sendIn(theSheet));

/// The same, in the box of the review's note's thread.
Future<void> sendInReviews(WidgetTester tester, int long) => sendOverKeyboard(
  tester,
  long,
  thread: reviewSheet,
  send: inReviewSheet(find.text(CardFoot.addNoteLabel)),
);

/// The same, in the box of GitHub's card in the review's thread there, which
/// stands alone in the sheet: your reply, into your review.
Future<void> sendInGitHubs(WidgetTester tester, int long) => sendOverKeyboard(
  tester,
  long,
  thread: sheetGitHubThread,
  send: lastInFoot(gitHubCardIn(sheetGitHubThread)),
);

/// The same, in the box of your talk's card in the review's thread on GitHub,
/// whose two cards the one scroll of the sheet holds.
Future<void> sendInTalk(WidgetTester tester, int long) => sendOverKeyboard(
  tester,
  long,
  thread: sheetGitHubThread,
  carried: fieldOf(talkCardIn(sheetGitHubThread)),
  send: lastInFoot(talkCardIn(sheetGitHubThread)),
);

/// Writes your note [long] paragraphs long in that box, scrolls up until its card
/// is all under the view, and sends it from there by the keys of a keyboard.
/// Gives where the view stood as it went.
Future<double> sendFromOverTalk(WidgetTester tester, int long) async {
  final talk = talkCardIn(sheetGitHubThread);
  await tester.enterText(fieldOf(talk), mine(long));
  await settle(tester);
  final stood = await dragUpPast(tester, gitHubView, talk);
  await ctrlEnter(tester);
  await deliver(tester);
  await settle(tester);
  return stood;
}

void main() {
  readsSemantics();

  group('Given a decision whole on its screen, nothing in its thread,', () {
    Future<void> open(WidgetTester tester) async {
      await showPhoneDecision(
        tester,
        lampsBackend(lampsView(context: 1, a: 1, b: 1, c: 1)),
        lamps.id,
      );
      holdsAll(tester, screenView);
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

    testWidgets('when you send four paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInDecision(tester, 4);

      expect(noteStands(tester, 4, view: screenView), (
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
  });

  group(
    'Given a decision longer than its screen, scrolled up from its foot,',
    () {
      Future<double> open(WidgetTester tester) async {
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
        return scrolledUp(tester, find.byType(DecisionScreen));
      }

      testWidgets('when you send one paragraph over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInDecision(tester, 1);

        expect(readsAt(tester, screenView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInDecision(tester, 4);

        expect(readsAt(tester, screenView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInDecision(tester, 12);

        expect(readsAt(tester, screenView), (at: stood, noteUnder: true));
      });
    },
  );

  group("Given a page's question whole in the page's sheet, pulled up,", () {
    Future<void> open(WidgetTester tester) async {
      await showP9InItsSheet(tester, p9Backend(talk: const []));
      await pullUp(tester);
      holdsAll(tester, sheetView);
    }

    testWidgets('when you send one paragraph over the keyboard, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInSheet(tester, 1);

      expect(noteStands(tester, 1, view: sheetView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send four paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInSheet(tester, 4);

      expect(noteStands(tester, 4, view: sheetView), (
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
  });

  group(
    "Given a page's question longer than the page's sheet holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await showP9InItsSheet(
          tester,
          p9Backend(talk: [lampsReply(2, long: 12)]),
        );
        return scrolledUp(tester, theSheet);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 1);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 4);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 12);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });
    },
  );

  group(
    "Given a page's note and two messages after it, whole in the sheet,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openN4OnPhone(tester, n4Backend(replies: 2));
        holdsAll(tester, sheetView);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInSheet(tester, 1);

        expect(noteStands(tester, 1, view: sheetView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInSheet(tester, 4);

        expect(noteStands(tester, 4, view: sheetView), (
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
    },
  );

  group(
    "Given a page's note whole in the sheet, its talk longer than that holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openN4OnPhone(tester, n4TalkedBackend());
        return scrolledUp(tester, theSheet);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 1);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 4);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInSheet(tester, 12);

        expect(readsAt(tester, sheetView), (at: stood, noteUnder: true));
      });
    },
  );

  group("Given a review's note and its agent's reply, whole in the sheet,", () {
    Future<void> open(WidgetTester tester) async {
      await openN1OnPhone(tester, n1Backend(replies: 1));
      holdsAll(tester, reviewSheetView);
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

    testWidgets('when you send four paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInReviews(tester, 4);

      expect(noteStands(tester, 4, view: reviewSheetView), (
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
  });

  group(
    "Given a review's note whole in the sheet, its talk longer than that holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openN1OnPhone(tester, n1Backend(replies: 10));
        return scrolledUp(tester, reviewSheet);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInReviews(tester, 1);

        expect(readsAt(tester, reviewSheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInReviews(tester, 4);

        expect(readsAt(tester, reviewSheetView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInReviews(tester, 12);

        expect(readsAt(tester, reviewSheetView), (at: stood, noteUnder: true));
      });
    },
  );

  group(
    "Given a review's thread on GitHub, its comment whole in the sheet, and your talk under it opened by Ask,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openGitHubThreadOnPhone(tester, gitHubBackend(comments: 1));
        await askDesignPages(tester, sheetGitHubThread);
        holdsAll(tester, gitHubView);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 1);

        expect(noteStands(tester, 1, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 4);

        expect(noteStands(tester, 4, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 12);

        expect(noteStands(tester, 12, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });
    },
  );

  group(
    "Given a review's thread on GitHub, longer than the sheet holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openGitHubThreadOnPhone(tester, gitHubBackend(comments: 10));
        return scrolledUp(tester, sheetGitHubThread);
      }

      testWidgets(
        'when you reply on GitHub in one paragraph over the keyboard, '
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          final stood = await open(tester);

          await sendInGitHubs(tester, 1);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        'when you reply on GitHub in four paragraphs over the keyboard, '
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          final stood = await open(tester);

          await sendInGitHubs(tester, 4);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        'when you reply on GitHub in twelve paragraphs over the keyboard, '
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          final stood = await open(tester);

          await sendInGitHubs(tester, 12);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );
    },
  );

  group(
    "Given a review's thread on GitHub, longer than the sheet holds, and your talk under it opened by Ask,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openGitHubThreadOnPhone(tester, gitHubBackend(comments: 10));
        await askDesignPages(tester, sheetGitHubThread);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 1);

        expect(noteStands(tester, 1, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 4);

        expect(noteStands(tester, 4, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInTalk(tester, 12);

        expect(noteStands(tester, 12, view: gitHubView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets(
        "when you write one paragraph in your talk's box, scroll up past its card, and send it by a keyboard's keys, "
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          await open(tester);

          final stood = await sendFromOverTalk(tester, 1);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        "when you write four paragraphs in your talk's box, scroll up past its card, and send them by a keyboard's keys, "
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          await open(tester);

          final stood = await sendFromOverTalk(tester, 4);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        "when you write twelve paragraphs in your talk's box, scroll up past its card, and send them by a keyboard's keys, "
        'then the view stays where you scrolled it, your words under it (A768).',
        (tester) async {
          await open(tester);

          final stood = await sendFromOverTalk(tester, 12);

          expect(readsAt(tester, gitHubView), (at: stood, noteUnder: true));
        },
      );
    },
  );
}
