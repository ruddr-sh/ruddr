import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart'
    show YourImage, YourMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueBox;

import '../support/app.dart' show FakeFrame, ctrlEnter, deliver, pumpApp;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/files_fixtures.dart'
    as files
    show newNoteBox, newNoteCard, openInTree;
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart' show ChatState;
import '../support/issue_threads.dart';
import '../support/motion.dart' show settle;
import '../support/not_sent.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show inIssue, startOnHarbor;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show inState, letMotionEnd;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'answer_lost_test.dart'
    show askAboutIt, editWaitingTo, loseNextAnswer, openS25, sendNoteOnLine42;
import 'composer_test.dart' as chat show field, showChat;
import 'decision_field_test.dart' show takenBy;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles, socketPathRows;
import 'page_answers_test.dart' show drawnWords, editBox;
import 'page_margin_test.dart' show newNoteCard, webWith;
import 'page_notes_test.dart' show wordsIn;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked, sendNote;
import 'reply_card_test.dart' show replyInThreadFrom;
import 'review_notes_test.dart' show newNote;

// When your words don't go, the box says why, wherever it stands (A499;
// docs/probes/one-view-map.md, row 1): one scenario for every box that
// sends what you write. The server refuses it: the box holds your words
// again and says why, in the server's words. The server can't be reached:
// the box says the server didn't take them, or, in a chat and its threads,
// your message stays on its way where it stands. Sent again, it goes once,
// and the box says nothing.
//
// The five boxes that send nothing themselves aren't here: a review's
// summary, which Post review sends from its sheet (post_review_test.dart),
// a project's notes and the quick note, which are kept as you write, and
// the two of Send feedback, whose Send it says why itself
// (feedback_test.dart).

/// Why each server here refuses.
const archived = 'the chat is archived';

/// What a box says once the server took nothing of what it sent, out of
/// reach.
const notTaken = "Not sent · It didn't reach your PC. Send it again.";

/// What the connection drops with.
const dropped = SocketException('Connection reset');

/// A server that fails each message sent to a chat with [failure], while
/// it has one.
class FailsMessages extends FakeBackend {
  FailsMessages({super.chats, super.machine});

  Object? failure;

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    if (failure case final failure?) throw failure;
    return super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
  }
}

/// Writes [words] in [field] and presses Ctrl+Enter, and waits out what
/// that moves.
Future<void> sendFrom(WidgetTester tester, Finder field, String words) async {
  await tester.enterText(field, words);
  await tester.pump();
  await sendAgain(tester);
}

/// Presses Ctrl+Enter in the box with the cursor, and waits out what that
/// moves.
Future<void> sendAgain(WidgetTester tester) async {
  await ctrlEnter(tester);
  await deliver(tester);
  await letPageSettle(tester);
}

/// How often [words] stand as yours in the threads of Design pages the
/// server holds, by each thread's topic.
List<(String topic, int times)> threadsSaying(
  FakeBackend backend,
  String words,
) => [
  for (final thread in backend.threadsOf(Threaded.chat.id))
    if (backend
            .threadItemsOf(thread.id)
            .whereType<YourMessage>()
            .where((each) => each.text == words)
        case final said when said.isNotEmpty)
      (thread.topic, said.length),
];

/// The fields of the new thread's box at the Threads' foot, and of Reply
/// in thread's card: the title's, then the words'.
Finder get newThreadFields =>
    find.descendant(of: newThreadBox, matching: find.byType(EditableText));
Finder get replyFields =>
    find.descendant(of: replyCard, matching: find.byType(EditableText));

/// What a note on a file, on kestrel's socket_path.dart line 4, says.
const nameTheSession = 'Name the session here too.';

/// Opens a new note on line 4 of kestrel's socket_path.dart.
Future<void> openNoteOnLine4(WidgetTester tester, FakeBackend backend) async {
  await showKestrelFiles(tester, backend);
  await files.openInTree(tester, socketPathRows);
  await ctrlClickLine(
    tester,
    'String hcSocketPath(Map<String, String> environment) {',
  );
}

