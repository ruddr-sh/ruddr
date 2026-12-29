import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show NewThreadBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PanelKind;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageRect;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/files_fixtures.dart' as files show newNoteCard, openInTree;
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show inState;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'answer_lost_test.dart' show openS25;
import 'composer_test.dart' show written;
import 'new_chat_draft_test.dart' show reopenDraft;
import 'feedback_test.dart'
    show inAnswerSheet, openChatOn, openSendFeedback, searchOnOpus;
import 'files_test.dart' show showKestrelFiles, socketPathRows;
import 'not_sent_in_every_box_test.dart'
    show nameTheSession, newThreadFields, openNoteOnLine4, replyFields;
import 'page_answers_test.dart' show actionOf, editBox;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show wordsIn;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'quick_note_test.dart'
    show noteBox, openNoteDialog, startWith, titleField, writeNote;
import 'reply_card_test.dart' show replyInThreadFrom;
import 'review_notes_test.dart' show ctrlClick, line42;

// What you've begun writing stays, wherever you write it, as you quit Ruddr
// in the same second and open it again (A533; chat.md, *Your draft follows
// you*): one scenario for each place, on the desktop, whose window closes,
// and on the phone, where Android ends it.

/// [web]'s page tells where its rule stands, which the window follows for the
/// note begun on it.
void ruleStands(FakePageWeb web) => web.shown.tell(
  PageRect(rect: ruleClicked().rect, viewport: web.shown.sizes.last),
);

/// The fields of a file's new note: its title's, then its words'.
Finder get newFileNoteFields =>
    find.descendant(of: files.newNoteCard, matching: find.byType(EditableText));

/// The titles and the words of the new thread's box at the Threads' foot.
List<String> newThreadHolds(WidgetTester tester) => [
  for (final field in tester.widgetList<EditableText>(newThreadFields))
    field.controller.text,
];

