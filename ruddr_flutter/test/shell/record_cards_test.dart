import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadsFilter;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../support/app.dart'
    show
        closeSidePanel,
        holdDecisionViews,
        openDecision,
        pumpApp,
        readDecisions;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show inPanel, showDecision;
import '../support/focus.dart' show cardLines, countsOn, restOnRow;
import '../support/motion.dart' show settle;
import '../support/no_words_for_agent.dart' show resolvedWithNoWords;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import 'chat_pages_test.dart' show headingsAndRows;
import 'decision_view_test.dart' show commitsOf, rowsBuilt;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show inSendNotes;
import 'page_threads_wait_test.dart' show holdPageViews;
import 'review_notes_test.dart' show standsBetween;
import 'review_waiting_file_test.dart' show cardsOpen;

// The app takes each record's card from the stream, and its thread when you
// open it (S527; chat-open/p2 A; L457): a chat's cards draw from what the
// stream sends of each record, with none of its words; a decision opened
// reads its options' words and its commits from its own watch, and a page
// opened its version and its thread from its own, standing as still bars
// till it comes; a move reaches the card and the pane it moves; and the
// open decisions list their questions from their rows, no decision's own
// read opened for them. The fake backend's streams send cards as the
// server's do ([FakeCards]).

/// Your second write in n4, after n5, which waits with them on a page going
/// together.
final n4Again = PageEntry(
  kind: PageEntryKind.write,
  at: DateTime(2026, 11, 6, 14, 15),
  id: 'n6',
  note: 'n4',
  words: 'And on the phone too.',
);

/// The decisions page at v1, your note n1 its agent's reply the last word
/// in it, which waits on you.
final v1Replied = AgentPageView(
  page: PagesPage.id,
  version: 1,
  file: PagesPage.file,
  thread: [PagesPage.note, PagesPage.reply],
);

/// Three threads on the decisions page, two settled, your words in the third
/// not sent yet: all its card is sent of its thread is the third (S1007).
const oneOpen = <Same>[
  (words: 'Round the corners.', stands: Stands.resolved),
  (words: 'Shorten the title.', stands: Stands.resolved),
  (words: 'Keep the dates short.', stands: Stands.notSent),
];

/// Your write in the first of [oneOpen], which was settled, after all of them.
final writtenAgain = PageEntry(
  kind: PageEntryKind.write,
  at: DateTime(2026, 11, 6, 14, 55),
  id: 'n20',
  note: 'n1',
  words: 'A little more.',
);

/// [text] on the decisions page's card in its chat.
Finder inPageCard(String text) => find.descendant(
  of: find.byType(PageCardView),
  matching: find.textContaining(text, findRichText: true),
);