/// What Ask an agent's box starts from for PR #5602.
const askOf5602 =
    'Review #5602: read its change, then leave your notes on its lines.';

/// The threads on files' lines the server holds, by their topics.
List<String> fileThreads(FakeBackend backend) => [
  for (final thread in backend.threadsOf(CodeWork.designPages.id))
    if (thread.lines != null) thread.topic,
];

/// Starts on Design pages' page v1, and clicks its rule to note it.
Future<void> composeOnTheRule(WidgetTester tester, FakeBackend backend) async {
  final web = FakePageWeb();
  await startWithPage(tester, backend, web);
  await openPageIn(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
}

/// What the notes and writes the server took on pages say.
List<String?> notesTaken(FakeBackend backend) => [
  for (final (_, PageEntry(:words)) in backend.pageNotes) words,
];

void main() {
  readsSemantics();

  group(
    'Given Search open, and its server refusing what you send as the chat is archived,',
    () {
      late FailsMessages backend;

      setUp(() {
        backend = FailsMessages(chats: ChatState.atRest);
        backend.failure = const Refused(archived);
      });

      testWidgets('when "B it is." is sent, '
          'then its composer holds it again and says why.', (tester) async {
        await pumpApp(tester, backend: backend);
        await chat.showChat(tester, ChatState.search.id);

        await sendFrom(tester, chat.field, 'B it is.');

        expect(boxSays(tester, chat.field), [
          'B it is.',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "B it is." is sent, and again once the server takes it, '
        'then it went once, and its composer says nothing.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await chat.showChat(tester, ChatState.search.id);
          await sendFrom(tester, chat.field, 'B it is.');

          backend.failure = null;
          await sendAgain(tester);

          expect(
            [backend.sent, boxSays(tester, chat.field)],
            [
              [(ChatState.search.id, 'B it is.')],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open, and its server out of reach, '
    'when "B it is." is sent, '
    'then it stays on its way in the chat, its composer empty and saying nothing.',
    (tester) async {
      final backend = FailsMessages(chats: ChatState.atRest);
      backend.failure = dropped;
      await pumpApp(tester, backend: backend);
      await chat.showChat(tester, ChatState.search.id);

      await sendFrom(tester, chat.field, 'B it is.');
      tester.takeException();

      expect(
        [
          find.text('B it is.', findRichText: true).evaluate().length,
          boxSays(tester, chat.field),
        ],
        [
          1,
          [''],
        ],
      );
    },
  );

  group(
    "Given A context with no window's thread open in its card, and its server refusing what you send as the chat is archived,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.threadRefusal = archived;
      });

      testWidgets('when "Check the tests." is sent, '
          'then its box holds it again and says why.', (tester) async {
        await startThreaded(tester, backend);
        await openContextCard(tester);

        await sendFrom(tester, contextBoxField, 'Check the tests.');

        expect(boxSays(tester, contextBoxField), [
          'Check the tests.',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Check the tests." is sent, and again once the server takes it, '
        'then it went once, and its box says nothing.',
        (tester) async {
          await startThreaded(tester, backend);
          await openContextCard(tester);
          await sendFrom(tester, contextBoxField, 'Check the tests.');

          backend.threadRefusal = null;
          await sendAgain(tester);

          expect(
            [
              threadsSaying(backend, 'Check the tests.'),
              boxSays(tester, contextBoxField),
            ],
            [
              [(Threaded.context.topic, 1)],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given A context with no window's thread open in its card, and its server out of reach, "
    'when "Check the tests." is sent, '
    'then it stays on its way in the thread, its box empty and saying nothing.',
    (tester) async {
      final backend = Threaded.backend();
      backend.threadsAfter = Future<void>.error(dropped)..ignore();
      await startThreaded(tester, backend);
      await openContextCard(tester);

      await sendFrom(tester, contextBoxField, 'Check the tests.');
      tester.takeException();

      expect(
        [
          find
              .descendant(
                of: cardOf(Threaded.context),
                matching: find.text('Check the tests.', findRichText: true),
              )
              .evaluate()
              .length,
          boxSays(tester, contextBoxField),
        ],
        [
          1,
          [''],
        ],
      );
    },
  );

  group(
    "Given Reply in thread's card open from your ask in Design pages, and its server refusing what you send as the chat is archived,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.threadRefusal = archived;
      });

      testWidgets('when "Which come first?" is sent, '
          'then its box holds it again and says why.', (tester) async {
        await startThreaded(tester, backend);
        await replyInThreadFrom(tester, Threaded.askThreads.text);

        await sendFrom(tester, replyFields.last, 'Which come first?');

        expect(boxSays(tester, replyFields.last), [
          'Which come first?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Which come first?" is sent, and again once the server takes it, '
        'then it went once, its card gone.',
        (tester) async {
          await startThreaded(tester, backend);
          await replyInThreadFrom(tester, Threaded.askThreads.text);
          await sendFrom(tester, replyFields.last, 'Which come first?');

          backend.threadRefusal = null;
          await sendAgain(tester);

          expect(
            [
              threadsSaying(backend, 'Which come first?').length,
              replyCard.evaluate().length,
            ],
            [1, 0],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Reply in thread's card open from your ask in Design pages, and its server out of reach, "
    'when "Which come first?" is sent, '
    'then it stays on its way in its new thread, the card gone.',
    (tester) async {
      final backend = Threaded.backend();
      backend.threadsAfter = Future<void>.error(dropped)..ignore();
      await startThreaded(tester, backend);
      await replyInThreadFrom(tester, Threaded.askThreads.text);

      await sendFrom(tester, replyFields.last, 'Which come first?');
      tester.takeException();

      expect(
        [
          replyCard.evaluate().length,
          find
              .descendant(
                of: find.byType(ThreadCard),
                matching: find.text('Which come first?', findRichText: true),
              )
              .evaluate()
              .length,
        ],
        [0, 1],
      );
    },
  );

  group(
    "Given the new thread's box at the foot of Design pages' Threads, and its server refusing what you send as the chat is archived,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.threadRefusal = archived;
      });

      testWidgets('when "What waits for round 5?" is sent, '
          'then the box holds it again and says why.', (tester) async {
        await showThreads(tester, backend);

        await sendFrom(tester, newThreadFields.last, 'What waits for round 5?');

        expect(boxSays(tester, newThreadFields.last), [
          'What waits for round 5?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "What waits for round 5?" is sent, and again once the server takes it, '
        'then it went once, and the box says nothing.',
        (tester) async {
          await showThreads(tester, backend);
          await sendFrom(
            tester,
            newThreadFields.last,
            'What waits for round 5?',
          );

          backend.threadRefusal = null;
          await sendAgain(tester);

          expect(
            [
              threadsSaying(backend, 'What waits for round 5?').length,
              boxSays(tester, newThreadFields.last),
            ],
            [
              1,
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the new thread's box at the foot of Design pages' Threads, and its server out of reach, "
    'when "What waits for round 5?" is sent, '
    'then it stays on its way in its new thread, the box empty and saying nothing.',
    (tester) async {
      final backend = Threaded.backend();
      backend.threadsAfter = Future<void>.error(dropped)..ignore();
      await showThreads(tester, backend);

      await sendFrom(tester, newThreadFields.last, 'What waits for round 5?');
      tester.takeException();

      expect(
        [
          find
              .descendant(
                of: find.byType(ThreadCard),
                matching: find.text(
                  'What waits for round 5?',
                  findRichText: true,
                ),
              )
              .evaluate()
              .length,
          boxSays(tester, newThreadFields.last),
        ],
        [
          1,
          [''],
        ],
      );
    },
  );

  group(
    "Given a new note open on line 4 of kestrel's socket_path.dart in Files, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        );
        backend.threadRefusal = archived;
      });

      testWidgets('when a note is sent, '
          'then its box holds it again and says why.', (tester) async {
        await openNoteOnLine4(tester, backend);

        await sendFrom(tester, files.newNoteBox, nameTheSession);

        expect(boxSays(tester, files.newNoteBox), [
          nameTheSession,
          'Not sent · $archived',
        ]);
      });

      testWidgets('when a note is sent, and again once the server takes it, '
          'then it went once, its card closed.', (tester) async {
        await openNoteOnLine4(tester, backend);
        await sendFrom(tester, files.newNoteBox, nameTheSession);

        backend.threadRefusal = null;
        await sendAgain(tester);

        expect(
          [fileThreads(backend), files.newNoteCard.evaluate().length],
          [
            [nameTheSession],
            0,
          ],
        );
      });
    },
  );

  testWidgets(
    "Given a new note open on line 4 of kestrel's socket_path.dart in Files, and its server out of reach, "
    'when a note is sent, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      loseNextAnswer(backend);
      await openNoteOnLine4(tester, backend);

      await sendFrom(tester, files.newNoteBox, nameTheSession);
      tester.takeException();

      expect(boxSays(tester, files.newNoteBox), [nameTheSession, notTaken]);
    },
  );

  group(
    "Given a new note open on the rule of Design pages' page, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend();
        backend.pageRefusals[PagesPage.id] = archived;
      });

      testWidgets('when "Too hard for real projects?" is sent, '
          'then its box holds it again and says why.', (tester) async {
        await composeOnTheRule(tester, backend);

        await sendNote(tester, 'Too hard for real projects?');

        expect(boxSays(tester, pageWords), [
          'Too hard for real projects?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Too hard for real projects?" is sent, and again once the server takes it, '
        'then it went once, its card closed.',
        (tester) async {
          await composeOnTheRule(tester, backend);
          await sendNote(tester, 'Too hard for real projects?');

          backend.pageRefusals.clear();
          await tester.tap(pageSend);
          await letPageSettle(tester);

          expect(
            [notesTaken(backend), newNoteCard.evaluate().length],
            [
              ['Too hard for real projects?'],
              0,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a new note open on the rule of Design pages' page, and its server out of reach, "
    'when "Too hard for real projects?" is sent, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = PagesPage.backend();
      loseNextAnswer(backend);
      await composeOnTheRule(tester, backend);

      await sendNote(tester, 'Too hard for real projects?');
      tester.takeException();

      expect(boxSays(tester, pageWords), [
        'Too hard for real projects?',
        notTaken,
      ]);
    },
  );

  group(
    "Given your answered note's thread open beside Design pages' page, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
        backend.pageRefusals[PagesPage.id] = archived;
      });

      testWidgets('when "Keep the App tab as it is" is sent, '
          'then its box holds it again and says why.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageIn(tester, shows: const PageNoteShows('n1'));

        await sendFrom(tester, pageWords, 'Keep the App tab as it is');

        expect(boxSays(tester, pageWords), [
          'Keep the App tab as it is',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Keep the App tab as it is" is sent, and again once the server takes it, '
        'then it went once, and its box says nothing.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester, shows: const PageNoteShows('n1'));
          await sendFrom(tester, pageWords, 'Keep the App tab as it is');

          backend.pageRefusals.clear();
          await sendAgain(tester);

          expect(
            [notesTaken(backend), boxSays(tester, pageWords)],
            [
              ['Keep the App tab as it is'],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given your answered note's thread open beside Design pages' page, and its server out of reach, "
    'when "Keep the App tab as it is" is sent, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p9],
      );
      loseNextAnswer(backend);
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester, shows: const PageNoteShows('n1'));

      await sendFrom(tester, pageWords, 'Keep the App tab as it is');
      tester.takeException();

      expect(boxSays(tester, pageWords), [
        'Keep the App tab as it is',
        notTaken,
      ]);
    },
  );

  group(
    "Given a review's code open, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend();
        backend.pageRefusals[ReviewPage.id] = archived;
      });

      testWidgets('when "Why return here?" is sent as a note on line 42, '
          "then the new note's box holds it again and says why.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await sendNoteOnLine42(tester, 'Why return here?');

        expect(boxSays(tester, inReview(find.byType(EditableText))), [
          'Why return here?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Why return here?" is sent as a note on line 42, and again once the server takes it, '
        'then it went once, its card closed.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await sendNoteOnLine42(tester, 'Why return here?');

          backend.pageRefusals.clear();
          await tester.tap(inReview(find.text('Add note')));
          await letPageSettle(tester);

          expect(
            [notesTaken(backend), newNote.evaluate().length],
            [
              ['Why return here?'],
              0,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a review's code open, and its server out of reach, "
    'when "Why return here?" is sent as a note on line 42, '
    "then the new note's box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = ReviewPage.backend();
      loseNextAnswer(backend);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await sendNoteOnLine42(tester, 'Why return here?');
      tester.takeException();

      expect(boxSays(tester, inReview(find.byType(EditableText))), [
        'Why return here?',
        notTaken,
      ]);
    },
  );

  group(
    "Given your note n4 on Design pages' page waiting for Send notes, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        );
        backend.pageRefusals[PagesPage.id] = archived;
      });

      testWidgets('when its words are edited to "Only who opened it.", '
          'then its box holds it again and says why.', (tester) async {
        await startWithPage(tester, backend, webWith(), frame: FakeFrame());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        await editWaitingTo(
          tester,
          wordsIn(PagesPage.n4.words!),
          'Only who opened it.',
        );

        expect(boxSays(tester, editBox), [
          'Only who opened it.',
          'Not saved · $archived',
        ]);
      });

      testWidgets(
        'when its words are edited to "Only who opened it.", and again once the server takes it, '
        'then the note reads it, its box gone.',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          await editWaitingTo(
            tester,
            wordsIn(PagesPage.n4.words!),
            'Only who opened it.',
          );

          backend.pageRefusals.clear();
          await sendAgain(tester);

          expect(
            [
              drawnWords('Only who opened it.').evaluate().length,
              editBox.evaluate().length,
            ],
            [1, 0],
          );
        },
      );
    },
  );

  testWidgets(
    "Given your note n4 on Design pages' page waiting for Send notes, and its server out of reach, "
    'when its words are edited to "Only who opened it.", '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Waiting,
      );
      loseNextAnswer(backend);
      await startWithPage(tester, backend, webWith(), frame: FakeFrame());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));

      await editWaitingTo(
        tester,
        wordsIn(PagesPage.n4.words!),
        'Only who opened it.',
      );
      tester.takeException();

      expect(boxSays(tester, editBox), [
        'Only who opened it.',
        "Not saved · It didn't reach your PC. Send it again.",
      ]);
    },
  );

  group(
    'Given P8 open in the side panel, and its server refusing what you send as the chat is archived,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend();
        backend.refusals[DecisionsPage.p8.id] = archived;
      });

      testWidgets('when "Which screen is primary?" is sent, '
          'then its box holds it again and says why.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await sendFrom(tester, decisionWords, 'Which screen is primary?');

        expect(boxSays(tester, decisionWords), [
          'Which screen is primary?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Which screen is primary?" is sent, and again once the server takes it, '
        'then it went once, and its box says nothing.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await sendFrom(tester, decisionWords, 'Which screen is primary?');

          backend.refusals.clear();
          await sendAgain(tester);

          expect(
            [
              [for (final each in takenBy(backend)) each.last],
              boxSays(tester, decisionWords),
            ],
            [
              ['Which screen is primary?'],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given P8 open in the side panel, and its server out of reach, '
    'when "Which screen is primary?" is sent, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = DecisionsPage.backend();
      loseNextAnswer(backend);
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await sendFrom(tester, decisionWords, 'Which screen is primary?');
      tester.takeException();

      expect(boxSays(tester, decisionWords), [
        'Which screen is primary?',
        notTaken,
      ]);
    },
  );

  group(
    "Given harbor's issue #6150 opened, Design pages working on it, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOn(chat: Threaded.chat.id);
        backend.pageRefusals[FakeBackend.issuePageOf(number)] = archived;
      });

      testWidgets('when "Shorten the path first." is sent as a note, '
          'then its box holds it again and says why.', (tester) async {
        await openLocalDatabase(tester, backend);

        await sendNoteInBox(tester, 'Shorten the path first.');

        expect(boxSays(tester, boxField), [
          'Shorten the path first.',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Shorten the path first." is sent as a note, and again once the server takes it, '
        'then it went once, and its box says nothing.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await sendNoteInBox(tester, 'Shorten the path first.');

          backend.pageRefusals.clear();
          await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
          await settle(tester);

          expect(
            [notesTaken(backend), boxSays(tester, boxField)],
            [
              ['Shorten the path first.'],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's issue #6150 opened, Design pages working on it, and its server out of reach, "
    'when "Shorten the path first." is sent as a note, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = backendOn(chat: Threaded.chat.id);
      loseNextAnswer(backend);
      await openLocalDatabase(tester, backend);

      await sendNoteInBox(tester, 'Shorten the path first.');
      tester.takeException();

      expect(boxSays(tester, boxField), ['Shorten the path first.', notTaken]);
    },
  );

  group(
    "Given Round 2's state open, its S25 unfolded, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = QuietPage.backend(
          chats: QuietPage.alone(QuietPage.chatsAtRest),
        );
        backend.questionRefusals[QuietPage.round2.id] = archived;
      });

      testWidgets('when "Why not first?" is sent, '
          "then the block's box holds it again and says why.", (tester) async {
        await openS25(tester, backend, overrides: const []);

        await askAboutIt(tester, 'Why not first?');
        await letMotionEnd(tester);

        expect(boxSays(tester, inState(find.byType(EditableText))), [
          'Why not first?',
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when "Why not first?" is sent, and again once the server takes it, '
        "then it went once, and the block's box says nothing.",
        (tester) async {
          await openS25(tester, backend, overrides: const []);
          await askAboutIt(tester, 'Why not first?');
          await letMotionEnd(tester);

          backend.questionRefusals.clear();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await letMotionEnd(tester);

          expect(
            [
              [for (final (_, _, asked) in backend.questions) asked.text],
              boxSays(tester, inState(find.byType(EditableText))),
            ],
            [
              ['Why not first?'],
              [''],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Round 2's state open, its S25 unfolded, and its server out of reach, "
    'when "Why not first?" is sent, '
    "then the block's box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chatsAtRest),
      );
      backend.questionFailures[QuietPage.round2.id] = dropped;
      await openS25(tester, backend, overrides: const []);

      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);
      tester.takeException();

      expect(boxSays(tester, inState(find.byType(EditableText))), [
        'Why not first?',
        notTaken,
      ]);
    },
  );

  group(
    "Given Ask an agent's sheet open on the row of harbor's PR #5602, and its server refusing what you send as the chat is archived,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborAsk.backend();
        backend.reviewGiveRefusal = const Refused(archived);
      });

      testWidgets('when Docs pass is clicked, '
          'then its box holds it again and says why.', (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'Docs pass');

        expect(boxSays(tester, inAskSheet(find.byType(EditableText))), [
          askOf5602,
          'Not sent · $archived',
        ]);
      });

      testWidgets(
        'when Docs pass is clicked, and again once the server takes it, '
        'then it went once, the sheet closed.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'Docs pass');

          backend.reviewGiveRefusal = null;
          await clickInSheet(tester, 'Docs pass');

          expect(
            [
              backend.sent.length,
              inAskSheet(find.byType(EditableText)).evaluate().length,
            ],
            [1, 0],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Ask an agent's sheet open on the row of harbor's PR #5602, and its server out of reach, "
    'when Docs pass is clicked, '
    "then its box holds it again and says It didn't reach your PC. Send it again..",
    (tester) async {
      final backend = HarborAsk.backend();
      backend.reviewGiveRefusal = dropped;
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);

      await clickInSheet(tester, 'Docs pass');
      tester.takeException();

      expect(boxSays(tester, inAskSheet(find.byType(EditableText))), [
        askOf5602,
        notTaken,
      ]);
    },
  );
}
