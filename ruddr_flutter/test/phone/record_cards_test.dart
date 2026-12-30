import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadsFilter;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../shell/chat_pages_test.dart' show headingsAndRows;
import '../shell/decision_view_test.dart' show rowsBuilt;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_notes_test.dart' show inSendNotes;
import '../shell/page_threads_wait_test.dart' show holdPageViews;
import 'page_screen_test.dart' show listPagesFromAppBar, pressAndroidBack;
import 'page_threads_filter_test.dart' show choose, openOnPhone, rowsShown;
import 'threads_test.dart' show pressBack;
import '../shell/record_cards_test.dart'
    show n4Again, oneOpen, threadsCounted, v1Replied;
import '../support/app.dart' show holdDecisionViews, showChat;
import '../support/card_comes.dart' show openDesignPagesOnPhone;
import '../support/decision_fixtures.dart';
import '../support/focus.dart' show countsOn;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart' hide openOnPhone;
import '../support/same_threads.dart';
import '../support/phone_decision.dart'
    show
        onDecision,
        openPhoneDecision,
        showHome,
        showPhoneDecision,
        tapAndSettle,
        wordsOnDecision;
import '../support/semantics.dart';

// The app takes each record's card from the stream, and its thread when you
// open it, on the phone (S527; chat-open/p2 A; L457), as on the desktop
// (test/shell/record_cards_test.dart): a chat's cards draw from what the
// stream sends of each record; a decision's screen reads its options'
// words and its commits from its own watch, and a page opened its version
// and its thread from its own, standing as still bars till it comes; a
// move reaches the card and the page it moves; and Home's rows count the
// open decisions from their rows, no decision's own read opened for them.

/// Starts the phone on [backend], the decisions page's web side faked, and
/// opens Design pages over Home.
Future<void> showDesignPages(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(tester, backend, webWith());
  await showChat(tester, PagesPage.chat.id);
  await settle(tester);
}

