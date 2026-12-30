import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show AskAgentButton;
import 'package:ruddr_flutter/src/shell/decision_field.dart' show DecisionFoot;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show NoteEditBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/app.dart' show FakeFrame, mouseIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_send_notes.dart' show pageWithNotes;
import '../support/pull_asks.dart' show HarborAsk, askSheet;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show boxIn;
import '../support/to_send.dart';
import 'edits_go_with_notes_test.dart' show clickEdit;
import 'page_answers_test.dart' show editBox;
import 'page_margin_test.dart' show n4Card, webWith;
import 'page_note_images_test.dart'
    show n5OfScreen, n5WaitingWithScreen, n5Words;
import 'page_notes_test.dart' show sendNotes, threadWordsIn;

// Resting on Send notes lists what it sends (A710; the owner, 2026-12-29:
// "Hovering "send notes" could show the list of notes to send"): a row each, in
// the page's order, by what its count counts.

/// P9's question, which its answer with no words says.
final _p9Asks = PagesPage.p9View.question;

/// What the rows read of n4 and your reply in it.
final _n4Rows = [
  (on: onN4, words: PagesPage.n4.words!),
  (on: onN4, words: PagesPage.n4More.words!),
];

/// Ask an agent, in the bar of a review no agent holds.
Finder get _ask =>
    find.descendant(of: theReview, matching: find.byType(AskAgentButton));

/// Your Resolve in tvaldez's thread on GitHub, on the picker's lines 42 to 43,
/// as the server keeps it (S304): the note it began there, with no words, and
/// the resolve.
final _resolveBegan = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 23, 11),
  id: 'n7',
  note: 'n7',
  words: '',
  path: '${ReviewPage.picker}:42-43',
  github: 501,
);
final _resolved = PageEntry(
  kind: PageEntryKind.resolve,
  at: DateTime(2026, 11, 23, 11),
  note: 'n7',
  upTo: 7,
  byYou: true,
);

