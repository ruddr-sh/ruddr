import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PageQuestionShows;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PendingReply;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/keys.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'note_queued_test.dart' show chatsWith, designPagesLive, queuedInPage;
import 'page_margin_test.dart' show n4Card, webWith;
import 'page_notes_test.dart'
    show
        atOnceSwitch,
        deleteOf,
        drawnAt,
        inSendNotes,
        restOn,
        sendNotes,
        togetherSwitch,
        waitingBackend,
        waitsLine,
        wordsIn;
import 'review_github_threads_test.dart' show inGitHubCard, openGitHubThread;

// What you press on a page shows from the frame you press it (A519): Send
// notes, its notes turned to At once or back, a waiting note's Delete and
// Make it the draft. Each is drawn as done while the server is asked; one it
// refuses comes back, the toast saying what you pressed over its words; and
// one lost with the connection goes again once the server is reached. The
// window keeps still here, so that a frame is all each has to show in.

/// Clicks [finder], and draws the frame after.
Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
}

/// Lets the server answer what [held] holds, and waits out what it moves.
Future<void> letServer(WidgetTester tester, Completer<void> held) async {
  held.complete();
  await deliver(tester);
  await letPageSettle(tester);
}

/// What the toast says, its head over its line.
List<String?> toastSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inMenuToast(find.byType(Text))))
    text.data ?? text.textSpan?.toPlainText(),
];