/// How many threads of the page's wait on you, as its bar's Threads counts
/// them: none while it counts none.
int threadsCounted(int count) => find
    .descendant(of: threadsButton, matching: find.text('$count'))
    .evaluate()
    .length;

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages holding Shell P8's card, its options with their words, each record sent as its card, "
    'when Design pages shows, '
    "then P8's card draws its question and both options' titles (S527).",
    (tester) async {
      await startWithPage(
        tester,
        DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card],
          },
        ),
        webWith(),
      );

      await tester.pump();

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

  testWidgets(
    'Given Design pages holding the decisions page, its notes going together, n4 and your write in it waiting, P9 asked on it waiting on you, each record sent as its card, '
    'when Design pages shows, '
    "then the page's card says P9 waits on you and 2 notes to send (S527).",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        ),
        webWith(),
      );

      await tester.pump();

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
    "Given PR #212's review in Design pages, its notes going together, your note on the picker's line 20 waiting, and tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, sent as its card, "
    'when Design pages shows, '
    "then the review's card says 1 note to send, as the resolved thread holds none (S304).",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [ReviewPage.foldedNote, ...resolvedWithNoWords],
        ),
      );

      await tester.pump();

      expect(inPageCard('1 note to send'), findsOneWidget);
    },
  );

  group(
    'Given Design pages holding the decisions page, its notes going together, n4 and your write in it waiting, P9 asked on it waiting on you, each record sent as its card,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets("when your note on P9's option A comes from the server, "
          "then the page's card says 3 notes to send (S527).", (tester) async {
        await startWithPage(tester, backend, webWith());

        backend.tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
        await letPageSettle(tester);

        expect(inPageCard('3 notes to send'), findsOneWidget);
      });

      testWidgets('when P10 is asked on the page, '
          "then the page's card says 2 questions wait on you (S527).", (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());

        backend.decisions = [...backend.decisions, PagesPage.p10];
        await letPageSettle(tester);

        expect(inPageCard('2 questions wait on you'), findsOneWidget);
      });

      testWidgets("when the page's v2 is published after its thread, "
          "then the page's card names v2 (S527).", (tester) async {
        await startWithPage(tester, backend, webWith());

        backend.publishPage(
          PagesPage.id,
          AgentPageView(
            page: PagesPage.id,
            version: 2,
            file: PagesPage.file,
            thread: [...PagesPage.v1Waiting.thread, PagesPage.v2Entry],
          ),
        );
        await letPageSettle(tester);

        expect(inPageCard('v2'), findsOneWidget);
      });
    },
  );

  group(
    'Given Design pages holding the decisions page, two of its threads settled and one open, your words in that one waiting to be sent,',
    () {
      late FakeBackend backend;

      setUp(() => backend = pageWith(oneOpen));

      testWidgets('when Pages is clicked, '
          "then the page's card and its row each say 1 note to send (S1007).", (
        tester,
      ) async {
        await startWithPage(tester, backend, pageWebWith(oneOpen));

        await openPages(tester);

        expect(inPageCard('1 note to send'), findsOneWidget);
        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v1 · 1 note to send',
        ]);
      });

      testWidgets('when the page opens, its Threads is clicked, and then All, '
          'then its margin holds all three threads (S1007).', (tester) async {
        await startWithPage(tester, backend, pageWebWith(oneOpen));
        await openPageExpanded(tester);
        await openThreads(tester);

        await tester.tap(inMargin(find.text(ThreadsFilter.all.label)));
        await letPageSettle(tester);

        expect(
          [
            for (final thread in oneOpen)
              inMargin(find.text(thread.words)).evaluate().length,
          ],
          [1, 1, 1],
        );
      });

      testWidgets('when your write in a settled one comes from the server, '
          "then the page's card says 2 notes to send (S1007).", (tester) async {
        await startWithPage(tester, backend, pageWebWith(oneOpen));

        backend.tellPage(
          PagesPage.id,
          backend.pageViewOf(PagesPage.id)!.gained(writtenAgain),
        );
        await letPageSettle(tester);

        expect(inPageCard('2 notes to send'), findsOneWidget);
      });
    },
  );

  group(
    "Given Design pages holding the decisions page, its agent's reply the last word in your note n1, sent as its card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(view: v1Replied));

      testWidgets(
        "when the server holds the page's own read and the page opens beside the chat, "
        'then it stands as still bars where its lines will be, with no face over them, and its Threads counts nothing yet (S527).',
        (tester) async {
          holdPageViews(backend);
          await startWithPage(tester, backend, webWith());

          await openPageIn(tester);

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
        "when the server holds the page's own read, the page opens beside the chat, and the server answers its read, "
        'then its bars are gone and its Threads counts n1, waiting on you (S527).',
        (tester) async {
          final held = holdPageViews(backend);
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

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

  group(
    'Given Design pages holding the decisions page, its notes going together, n4 and your write in it waiting, sent as its card, the page open beside the chat,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        ),
      );

      testWidgets(
        'when your second write in n4 comes from the server, '
        "then the page's card says 3 notes to send, and the page's Send notes counts 3 (S527).",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          backend.tellPage(PagesPage.id, PagesPage.v1Waiting.gained(n4Again));
          await letPageSettle(tester);

          expect(
            (
              card: find
                  .descendant(
                    of: find.byType(PageCardView),
                    matching: find.text('3 notes to send'),
                  )
                  .evaluate()
                  .length,
              send: inSendNotes('3').evaluate().length,
            ),
            (card: 1, send: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's P2 built by three commits, its options with their words, each record sent as its card, "
    'when it opens in the side panel, '
    "then it draws B's words and its three commits, read from its own watch (S527).",
    (tester) async {
      final backend = rowsBuilt();
      await showDecision(tester, backend, DecisionsPage.rows.id);

      expect(
        (
          words: inPanel(
            find.textContaining(
              'One line a result, its context muted.',
              findRichText: true,
            ),
          ).evaluate().isNotEmpty,
          commits: commitsOf(tester).length,
          watched: backend.watchedViews.contains(DecisionsPage.rows.id),
        ),
        (words: true, commits: 3, watched: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's chats as the card state has them, Shell P8 waiting on you in Design pages, "
    'when the app starts, '
    "then Design pages' row counts P8, gold 1, and no decision's own read is opened (S527).",
    (tester) async {
      final backend = DecisionsPage.backend();
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await readDecisions(tester);

      expect(countsOn(tester, 'Design pages'), 'gold 1');
      expect(backend.watchedViews, isEmpty);
    },
  );

  testWidgets(
    "Given kestrel's chats as the card state has them, Shell P8 waiting on you in Design pages, "
    "when the pointer rests on Design pages' row, "
    "then its card names P8 by its question, and no decision's own read is opened (S527).",
    (tester) async {
      final backend = DecisionsPage.backend();
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);

      await restOnRow(tester, 'Design pages');

      expect(
        (
          question: cardLines(tester).contains(DecisionsPage.p8Question),
          reads: backend.watchedViews.length,
        ),
        (question: true, reads: 0),
      );
    },
  );

  group(
    "Given the review of Design pages, your note on its picker's lines 42 to 43, its page's own read on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      testWidgets(
        'when it opens docked, '
        'then its code draws none of its lines without your note (S527; chat-open/p2 A).',
        (tester) async {
          holdPageViews(backend);
          await startWithReview(tester, backend);

          await openReviewDocked(tester);

          expect(
            (
              code: reviewCode.evaluate().length,
              note: noteCardOf('n1').evaluate().length,
            ),
            (code: 0, note: 0),
          );
        },
      );

      testWidgets('when it opens docked and the read comes, '
          "then its code stands with your note's card at its lines.", (
        tester,
      ) async {
        final held = holdPageViews(backend);
        await startWithReview(tester, backend);
        await openReviewDocked(tester);

        held.complete();
        await letPageSettle(tester);

        expect(
          (
            code: reviewCode.evaluate().length,
            note: noteCardOf('n1').evaluate().length,
          ),
          (code: 1, note: 1),
        );
      });
    },
  );

  group(
    "Given the decisions page, its agent's reply the last word in your note n1, opened beside the chat and read, then closed, n4 and its agent's reply in it told meanwhile,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(view: v1Replied));

      testWidgets(
        'when it opens again while the server holds its read, '
        'then it stands as it was at once, with no bars, its Threads counting n1 alone (loading.md).',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);
          await closeSidePanel(tester);
          backend.tellPage(
            PagesPage.id,
            v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
          );
          holdPageViews(backend);

          await openPageIn(tester);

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
        'when it opens again while the server holds its read, and the server answers it, '
        'then its Threads counts n1 and n4, waiting on you (loading.md).',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);
          await closeSidePanel(tester);
          backend.tellPage(
            PagesPage.id,
            v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
          );
          final held = holdPageViews(backend);
          await openPageIn(tester);

          held.complete();
          await letPageSettle(tester);

          expect(
            (one: threadsCounted(1), two: threadsCounted(2)),
            (one: 0, two: 1),
          );
        },
      );

      testWidgets(
        'when it opens again on n4 while the server holds its read, and the server answers it, '
        "then the page goes to n4's element (loading.md).",
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          await closeSidePanel(tester);
          backend.tellPage(
            PagesPage.id,
            v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
          );
          final held = holdPageViews(backend);
          await openPageIn(tester, shows: const PageNoteShows('n4'));

          held.complete();
          await letPageSettle(tester);

          expect(
            web.shown.wentTo.map((each) => each.address),
            contains(PagesPage.n4.address),
          );
        },
      );

      testWidgets('when it opens again on n1 while the server holds its read, '
          "then the page goes to n1's element at once (loading.md).", (
        tester,
      ) async {
        final web = webWith();
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await closeSidePanel(tester);
        backend.tellPage(
          PagesPage.id,
          v1Replied.gained(PagesPage.n4).gained(PagesPage.n4Reply),
        );
        holdPageViews(backend);

        await openPageIn(tester, shows: const PageNoteShows('n1'));

        expect(
          web.shown.wentTo.map((each) => each.address),
          contains(PagesPage.note.address),
        );
      });
    },
  );

  group(
    "Given the review of Design pages, your note on its picker's lines 42 to 43, opened beside the chat, then closed, your note on the picker's line 20 written on another device meanwhile,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      testWidgets(
        "when it opens again on line 20's note, as its line in the chat opens it, "
        "then that note's card opens between line 20 and line 21, the fold around them open (loading.md).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          await closeSidePanel(tester);
          backend.tellPage(
            ReviewPage.id,
            ReviewPage.viewOf([ReviewPage.note, ReviewPage.foldedNote]),
          );

          await openPageIn(
            tester,
            id: ReviewPage.id,
            shows: const PageNoteShows('n3'),
          );
          await letPageSettle(tester);

          expect(
            (
              open: cardsOpen(tester),
              between: standsBetween(
                tester,
                noteCardOf('n3'),
                above: ReviewPage.pickerAtHead[19],
                below: ReviewPage.pickerAtHead[20],
              ),
            ),
            (open: ReviewPage.foldedNote.id, between: true),
          );
        },
      );

      testWidgets(
        "when it opens again on line 20's note while the server holds its read, and the server answers it, "
        "then that note's card opens between line 20 and line 21, the fold around them open (loading.md).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          await closeSidePanel(tester);
          backend.tellPage(
            ReviewPage.id,
            ReviewPage.viewOf([ReviewPage.note, ReviewPage.foldedNote]),
          );
          final held = holdPageViews(backend);
          await openPageIn(
            tester,
            id: ReviewPage.id,
            shows: const PageNoteShows('n3'),
          );

          held.complete();
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(
            (
              open: cardsOpen(tester),
              between: standsBetween(
                tester,
                noteCardOf('n3'),
                above: ReviewPage.pickerAtHead[19],
                below: ReviewPage.pickerAtHead[20],
              ),
            ),
            (open: ReviewPage.foldedNote.id, between: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review of Design pages, your notes on its picker's lines 42 to 43 and on its line 20, among the lines folded between its changes, opened beside the chat, then closed, "
    "when it opens again on line 20's note while the server holds its read, "
    'then its card stands open between line 20 and line 21 at once, the fold around them open (loading.md).',
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.foldedNote]),
      );
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await closeSidePanel(tester);
      holdPageViews(backend);

      await openPageIn(
        tester,
        id: ReviewPage.id,
        shows: const PageNoteShows('n3'),
      );
      await letPageSettle(tester);

      expect(
        (
          open: cardsOpen(tester),
          between: standsBetween(
            tester,
            noteCardOf('n3'),
            above: ReviewPage.pickerAtHead[19],
            below: ReviewPage.pickerAtHead[20],
          ),
        ),
        (open: ReviewPage.foldedNote.id, between: true),
      );
    },
  );

  group(
    "Given Shell P8 at v2, your note on A and the patch it brought in its thread, opened in the side panel and read, then closed, Design pages' reply told meanwhile,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
        ),
      );

      testWidgets('when it opens again while the server holds its read, '
          'then it draws your note at once, with no reply yet (loading.md).', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await closeSidePanel(tester);
        backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
        holdDecisionViews(backend);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await settle(tester);

        expect(
          (
            note: inPanel(
              find.text(DecisionsPage.p8Note.text!, findRichText: true),
            ).evaluate().isNotEmpty,
            reply: inPanel(
              find.text(DecisionsPage.p8Reply.text!, findRichText: true),
            ).evaluate().isNotEmpty,
          ),
          (note: true, reply: false),
        );
      });

      testWidgets(
        'when it opens again while the server holds its read, and the server answers it, '
        "then it draws Design pages' reply under your note (loading.md).",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await closeSidePanel(tester);
          backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
          final held = holdDecisionViews(backend);
          openDecision(tester, DecisionsPage.p8.id);
          await tester.pump();
          await settle(tester);

          held.complete();
          await tester.pump();
          await settle(tester);

          expect(
            inPanel(
              find.text(DecisionsPage.p8Reply.text!, findRichText: true),
            ).evaluate().isNotEmpty,
            isTrue,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Shell P8 at v2, your note on A in its thread, which the server has no view of, '
    "when it opens in the side panel, the server comes to have its view, and \"Couldn't read the decision\" is clicked, "
    'then it draws your note.',
    (tester) async {
      final backend = DecisionsPage.backend();
      backend.forgetDecisionView(DecisionsPage.p8.id);
      await showDecision(tester, backend, DecisionsPage.p8.id);

      backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Patched);
      await tester.tap(inPanel(find.text("Couldn't read the decision")));
      await tester.pump();
      await settle(tester);

      expect(
        inPanel(
          find.text(DecisionsPage.p8Note.text!, findRichText: true),
        ).evaluate().isNotEmpty,
        isTrue,
      );
    },
  );
}