void main() {
  readsSemantics();

  group(
    'Given your note n4, your reply in it and your answer A to P9 waiting on the decisions page, docked,',
    () {
      late FakeBackend backend;

      setUp(() => backend = threeWait());

      Future<void> given(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);
      }

      testWidgets(
        'when the pointer rests on Send notes, '
        'then a card lists the three in the order they stand on the page, the answer by its option.',
        (tester) async {
          await given(tester);

          await restOnSends(tester, sendNotes);

          expect(toSendRows(tester), [
            ..._n4Rows,
            (on: 'P9 · A', words: _p9Asks),
          ]);
        },
      );

      testWidgets(
        'when the pointer rests on Send notes, '
        'then the card says 3 notes to send, and at its foot Send notes and Ctrl+Enter.',
        (tester) async {
          await given(tester);

          await restOnSends(tester, sendNotes);

          expect(inToSend(find.text('3 notes to send')), findsOneWidget);
          expect(inToSend(find.text('Send notes')), findsOneWidget);
          expect(inToSend(find.text('Ctrl+Enter')), findsOneWidget);
        },
      );

      testWidgets(
        'when the pointer rests on Send notes, and goes into the card, '
        'then the card stays.',
        (tester) async {
          await given(tester);
          final mouse = await mouseIn(tester);

          await restOnSends(tester, sendNotes, mouse: mouse);
          await mouse.moveTo(tester.getCenter(toSendCard));
          await tester.pump(HoverRest.leaveAfter);
          await letPageSettle(tester);

          expect(toSendCard, findsOneWidget);
        },
      );

      testWidgets(
        'when the pointer rests on Send notes, and n4 is edited to Only who opened it. on your phone, '
        'then its row reads that, once.',
        (tester) async {
          await given(tester);
          await restOnSends(tester, sendNotes);

          await backend.editPageNote(PagesPage.id, 'n4', 'Only who opened it.');
          await letPageSettle(tester);

          expect(toSendRows(tester), [
            (on: onN4, words: 'Only who opened it.'),
            _n4Rows.last,
            (on: 'P9 · A', words: _p9Asks),
          ]);
        },
      );

      testWidgets(
        'when the pointer rests on Send notes, and your reply in n4 is deleted on your phone, '
        'then its row goes, and the card says 2 notes to send.',
        (tester) async {
          await given(tester);
          await restOnSends(tester, sendNotes);

          await backend.deletePageNote(PagesPage.id, 'n5');
          await letPageSettle(tester);

          expect(toSendRows(tester), [
            _n4Rows.first,
            (on: 'P9 · A', words: _p9Asks),
          ]);
          expect(inToSend(find.text('2 notes to send')), findsOneWidget);
        },
      );

      testWidgets(
        'when Not yet. is begun in n4\'s box, and the pointer rests on Send notes, '
        "then the card lists the same three.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));

          await tester.enterText(boxIn(n4Card), 'Not yet.');
          await letPageSettle(tester);
          await restOnSends(tester, sendNotes);

          expect(toSendRows(tester), [
            ..._n4Rows,
            (on: 'P9 · A', words: _p9Asks),
          ]);
        },
      );

      testWidgets(
        'when the pointer rests on Send notes, and Send notes is clicked, '
        'then all three go, and the card that listed them with them.',
        (tester) async {
          await given(tester);
          await restOnSends(tester, sendNotes);
          final listed = toSendRows(tester).length;

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(
            (
              listed: listed,
              sent: backend.notesSent.length,
              waiting: stillWaiting(backend).length,
              cards: toSendCard.evaluate().length,
            ),
            (listed: 3, sent: 1, waiting: 0, cards: 0),
          );
        },
      );

      testWidgets(
        'when the pointer comes onto Send notes, which is clicked before the card opens, and stays there, '
        'then all three go, and no card opens.',
        (tester) async {
          await given(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(sendNotes));
          await tester.pump();
          await mouse.down(tester.getCenter(sendNotes));
          await mouse.up();
          await tester.pump();
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          expect(stillWaiting(backend), isEmpty);
          expect(toSendCard, findsNothing);
        },
      );

      testWidgets(
        "when n4's Edit is opened on Only who opened it., not kept yet, and the pointer rests on Send notes, "
        'then its row reads that, as it would go.',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          final mouse = await mouseIn(tester);
          await clickEdit(tester, mouse, PagesPage.n4.words!);
          await tester.enterText(editBox, 'Only who opened it.');
          await tester.pump();

          await restOnSends(tester, sendNotes, mouse: mouse);

          expect(toSendRows(tester), [
            (on: onN4, words: 'Only who opened it.'),
            _n4Rows.last,
            (on: 'P9 · A', words: _p9Asks),
          ]);
        },
      );

      testWidgets(
        "when n4's Edit is opened, its words are cleared, and the pointer rests on Send notes, "
        'then its row reads the words it has, which would go.',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          final mouse = await mouseIn(tester);
          await clickEdit(tester, mouse, PagesPage.n4.words!);
          await tester.enterText(editBox, '');
          await tester.pump();

          await restOnSends(tester, sendNotes, mouse: mouse);

          expect(toSendRows(tester), [
            ..._n4Rows,
            (on: 'P9 · A', words: _p9Asks),
          ]);
        },
      );

      testWidgets(
        "when the pointer rests on Send notes, and your reply's row is clicked, "
        "then n4's thread opens, and the card goes, with nothing sent.",
        (tester) async {
          await given(tester);
          await restOnSends(tester, sendNotes);

          await tester.tap(toSendRow(PagesPage.n4More.words!));
          await letPageSettle(tester);

          expect(threadWordsIn(PagesPage.n4More.words!), findsOneWidget);
          expect(toSendCard, findsNothing);
          expect(backend.notesSent, isEmpty);
        },
      );

      testWidgets(
        "when the pointer rests on Send notes, and P9's row is clicked, "
        'then P9 opens.',
        (tester) async {
          await given(tester);
          await restOnSends(tester, sendNotes);

          await tester.tap(toSendRow(_p9Asks));
          await letPageSettle(tester);

          expect(find.byType(DecisionFoot), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given your note n4 and a picture alone in it, n5, waiting on the decisions page, '
    'when the pointer rests on Send notes, '
    "then n5's row says Picture, with a picture's mark.",
    (tester) async {
      await startWithPage(
        tester,
        n5WaitingWithScreen(n5: n5OfScreen),
        webWith(),
      );
      await openPageIn(tester);

      await restOnSends(tester, sendNotes);

      expect(toSendRows(tester), [_n4Rows.first, (on: onN4, words: 'Picture')]);
      expect(marksOn(tester, 'Picture'), [Glyphs.image]);
    },
  );

  testWidgets(
    "Given your note n4 and n5, with a screenshot, waiting on the decisions page, n5's Edit open with the screenshot taken out, not kept yet, "
    'when the pointer rests on Send notes, '
    "then n5's row reads its words, with no picture's mark.",
    (tester) async {
      await startWithPage(
        tester,
        n5WaitingWithScreen(),
        webWith(),
        frame: FakeFrame(),
      );
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final mouse = await mouseIn(tester);
      await clickEdit(tester, mouse, n5Words);
      await tester.tap(
        find.descendant(
          of: find.byType(NoteEditBox),
          matching: find.bySemanticsLabel('Remove image 1'),
        ),
      );
      await tester.pump();

      await restOnSends(tester, sendNotes, mouse: mouse);

      expect(toSendRows(tester), [_n4Rows.first, (on: onN4, words: n5Words)]);
      expect(marksOn(tester, n5Words), isEmpty);
    },
  );

  testWidgets('Given twelve of your notes waiting on the decisions page, '
      'when the pointer rests on Send notes, '
      'then ten show, the rest a scroll away, over its foot.', (tester) async {
    await startWithPage(
      tester,
      PagesPage.backend(row: PagesPage.together, view: pageWithNotes(12)),
      webWith(),
    );
    await openPageIn(tester);

    await restOnSends(tester, sendNotes);

    expect(
      (
        all: toSendEach.evaluate().length,
        seen: toSendEach.hitTestable().evaluate().length,
      ),
      (all: 12, seen: 10),
    );
    expect(inToSend(find.text('Ctrl+Enter')).hitTestable(), findsOneWidget);
  });

  testWidgets(
    "Given your note on the picker's lines 42 to 43, then one on its line 20, and one on the review itself, waiting on a review, "
    'when the pointer rests on Send notes, '
    'then the card lists the three, those on lines in the order of the code.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.foldedNote,
            ReviewPage.itselfNote,
          ]),
        ),
      );
      await openReviewExpanded(tester);

      await restOnSends(tester, reviewSendNotes);

      final rows = toSendRows(tester);
      expect(rows, hasLength(3));
      expect(rows.where((row) => row.on.contains('picker.dart')), [
        (on: 'On “picker.dart 20”', words: ReviewPage.foldedNote.words!),
        (on: 'On “picker.dart 42–43”', words: ReviewPage.note.words!),
      ]);
      expect(
        rows,
        contains((on: 'On “the review”', words: ReviewPage.itselfNote.words!)),
      );
    },
  );

  testWidgets(
    "Given your note on the picker's line 20 waiting on a PR's review, and tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, "
    'when the pointer rests on Send notes, '
    'then the card lists your note alone, as its count says.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [ReviewPage.foldedNote, _resolveBegan, _resolved],
        ),
      );
      await openReviewExpanded(tester);

      await restOnSends(tester, reviewSendNotes);

      expect(toSendRows(tester), [
        (on: 'On “picker.dart 20”', words: ReviewPage.foldedNote.words!),
      ]);
      expect(
        find.descendant(of: reviewSendNotes, matching: find.text('1')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given a draft you asked for with no words in tvaldez's thread waiting on a PR's review, "
    'when the pointer rests on Send notes, '
    'then its row says You asked for a draft.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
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
          ],
        ),
      );
      await openReviewExpanded(tester);

      await restOnSends(tester, reviewSendNotes);

      expect(toSendRows(tester), [
        (on: 'On “picker.dart 42–43”', words: 'You asked for a draft'),
      ]);
    },
  );

  testWidgets(
    "Given PR #5602's review no agent holds, its notes going at once, your note on its lines and a GitHub thread resolved with no words of yours, "
    'when the pointer rests on Ask an agent, '
    'then a card lists the note it hands over, as its count says.',
    (tester) async {
      final backend = HarborAsk.backend(
        thread: [HarborAsk.note, _resolveBegan, _resolved],
        review: HarborAsk.reviewWithNoThreads,
      )..agentPages = [HarborAsk.row.copyWith(notes: PageNotes.atOnce)];
      await startWithReview(tester, backend);
      await openPageIn(tester, id: HarborAsk.page);

      await restOnSends(tester, _ask);

      expect(toSendRows(tester), [
        (on: 'On “picker.dart 42–43”', words: HarborAsk.note.words!),
      ]);
      expect(
        find.descendant(of: _ask, matching: find.text('1')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given PR #5602's review, your note on its lines sent to an agent that ended before it was given it, and no agent holding the review, "
    'when the pointer rests on Ask an agent, '
    'then a card lists the note, which it hands over.',
    (tester) async {
      final backend = HarborAsk.backend(
        thread: [HarborAsk.note],
        review: HarborAsk.reviewWithNoThreads,
      )..agentPages = [HarborAsk.row.copyWith(sentUpTo: 1)];
      await startWithReview(tester, backend);
      await openPageIn(tester, id: HarborAsk.page);

      await restOnSends(tester, _ask);

      expect(toSendRows(tester), [
        (on: 'On “picker.dart 42–43”', words: HarborAsk.note.words!),
      ]);
    },
  );

  group(
    "Given PR #5602's review no agent holds, your note on its lines waiting,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborAsk.backend(
          thread: [HarborAsk.note],
          review: HarborAsk.reviewWithNoThreads,
        )..agentPages = [HarborAsk.row],
      );

      Future<void> given(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openPageIn(tester, id: HarborAsk.page);
      }

      testWidgets('when the pointer rests on Ask an agent, '
          'then a card lists the note it hands over.', (tester) async {
        await given(tester);

        await restOnSends(tester, _ask);

        expect(toSendRows(tester), [
          (on: 'On “picker.dart 42–43”', words: HarborAsk.note.words!),
        ]);
      });

      testWidgets(
        'when the pointer rests on Ask an agent, and it is clicked, '
        'then its sheet opens in the place of the card that listed the note.',
        (tester) async {
          await given(tester);
          await restOnSends(tester, _ask);

          final listed = toSendRows(tester).length;

          await tester.tap(_ask);
          await letPageSettle(tester);

          expect(
            (
              listed: listed,
              sheets: askSheet.evaluate().length,
              cards: toSendCard.evaluate().length,
            ),
            (listed: 1, sheets: 1, cards: 0),
          );
        },
      );
    },
  );

  testWidgets("Given PR #5602's review no agent holds, no note of yours on it, "
      'when the pointer rests on Ask an agent, '
      'then no card opens.', (tester) async {
    final backend = HarborAsk.backend(review: HarborAsk.reviewWithNoThreads)
      ..agentPages = [HarborAsk.row];
    await startWithReview(tester, backend);
    await openPageIn(tester, id: HarborAsk.page);

    await restOnSends(
      tester,
      find.descendant(of: theReview, matching: find.byType(AskAgentButton)),
    );

    expect(toSendCard, findsNothing);
  });
}
