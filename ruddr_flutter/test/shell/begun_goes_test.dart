import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/files_fixtures.dart' as files show newNoteBox;
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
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
import 'not_sent_in_every_box_test.dart'
    show
        composeOnTheRule,
        nameTheSession,
        newThreadFields,
        openNoteOnLine4,
        replyFields,
        sendAgain;
import 'page_pane_test.dart' show pageWords;
import 'quick_note_test.dart'
    show keepNote, openNoteDialog, startWith, writeNote;
import 'reply_card_test.dart' show replyInThreadFrom;
import 'review_notes_test.dart' show ctrlClick, line42;

// What you've begun writing goes with what you send: once the server takes
// it, none of your devices has it in that box (A533; S748).

/// Types [words] in [field], lets them reach the server, and says how many
/// boxes it keeps them in.
Future<int> begin(
  WidgetTester tester,
  FakeBackend backend,
  Finder field,
  String words,
) async {
  await type(tester, field, words);
  await tester.pump(draftPause);
  await deliver(tester);
  return backend.boxDrafts.held.length;
}

/// Sends from the box with the cursor, and lets every write after it go.
Future<void> sendIt(WidgetTester tester) async {
  await sendAgain(tester);
  await tester.pump(draftPause);
  await deliver(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given "Which screen is primary?" begun in P8\'s box, '
      'when you send it, '
      'then the server keeps no draft.', (tester) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id);
    final kept = await begin(
      tester,
      backend,
      decisionWords,
      'Which screen is primary?',
    );

    await sendIt(tester);

    expect((kept, backend.boxDrafts.held.length), (1, 0));
  });

  testWidgets(
    "Given \"Check the tests.\" begun in A context with no window's thread, "
    'when you send it, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await openContextCard(tester);
      final kept = await begin(
        tester,
        backend,
        contextBoxField,
        'Check the tests.',
      );

      await sendIt(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets("Given \"Which come first?\" begun in Reply in thread's card, "
      'when you send it, '
      'then the server keeps no draft.', (tester) async {
    final backend = Threaded.backend();
    await startThreaded(tester, backend);
    await replyInThreadFrom(tester, Threaded.askThreads.text);
    final kept = await begin(
      tester,
      backend,
      replyFields.last,
      'Which come first?',
    );

    await sendIt(tester);

    expect((kept, backend.boxDrafts.held.length), (1, 0));
  });

  testWidgets(
    "Given a new thread titled Round 5 begun at the foot of Design pages' Threads, "
    'when you send it, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = Threaded.backend();
      await showThreads(tester, backend);
      await type(tester, newThreadFields.first, 'Round 5');
      final kept = await begin(
        tester,
        backend,
        newThreadFields.last,
        'What waits for round 5?',
      );

      await sendIt(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets(
    "Given \"Too hard for real projects?\" begun in a new note on Design pages' page, "
    'when you send it, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = PagesPage.backend();
      await composeOnTheRule(tester, backend);
      final kept = await begin(
        tester,
        backend,
        pageWords,
        'Too hard for real projects?',
      );

      await sendIt(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets(
    "Given \"Keep the App tab as it is\" begun in your answered note's thread on Design pages' page, "
    'when you send it, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p9],
      );
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester, shows: const PageNoteShows('n1'));
      final kept = await begin(
        tester,
        backend,
        pageWords,
        'Keep the App tab as it is',
      );

      await sendIt(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets(
    "Given \"Why return here?\" begun in a new note on a review's line 42, "
    'when you send it, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      final kept = await begin(
        tester,
        backend,
        inReview(find.byType(EditableText)),
        'Why return here?',
      );

      await sendIt(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets("Given a note begun on line 4 of kestrel's socket_path.dart, "
      'when you send it, '
      'then the server keeps no draft.', (tester) async {
    final backend = CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    );
    await openNoteOnLine4(tester, backend);
    final kept = await begin(tester, backend, files.newNoteBox, nameTheSession);

    await sendIt(tester);

    expect((kept, backend.boxDrafts.held.length), (1, 0));
  });

  testWidgets("Given \"Why not first?\" begun in the box of Round 2's S25, "
      'when you send it, '
      'then the server keeps no draft.', (tester) async {
    final backend = QuietPage.backend(
      chats: QuietPage.alone(QuietPage.chatsAtRest),
    );
    await openS25(tester, backend, overrides: const []);
    final kept = await begin(
      tester,
      backend,
      inState(find.byType(EditableText)),
      'Why not first?',
    );

    await sendIt(tester);

    expect((kept, backend.boxDrafts.held.length), (1, 0));
  });

  testWidgets(
    "Given \"Read the parser alone.\" begun in Ask an agent's sheet on harbor's PR #5602, "
    'when you give it to Docs pass, '
    'then the server keeps no draft.',
    (tester) async {
      final backend = HarborAsk.backend();
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);
      final kept = await begin(
        tester,
        backend,
        inAskSheet(find.byType(EditableText)),
        'Read the parser alone.',
      );

      await clickInSheet(tester, 'Docs pass');
      await tester.pump(draftPause);
      await deliver(tester);

      expect((kept, backend.boxDrafts.held.length), (1, 0));
    },
  );

  testWidgets('Given a note begun in the note dialog, '
      'when you keep it, '
      'then the server keeps no draft.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      projects: Projects.all,
    );
    await startWith(tester, backend, chat: ChatState.retryFix.id);
    await openNoteDialog(tester);
    await writeNote(tester, 'Sort them by dock.');
    await tester.pump(draftPause);
    await deliver(tester);
    final kept = backend.boxDrafts.held.length;

    await keepNote(tester);
    await tester.pump(draftPause);
    await deliver(tester);

    expect((kept, backend.boxDrafts.held.length), (1, 0));
  });
}