void main() {
  readsSemantics();

  group(
    'Given P8 in the side panel, "Which screen is primary?" just typed in its box,',
    () {
      late FakeBackend backend;
      late Device desktop;

      setUp(() {
        backend = DecisionsPage.backend();
        desktop = Device();
      });

      testWidgets('when you quit Ruddr and open P8 again, '
          'then its box holds the words.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          overrides: desktop.start,
        );
        await type(tester, decisionWords, 'Which screen is primary?');

        await closeRuddr(tester);
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          overrides: desktop.start,
        );

        expect(heldIn(tester, decisionWords), 'Which screen is primary?');
      });
    },
  );

  testWidgets(
    'Given P8 on the phone, "Which screen is primary?" just typed in its box, '
    'when Android ends Ruddr and you open P8 again, '
    'then its box holds the words.',
    (tester) async {
      final backend = DecisionsPage.backend();
      final phone = Device();
      await showPhoneDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        overrides: phone.start,
      );
      await type(tester, decisionField, 'Which screen is primary?');

      await androidEndsRuddr(tester);
      await showPhoneDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        overrides: phone.start,
      );

      expect(heldIn(tester, decisionField), 'Which screen is primary?');
    },
  );

  testWidgets(
    "Given A context with no window's thread, \"Check the tests.\" just typed in its card's box, "
    'when you quit Ruddr and open its card again, '
    'then its box holds the words.',
    (tester) async {
      final backend = Threaded.backend();
      final desktop = Device();
      await startThreaded(tester, backend, overrides: desktop.start);
      await openContextCard(tester);
      await type(tester, contextBoxField, 'Check the tests.');

      await closeRuddr(tester);
      await startThreaded(tester, backend, overrides: desktop.start);
      await openContextCard(tester);

      expect(heldIn(tester, contextBoxField), 'Check the tests.');
    },
  );

  group(
    "Given Design pages' Threads, a new thread titled Round 5 with \"What waits for round 5?\" just typed in its box,",
    () {
      late FakeBackend backend;
      late Device desktop;

      setUp(() {
        backend = Threaded.backend();
        desktop = Device();
      });

      Future<void> typeIt(WidgetTester tester) async {
        await showThreads(tester, backend, overrides: desktop.start);
        await type(tester, newThreadFields.first, 'Round 5');
        await type(tester, newThreadFields.last, 'What waits for round 5?');
      }

      testWidgets('when you quit Ruddr and open its Threads again, '
          'then the box holds the title and the words.', (tester) async {
        await typeIt(tester);

        await closeRuddr(tester);
        await showThreads(tester, backend, overrides: desktop.start);

        expect(newThreadHolds(tester), ['Round 5', 'What waits for round 5?']);
      });

      testWidgets('when you open Search and come back to its Threads, '
          'then the box holds the title and the words.', (tester) async {
        await typeIt(tester);

        await showChat(tester, ChatState.search.id);
        await showChat(tester, Threaded.chat.id);
        if (find.byType(NewThreadBox).evaluate().isEmpty) {
          await goThrough(tester, PanelKind.threads);
        }
        await settle(tester);

        expect(newThreadHolds(tester), ['Round 5', 'What waits for round 5?']);
      });

      testWidgets('when you close the panel and open its Threads again, '
          'then the box holds the title and the words.', (tester) async {
        await typeIt(tester);

        await closeSidePanel(tester);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(newThreadHolds(tester), ['Round 5', 'What waits for round 5?']);
      });
    },
  );

  testWidgets(
    "Given Reply in thread's card open from your ask in Design pages, its title just changed to Belts, its box empty, "
    'when you quit Ruddr and open its Threads again, '
    'then its card stands under New, titled Belts.',
    (tester) async {
      final backend = Threaded.backend();
      final desktop = Device();
      await startThreaded(tester, backend, overrides: desktop.start);
      await replyInThreadFrom(tester, Threaded.askThreads.text);
      await type(tester, replyFields.first, 'Belts');

      await closeRuddr(tester);
      await showThreads(tester, backend, overrides: desktop.start);

      expect(heldIn(tester, replyFields.first), 'Belts');
    },
  );

  testWidgets(
    "Given Reply in thread's card open from your ask in Design pages, \"Which come first?\" just typed in its box, "
    'when you quit Ruddr and open its Threads again, '
    'then its card stands under New, its box holding the words.',
    (tester) async {
      final backend = Threaded.backend();
      final desktop = Device();
      await startThreaded(tester, backend, overrides: desktop.start);
      await replyInThreadFrom(tester, Threaded.askThreads.text);
      await type(tester, replyFields.last, 'Which come first?');

      await closeRuddr(tester);
      await showThreads(tester, backend, overrides: desktop.start);

      expect(heldIn(tester, replyFields.last), 'Which come first?');
    },
  );

  testWidgets(
    'Given a new note on the rule of Design pages\' page, "Too hard for real projects?" just typed in its box, '
    'when you quit Ruddr and open the page again, '
    'then its card is open on the rule, its box holding the words.',
    (tester) async {
      final backend = PagesPage.backend();
      final desktop = Device();
      final web = FakePageWeb();
      await startWithPage(tester, backend, web, overrides: desktop.start);
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      await type(tester, pageWords, 'Too hard for real projects?');

      await closeRuddr(tester);
      final again = FakePageWeb();
      await startWithPage(tester, backend, again, overrides: desktop.start);
      await openPageIn(tester);
      ruleStands(again);
      await letPageSettle(tester);

      expect(
        (heldIn(tester, pageWords), again.shown.layers.last.ring?.path),
        ('Too hard for real projects?', PagesPage.rulePath),
      );
    },
  );

  testWidgets(
    "Given a new note on a review's line 42, \"Why return here?\" just typed in its box, "
    'when you quit Ruddr and open the review again, '
    'then its box is open there, holding the words.',
    (tester) async {
      final backend = ReviewPage.backend();
      final desktop = Device();
      await startWithReview(tester, backend, overrides: desktop.start);
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await type(
        tester,
        inReview(find.byType(EditableText)),
        'Why return here?',
      );

      await closeRuddr(tester);
      await startWithReview(tester, backend, overrides: desktop.start);
      await openReviewExpanded(tester);
      await letPageSettle(tester);

      expect(
        heldIn(tester, inReview(find.byType(EditableText))),
        'Why return here?',
      );
    },
  );

  testWidgets('Given a new chat, "Sort the crates." just typed in its box, '
      'when you quit Ruddr and open its Draft row, '
      'then its box holds the words.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    final desktop = Device();
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      overrides: desktop.start,
    );
    await tapPlus(tester);
    await type(tester, composerField, 'Sort the crates.');

    await closeRuddr(tester);
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      overrides: desktop.start,
    );
    await settle(tester);
    await reopenDraft(tester, 'Sort the crates.');

    expect(written(tester), 'Sort the crates.');
  });

  testWidgets(
    "Given a new note on line 4 of kestrel's socket_path.dart, titled The name, \"Name the session here too.\" just typed in its box, "
    'when you quit Ruddr and open the file again, '
    'then its card is open, holding the title and the words.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      await openNoteOnLine4(tester, backend);
      await type(tester, newFileNoteFields.first, 'The name');
      await type(tester, newFileNoteFields.last, nameTheSession);

      await closeRuddr(tester);
      await showKestrelFiles(tester, backend);
      await files.openInTree(tester, socketPathRows);
      await settle(tester);

      expect(
        (
          heldIn(tester, newFileNoteFields.first),
          heldIn(tester, newFileNoteFields.last),
        ),
        ('The name', nameTheSession),
      );
    },
  );

  testWidgets(
    "Given your note n4 on Design pages' page waiting for Send notes, its Edit clicked and \"Only who opened it.\" just typed, "
    'when you quit Ruddr and open the page again, '
    'then its box is open in its place, holding the words.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Waiting,
      );
      Future<void> openN4() async {
        await startWithPage(tester, backend, webWith(), frame: FakeFrame());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      }

      await openN4();
      final words = wordsIn(PagesPage.n4.words!);
      await tester.ensureVisible(words);
      await settle(tester);
      await restOn(tester, words);
      await tester.tap(actionOf(words, 'Edit'));
      await letPageSettle(tester);
      await type(tester, editBox, 'Only who opened it.');

      await closeRuddr(tester);
      await openN4();
      await letPageSettle(tester);

      expect(heldIn(tester, editBox), 'Only who opened it.');
    },
  );

  testWidgets(
    "Given Round 2's state open, its S25 unfolded, \"Why not first?\" just typed in its box, "
    'when you quit Ruddr and unfold S25 again, '
    'then its box holds the words.',
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chatsAtRest),
      );
      await openS25(tester, backend, overrides: const []);
      await type(tester, inState(find.byType(EditableText)), 'Why not first?');

      await closeRuddr(tester);
      await openS25(tester, backend, overrides: const []);

      expect(
        heldIn(tester, inState(find.byType(EditableText))),
        'Why not first?',
      );
    },
  );

  testWidgets(
    "Given Ask an agent's sheet open on the row of harbor's PR #5602, \"Read the parser alone.\" just typed in place of its ask, "
    'when you quit Ruddr and open the sheet again, '
    'then its box holds the words.',
    (tester) async {
      final backend = HarborAsk.backend();
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);
      await type(
        tester,
        inAskSheet(find.byType(EditableText)),
        'Read the parser alone.',
      );

      await closeRuddr(tester);
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);

      expect(
        heldIn(tester, inAskSheet(find.byType(EditableText))),
        'Read the parser alone.',
      );
    },
  );

  testWidgets(
    'Given the note dialog open over Retry fix, a note titled Crates with "Sort them by dock." just typed in it, '
    'when you quit Ruddr and open the dialog again, '
    'then it holds the title and the words.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
      );
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);
      await writeNote(tester, 'Sort them by dock.', title: 'Crates');

      await closeRuddr(tester);
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);

      expect(
        (heldIn(tester, titleField), heldIn(tester, noteBox)),
        ('Crates', 'Sort them by dock.'),
      );
    },
  );

  testWidgets(
    'Given Send feedback open on an answer of Search, "It named the wrong file." just typed under it, '
    'when you quit Ruddr and open Send feedback again, '
    "then What's wrong with it? holds the words.",
    (tester) async {
      final backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await openChatOn(tester, backend, searchOnOpus);
      await openSendFeedback(tester);
      await type(
        tester,
        inAnswerSheet(find.byType(EditableText)).last,
        'It named the wrong file.',
      );

      await closeRuddr(tester);
      await openChatOn(tester, backend, searchOnOpus);
      await openSendFeedback(tester);

      expect(
        heldIn(tester, inAnswerSheet(find.byType(EditableText)).last),
        'It named the wrong file.',
      );
    },
  );

  testWidgets(
    "Given Design pages' page on the phone, \"Too hard for real projects?\" just typed in a new note on its rule, "
    'when Android ends Ruddr and you open the page again, '
    'then the sheet is up on the new note, its box holding the words.',
    (tester) async {
      final backend = PagesPage.backend();
      final phone = Device();
      final web = FakePageWeb();
      await startPhoneWithPage(tester, backend, web, overrides: phone.start);
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      await type(tester, pageWords, 'Too hard for real projects?');

      await androidEndsRuddr(tester);
      final again = FakePageWeb();
      await startPhoneWithPage(tester, backend, again, overrides: phone.start);
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);
      ruleStands(again);
      await letPageSettle(tester);

      expect(heldIn(tester, pageWords), 'Too hard for real projects?');
    },
  );

  testWidgets(
    'Given a new chat on the phone, "Sort the crates." just typed in its box, '
    'when Android ends Ruddr and you open it again, '
    'then Home has its Draft row.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final phone = Device();
      await showHome(tester, backend, overrides: phone.start);
      await tapPlus(tester);
      await type(tester, composerField, 'Sort the crates.');

      await androidEndsRuddr(tester);
      await showHome(tester, backend, overrides: phone.start);
      await settle(tester);

      expect(find.text('Draft: Sort the crates.'), findsOne);
    },
  );
}