void main() {
  readsSemantics();

  group(
    'Given the decisions page given the window, going together, n4 and your write in it waiting, their agent live, the server holding what you press, with reduced motion,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(
        () => backend = waitingBackend()..chats = chatsWith(designPagesLive),
      );

      Future<void> open(WidgetTester tester) async {
        setReducedMotion(tester);
        held = holdPageActs(backend);
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      }

      /// How the bar and n4's card read what waits, and what went.
      ({int sendNotes, int waits, int queued, double n4}) reads(
        WidgetTester tester,
      ) => (
        sendNotes: sendNotes.evaluate().length,
        waits: waitsLine.evaluate().length,
        queued: queuedInPage('Queued').evaluate().length,
        n4: drawnAt(tester, wordsIn(PagesPage.n4.words!)),
      );

      testWidgets(
        'when Send notes is clicked, '
        'then in the frame after, both read as Queued, and Send notes is gone.',
        (tester) async {
          await open(tester);

          await press(tester, sendNotes);

          expect(reads(tester), (
            sendNotes: 0,
            waits: 0,
            queued: 1,
            n4: PendingDim.dim,
          ));
        },
      );

      testWidgets('when Send notes is clicked and the server takes it, '
          'then both read as given to their agent.', (tester) async {
        await open(tester);
        await press(tester, sendNotes);

        await letServer(tester, held);

        expect(reads(tester), (sendNotes: 0, waits: 0, queued: 0, n4: 1.0));
      });

      testWidgets(
        'when Send notes is clicked and the server refuses it, '
        "then Send notes counts both again, waiting, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('Its chat is archived.');
          await open(tester);
          await press(tester, sendNotes);

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(inSendNotes('2'), findsOneWidget);
          expect(waitsLine, findsWidgets);
          expect(toastSays(tester), ['Send notes', 'Its chat is archived.']);
        },
      );

      testWidgets(
        'when Send notes is clicked, and Ctrl+Enter pressed before the server answers, '
        'then the server is asked once.',
        (tester) async {
          await open(tester);

          await press(tester, sendNotes);
          await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);

          expect(backend.notesSent, [PagesPage.id]);
        },
      );

      testWidgets(
        'when the switch is clicked, '
        'then in the frame after, it says its notes go at once, and both read as Queued.',
        (tester) async {
          await open(tester);

          await press(tester, togetherSwitch);

          expect(atOnceSwitch, findsOneWidget);
          expect(reads(tester), (
            sendNotes: 0,
            waits: 0,
            queued: 1,
            n4: PendingDim.dim,
          ));
        },
      );

      testWidgets(
        'when the switch is clicked and the server refuses it, '
        "then it says its notes go together again, both waiting, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('The page is closed.');
          await open(tester);
          await press(tester, togetherSwitch);

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(togetherSwitch, findsOneWidget);
          expect(inSendNotes('2'), findsOneWidget);
          expect(toastSays(tester), ['Notes at once', 'The page is closed.']);
        },
      );

      testWidgets(
        'when the switch is clicked twice before the server answers, and it takes both, '
        'then its notes go together, as the last click has it, each asked in turn.',
        (tester) async {
          await open(tester);

          await press(tester, togetherSwitch);
          await press(tester, atOnceSwitch);
          await letServer(tester, held);

          expect(togetherSwitch, findsOneWidget);
          expect(
            [for (final (_, notes) in backend.pageNotesSet) notes],
            [PageNotes.atOnce, PageNotes.together],
          );
        },
      );

      testWidgets("when n4's Delete is clicked, "
          'then in the frame after, its card is gone.', (tester) async {
        await open(tester);
        await restOn(tester, wordsIn(PagesPage.n4.words!));

        await press(tester, deleteOf(PagesPage.n4.words!));
        await tester.pump();

        expect(n4Card, findsNothing);
      });

      testWidgets("when n4's Delete is clicked and the server takes it, "
          'then its card is gone, asked for once.', (tester) async {
        await open(tester);
        await restOn(tester, wordsIn(PagesPage.n4.words!));
        await press(tester, deleteOf(PagesPage.n4.words!));

        await letServer(tester, held);

        expect(n4Card, findsNothing);
        expect(backend.pageNotesDeleted, [(PagesPage.id, 'n4')]);
      });

      testWidgets(
        "when n4's Delete is clicked and the server refuses it, "
        "then its card comes back, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('n4 went to its agent.');
          await open(tester);
          await restOn(tester, wordsIn(PagesPage.n4.words!));
          await press(tester, deleteOf(PagesPage.n4.words!));

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(n4Card, findsOneWidget);
          expect(toastSays(tester), ['Delete', 'n4 went to its agent.']);
        },
      );
    },
  );

  group(
    'Given the decisions page given the window, going together, n4 and your write in it waiting, its server out of reach,',
    () {
      late FakeBackend backend;

      setUp(() => backend = waitingBackend());

      Future<void> open(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        losePageActs(backend);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Send notes is clicked, and the server is reached again, '
        'then both read as sent all along, and the server has them.',
        (tester) async {
          await open(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);
          final meanwhile = sendNotes.evaluate().length;
          takePageActsAgain(backend);
          await deliver(tester);
          await letPageSettle(tester);

          expect((meanwhile, sendNotes.evaluate().length), (0, 0));
          expect(
            backend.agentPages
                .firstWhere((page) => page.id == PagesPage.id)
                .sentUpTo,
            greaterThanOrEqualTo(5),
          );
        },
      );

      testWidgets(
        'when the switch is clicked, and the server is reached again, '
        'then it says its notes go at once all along, and the server has it so.',
        (tester) async {
          await open(tester);

          await tester.tap(togetherSwitch);
          await letPageSettle(tester);
          final meanwhile = atOnceSwitch.evaluate().length;
          takePageActsAgain(backend);
          await deliver(tester);
          await letPageSettle(tester);

          expect((meanwhile, atOnceSwitch.evaluate().length), (1, 1));
          expect(
            backend.agentPages
                .firstWhere((page) => page.id == PagesPage.id)
                .notes,
            PageNotes.atOnce,
          );
        },
      );

      testWidgets(
        "when n4's Delete is clicked, and the server is reached again, "
        'then its card is gone all along, and the server deletes it.',
        (tester) async {
          await open(tester);
          await restOn(tester, wordsIn(PagesPage.n4.words!));

          await tester.tap(deleteOf(PagesPage.n4.words!));
          await letPageSettle(tester);
          final meanwhile = n4Card.evaluate().length;
          takePageActsAgain(backend);
          await deliver(tester);
          await letPageSettle(tester);

          expect((meanwhile, n4Card.evaluate().length), (0, 0));
        },
      );
    },
  );

  group(
    'Given the decisions page going together, P9 open on it with your note on its option A waiting, its agent live, the server holding what you press, with reduced motion,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(
        () => backend =
            PagesPage.backend(
                row: PagesPage.together,
                view: PagesPage.v1Talked,
                questions: [PagesPage.p9],
              )
              ..chats = chatsWith(designPagesLive)
              ..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted),
      );

      Future<void> open(WidgetTester tester) async {
        setReducedMotion(tester);
        held = holdPageActs(backend);
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
        await tester.ensureVisible(wordsIn(PagesPage.p9Note.text!));
        await letPageSettle(tester);
        await restOn(tester, wordsIn(PagesPage.p9Note.text!));
      }

      testWidgets('when Send notes is clicked, '
          'then in the frame after, your note on A reads as Queued.', (
        tester,
      ) async {
        await open(tester);

        await press(tester, sendNotes);

        expect(waitsLine, findsNothing);
        expect(sendNotes, findsNothing);
        expect(queuedInPage('Queued'), findsOneWidget);
      });

      testWidgets("when your note's Delete is clicked, "
          'then in the frame after, it is gone.', (tester) async {
        await open(tester);

        await press(tester, deleteOf(PagesPage.p9Note.text!));
        await tester.pump();

        expect(wordsIn(PagesPage.p9Note.text!), findsNothing);
      });

      testWidgets(
        "when your note's Delete is clicked and the server refuses it, "
        "then it comes back, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('n2 went to its agent.');
          await open(tester);
          await press(tester, deleteOf(PagesPage.p9Note.text!));

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(wordsIn(PagesPage.p9Note.text!), findsOneWidget);
          expect(toastSays(tester), ['Delete', 'n2 went to its agent.']);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, your question in tvaldez's thread and its agent's answer opened, the server holding what you press,",
    () {
      const answer = 'So that a second pick keeps nothing.';
      late FakeBackend backend;
      late Completer<void> held;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'Why return here?',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: answer,
            ),
          ],
        ),
      );

      Future<void> open(WidgetTester tester) async {
        held = holdPageActs(backend);
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await restOn(
          tester,
          inGitHubCard(find.textContaining(answer, findRichText: true)),
        );
      }

      Finder makeIt() =>
          inGitHubCard(find.bySemanticsLabel('Make it the draft'));

      /// Whether the thread's card shows a draft for GitHub.
      int drafts() => inGitHubCard(find.byType(PendingReply)).evaluate().length;

      testWidgets('when Make it the draft is clicked on its answer, '
          'then in the frame after, the answer is the thread\'s draft.', (
        tester,
      ) async {
        await open(tester);
        final before = drafts();

        await press(tester, makeIt());

        expect((before: before, now: drafts()), (before: 0, now: 1));
      });

      testWidgets(
        'when Make it the draft is clicked on its answer and the server takes it, '
        'then its thread has the one draft, drafted by its agent.',
        (tester) async {
          await open(tester);
          await press(tester, makeIt());

          await letServer(tester, held);

          expect(drafts(), 1);
          expect(
            [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.note, entry.words, entry.byYou),
            ],
            [('n4', answer, false)],
          );
        },
      );

      testWidgets(
        'when Make it the draft is clicked on its answer and the server refuses it, '
        "then the thread has no draft, and the toast says why, in the server's words.",
        (tester) async {
          backend.pageActFailure = const Refused('n5 is no reply.');
          await open(tester);
          await press(tester, makeIt());

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(drafts(), 0);
          expect(toastSays(tester), ['Make it the draft', 'n5 is no reply.']);
        },
      );

      testWidgets(
        'when Make it the draft is clicked on its answer with the server out of reach, and the server is reached again, '
        'then the answer is the draft all along, and the server has it once.',
        (tester) async {
          await open(tester);
          held.complete();
          losePageActs(backend);
          await letPageSettle(tester);

          await tester.tap(makeIt());
          await letPageSettle(tester);
          final meanwhile = drafts();
          takePageActsAgain(backend);
          await deliver(tester);
          await letPageSettle(tester);

          expect((meanwhile, drafts()), (1, 1));
          expect(
            [for (final (_, entry) in backend.reviewDrafts) entry.words],
            [answer],
          );
        },
      );
    },
  );
}