/// Taps the decisions page's card's Open page, which opens the page full
/// screen, and lets it settle.
Future<void> openThePage(WidgetTester tester) async {
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages holding Shell P8's card on the phone, its options with their words, each record sent as its card, "
    'when Design pages opens, '
    "then P8's card draws its question and both options' titles (S527).",
    (tester) async {
      await openDesignPagesOnPhone(
        tester,
        DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card],
          },
        ),
      );

      Finder inCard(String text) => find.descendant(
        of: find.byType(DecisionCardView),
        matching: find.textContaining(text, findRichText: true),
      );
      expect(
        (
          question: inCard(DecisionsPage.p8Question).evaluate().isNotEmpty,
          a: inCard('Docked, with Pop out').evaluate().isNotEmpty,
          b: inCard('Always its own window').evaluate().isNotEmpty,
        ),
        (question: true, a: true, b: true),
      );
    },
  );

  group(
    'Given Design pages on the phone holding the decisions page, its notes going together, n4 and your write in it waiting, P9 asked on it waiting on you, each record sent as its card,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when Design pages opens, '
        "then the page's card says P9 waits on you and 2 notes to send (S527).",
        (tester) async {
          await showDesignPages(tester, backend);

          Finder inCard(String text) => find.descendant(
            of: find.byType(PageCardView),
            matching: find.textContaining(text, findRichText: true),
          );
          expect(
            (
              waits: inCard('1 question waits on you').evaluate().length,
              toSend: inCard('2 notes to send').evaluate().length,
            ),
            (waits: 1, toSend: 1),
          );
        },
      );

      testWidgets(
        'when Design pages opens and your second write in n4 comes from the server, '
        "then the page's card says 3 notes to send (S527).",
        (tester) async {
          await showDesignPages(tester, backend);

          backend.tellPage(PagesPage.id, PagesPage.v1Waiting.gained(n4Again));
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(PageCardView),
              matching: find.text('3 notes to send'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the page opens from its card, its sheet goes back to the threads, and your second write in n4 comes from the server, "
        "then the sheet's Send notes counts 3 (S527).",
        (tester) async {
          await showDesignPages(tester, backend);
          await openThePage(tester);
          await backToTheList(tester);

          backend.tellPage(PagesPage.id, PagesPage.v1Waiting.gained(n4Again));
          await letPageSettle(tester);

          expect(
            find.descendant(of: theSheet, matching: inSendNotes('3')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on the phone holding the decisions page, two of its threads settled and one open, your words in that one waiting to be sent, '
    'when Design pages opens, '
    "then the page's card says 1 note to send (S1007).",
    (tester) async {
      await showDesignPages(tester, pageWith(oneOpen));

      expect(
        find.descendant(
          of: find.byType(PageCardView),
          matching: find.text('1 note to send'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone holding the decisions page, two of its threads settled and one open, your words in that one waiting to be sent, '
    'when its Pages is tapped, '
    "then the page's row says 1 note to send (S1007).",
    (tester) async {
      await showDesignPages(tester, pageWith(oneOpen));

      await listPagesFromAppBar(tester);

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v1 · 1 note to send',
      ]);
    },
  );

  testWidgets(
    'Given the decisions page open on the phone, two of its threads settled and one open, your words in that one waiting to be sent, its Threads up, '
    'when All is tapped, '
    'then its sheet lists all three, the open one first (S1007).',
    (tester) async {
      await openOnPhone(tester, oneOpen);

      await choose(tester, ThreadsFilter.all);

      expect(
        rowsShown(tester),
        'Keep the dates short. / Round the corners. / Shorten the title.',
      );
    },
  );

  group(
    "Given Design pages on the phone holding the decisions page, its agent's reply the last word in your note n1, sent as its card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(view: v1Replied));

      testWidgets(
        "when the server holds the page's own read and the page opens from its card, "
        'then it stands as still bars where its lines will be, with no face over them, and its Threads counts nothing yet (S527).',
        (tester) async {
          holdPageViews(backend);
          await showDesignPages(tester, backend);

          await openThePage(tester);

          expect(
            (
              bars: inPage(find.byType(StillBars)).evaluate().length,
              face: find
                  .descendant(of: thePage, matching: find.byType(OnItsWayFace))
                  .evaluate()
                  .length,
              count: threadsCounted(1),
            ),
            (bars: 1, face: 0, count: 0),
          );
        },
      );

      testWidgets(
        "when the server holds the page's own read, the page opens from its card, and the server answers its read, "
        'then its bars are gone and its Threads counts n1, waiting on you (S527).',
        (tester) async {
          final held = holdPageViews(backend);
          await showDesignPages(tester, backend);
          await openThePage(tester);

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              bars: inPage(find.byType(StillBars)).evaluate().length,
              count: threadsCounted(1),
            ),
            (bars: 0, count: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Shell P8 waiting on you, its options with their words, each record sent as its card, "
    "when its screen opens on the phone and A's dot is tapped, "
    "then it draws A's words, read from its own watch (S527).",
    (tester) async {
      final backend = DecisionsPage.backend();

      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      await tapAndSettle(tester, find.bySemanticsLabel('Option A'));

      expect(
        (
          words: wordsOnDecision(
            'In the side panel, scaled to fit. Pop out gives it its own '
            'window at 100%.',
          ).evaluate().isNotEmpty,
          watched: backend.watchedViews.contains(DecisionsPage.p8.id),
        ),
        (words: true, watched: true),
      );
    },
  );

  testWidgets(
    "Given Search's P2 built by three commits, each record sent as its card, "
    'when its screen opens on the phone, '
    'then it says it was built by 3 commits, read from its own watch (S527).',
    (tester) async {
      final backend = rowsBuilt();

      await showPhoneDecision(tester, backend, DecisionsPage.rows.id);

      expect(
        (
          built: onDecision(
            find.textContaining('built by 3 commits'),
          ).evaluate().isNotEmpty,
          watched: backend.watchedViews.contains(DecisionsPage.rows.id),
        ),
        (built: true, watched: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's chats as the card state has them, Shell P8 waiting on you in Design pages, "
    'when Home shows on the phone, '
    "then Design pages' row counts P8, gold 1, and no decision's own read is opened (S527).",
    (tester) async {
      final backend = DecisionsPage.backend();

      await showHome(tester, backend);

      expect(countsOn(tester, 'Design pages'), 'gold 1');
      expect(backend.watchedViews, isEmpty);
    },
  );

  group(
    "Given the review of Design pages on the phone, your note on its picker's lines 42 to 43, its page's own read on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      testWidgets(
        "when its card's Open review is tapped, "
        'then its list holds none of its files without their threads (S527; chat-open/p2 A).',
        (tester) async {
          holdPageViews(backend);

          await openReviewOnPhone(tester, backend);

          expect(inReviewList(find.text('picker.dart')), findsNothing);
        },
      );

      testWidgets(
        "when its card's Open review is tapped, the read comes, and its list's Threads is tapped, "
        'then the list holds your thread.',
        (tester) async {
          final held = holdPageViews(backend);
          await openReviewOnPhone(tester, backend);
          held.complete();
          await letPageSettle(tester);

          await tester.tap(threadsKey);
          await letPageSettle(tester);

          expect(
            inReviewList(findWords('Lines 42–43  picker.dart')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages on the phone holding the decisions page, its agent's reply the last word in your note n1, the page opened from its card and read, then left by Back up to its chat, n4 and its agent's reply in it told meanwhile,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(view: v1Replied));

      testWidgets(
        'when the page opens again from its card while the server holds its read, '
        'then it stands as it was at once, with no bars, its Threads counting n1 alone (loading.md).',
        (tester) async {
          await showDesignPages(tester, backend);
          await openThePage(tester);
          await pressAndroidBack(tester);
          backend.tellPage(
            PagesPage.id,
            v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
          );
          holdPageViews(backend);

          await openThePage(tester);

          expect(
            (
              bars: inPage(find.byType(StillBars)).evaluate().length,
              one: threadsCounted(1),
              two: threadsCounted(2),
            ),
            (bars: 0, one: 1, two: 0),
          );
        },
      );

      testWidgets(
        'when the page opens again from its card while the server holds its read, and the server answers it, '
        'then its Threads counts n1 and n4, waiting on you (loading.md).',
        (tester) async {
          await showDesignPages(tester, backend);
          await openThePage(tester);
          await pressAndroidBack(tester);
          backend.tellPage(
            PagesPage.id,
            v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
          );
          final held = holdPageViews(backend);
          await openThePage(tester);

          held.complete();
          await letPageSettle(tester);

          expect(
            (one: threadsCounted(1), two: threadsCounted(2)),
            (one: 0, two: 1),
          );
        },
      );
    },
  );

  group(
    "Given Shell P8 at v2, your note on A and the patch it brought in its thread, its screen opened on the phone and read, then left by Back, Design pages' reply told meanwhile,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
        ),
      );

      testWidgets(
        'when its screen opens again while the server holds its read, '
        'then it draws your note at once, with no reply yet (loading.md).',
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await pressBack(tester);
          backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
          holdDecisionViews(backend);

          await openPhoneDecision(tester, DecisionsPage.p8.id);

          expect(
            (
              note: wordsOnDecision(
                DecisionsPage.p8Note.text!,
              ).evaluate().isNotEmpty,
              reply: wordsOnDecision(
                DecisionsPage.p8Reply.text!,
              ).evaluate().isNotEmpty,
            ),
            (note: true, reply: false),
          );
        },
      );

      testWidgets(
        'when its screen opens again while the server holds its read, and the server answers it, '
        "then it draws Design pages' reply under your note (loading.md).",
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await pressBack(tester);
          backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
          final held = holdDecisionViews(backend);
          await openPhoneDecision(tester, DecisionsPage.p8.id);

          held.complete();
          await tester.pump();
          await settle(tester);

          expect(
            wordsOnDecision(DecisionsPage.p8Reply.text!).evaluate().isNotEmpty,
            isTrue,
          );
        },
      );
    },
  );
}
