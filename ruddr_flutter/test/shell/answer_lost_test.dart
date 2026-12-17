import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart'
    show installedBuildNumberProvider;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageNoteClick;
import 'package:ruddr_flutter/src/shell/sent_once.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart' show FakeFrame, deliver;
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'decision_field_test.dart' show takenBy;
import 'decision_press_test.dart'
    show cardDone, showObservacoes, takenFor, takesPress;
import 'page_margin_test.dart' show newNoteCard;
import 'page_notes_test.dart' show drawnAt, threadWordsIn;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked, sendNote;
import 'review_github_threads_test.dart'
    show askDraftWith, boxWords, inGitHubCard, openGitHubThread, writeInCard;
import 'review_notes_test.dart' show ctrlClick, line42, line43, newNote;

// A note whose answer is lost stays on its way (A338; startup.md, *A message
// is on its way until a caught-up server confirms or refuses it*): it's
// drawn as sending in its thread, sent again under its id to a server at
// the app's build or later, which takes it once (S491), and shows once the
// server takes it, as one note; only the server's refusal says it wasn't
// sent, its words back in their box, and to an older server, a lost answer
// as before.

/// The app's build numbered [app], as its install names it, and
/// [backend]'s server saying it runs one numbered [server] (S282): to a
/// server at the app's build or later, a lost answer goes again under its
/// id (A338).
List<Override> builds(
  FakeBackend backend, {
  required int? app,
  required int? server,
}) {
  backend.serverRuns = ServerChanges(
    build: server == null ? '' : 'build-$server',
    buildNumber: server,
    changes: const [],
  );
  return [installedBuildNumberProvider.overrideWithValue(app)];
}

/// The server's answer to the next note, write, answer, Draft comment or
/// project lost past the app's wait, the server taking it once [takes]
/// completes, as behind a slow read (S491's map): synced, as it's made
/// outside the test's clock, so that it hands on as it completes.
Completer<void> loseNextAnswer(FakeBackend backend) {
  final takes = Completer<void>.sync();
  backend.answersLost.add(takes.future);
  return takes;
}

/// The server's answer to the next note, write, answer, Draft comment or
/// project whose answer isn't lost, held back once the server took it until
/// [comes] completes, as one slow on its way back: synced, as
/// [loseNextAnswer]'s is.
Completer<void> holdNextAnswer(FakeBackend backend) {
  final comes = Completer<void>.sync();
  backend.answersHeld.add(comes.future);
  return comes;
}

/// The page telling the window you clicked the card's title, beside P7's
/// rule, to note it.
const cardTitleClicked = PageNoteClick(
  path: '#d-card > h2',
  tag: 'h2',
  text: 'From the card',
  rect: Rect.fromLTWH(160, 120, 600, 28),
  viewport: Size(904, 720),
  address: '#d-card',
  name: 'From the card',
);

/// Your note in tvaldez's thread on GitHub on the picker's lines 42 to 43,
/// as its first words came.
final yourGitHubNote = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 23, 11),
  id: 'n4',
  note: 'n4',
  words: 'Why return here?',
  path: '${ReviewPage.picker}:42-43',
  github: 501,
);

/// Writes [words] in the open GitHub thread's box and sends them, and
/// waits out what that moves.
Future<void> sendInGitHubCard(WidgetTester tester, String words) async {
  await writeInCard(tester, words);
  // Send glides in beside the box's switch as words come (A339).
  await letPageSettle(tester);
  await tester.tap(inGitHubCard(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

/// Writes [words] in a new note on the review's line 42 and sends them,
/// and waits out what that moves.
Future<void> sendNoteOnLine42(WidgetTester tester, String words) async {
  await ctrlClick(tester, line42);
  await tester.enterText(inReview(find.byType(EditableText)), words);
  await tester.pump();
  await tester.tap(inReview(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given a send to a server that takes its id once, whose answer is lost twice on its way, the second time as the server can't be reached,",
    () {
      late Reach reach;
      final stream = Object();
      late List<String> sentUnder;
      late Future<String> made;

      setUp(() {
        reach = Reach();
        sentUnder = [];
        made = sendUnderId(reach, (sendId) async {
          sentUnder.add(sendId);
          if (sentUnder.length == 1) throw TimeoutException('lost');
          if (sentUnder.length == 2) {
            reach.waits(
              stream,
              after: const Duration(seconds: 3),
              again: true,
              now: () {},
            );
            throw TimeoutException('lost');
          }
          return 'n5';
        }, again: () => true);
      });

      tearDown(() => reach.dispose());

      test('when nothing is heard of the server, '
          'then it went twice, and waits.', () async {
        await pumpEventQueue();

        expect(sentUnder, hasLength(2));
      });

      test(
        'when the server is reached again, '
        'then it goes a third time, under the same id, and answers what the server made.',
        () async {
          await pumpEventQueue();
          reach.answered(stream);
          final answer = await made;

          expect(
            (sentUnder.length, sentUnder.toSet().length, answer),
            (3, 1, 'n5'),
          );
        },
      );
    },
  );

  test(
    'Given a send to a server that takes its id once, whose first answer is lost, and whose second is lost after the server was lost and reached again while it was on its way, '
    'when nothing more is heard of the server, '
    'then it goes a third time at once, under the same id, and answers what the server made.',
    () async {
      final reach = Reach();
      addTearDown(reach.dispose);
      final stream = Object();
      final sentUnder = <String>[];
      String? answer;

      unawaited(
        sendUnderId(reach, (sendId) async {
          sentUnder.add(sendId);
          if (sentUnder.length == 1) throw TimeoutException('lost');
          if (sentUnder.length == 2) {
            reach
              ..waits(
                stream,
                after: const Duration(seconds: 3),
                again: true,
                now: () {},
              )
              ..answered(stream);
            throw TimeoutException('lost');
          }
          return 'n5';
        }, again: () => true).then((made) => answer = made),
      );
      await pumpEventQueue();

      expect(
        (sentUnder.length, sentUnder.toSet().length, answer),
        (3, 1, 'n5'),
      );
    },
  );

  test(
    'Given a send to a server not known to take its id once, whose answer is lost on its way, '
    'when it goes, '
    'then it goes once, and throws what lost it.',
    () async {
      final reach = Reach();
      addTearDown(reach.dispose);
      var sent = 0;

      Object? thrown;
      try {
        await sendUnderId(reach, (_) async {
          sent++;
          throw TimeoutException('lost');
        }, again: () => false);
      } catch (error) {
        thrown = error;
      }

      expect((sent, thrown is TimeoutException), (1, true));
    },
  );

  test('Given a send the server refuses, '
      'when it goes, '
      'then it goes once, and throws the refusal.', () async {
    final reach = Reach();
    addTearDown(reach.dispose);
    var sent = 0;

    Object? thrown;
    try {
      await sendUnderId(reach, (_) async {
        sent++;
        throw const Refused('the page moved to another chat');
      }, again: () => true);
    } catch (error) {
      thrown = error;
    }

    expect(
      (sent, thrown is Refused ? thrown.reason : thrown),
      (1, 'the page moved to another chat'),
    );
  });

  group(
    "Given the composer open on P7's rule, the server at the app's build, and the server's answer to the next note lost past the app's wait,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb();
      });

      Future<void> compose(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          web,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await openPageIn(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
      }

      testWidgets(
        'when a note is written and sent, '
        "then its words stand in its card in its box's place, dimmed as on their way.",
        (tester) async {
          loseNextAnswer(backend);
          await compose(tester);

          await sendNote(tester, 'Too hard for real projects?');

          expect(
            drawnAt(
              tester,
              find.descendant(
                of: newNoteCard,
                matching: find.textContaining('Too hard for real projects?'),
              ),
            ),
            PendingDim.dim,
          );
          expect(
            find.descendant(
              of: newNoteCard,
              matching: find.byType(EditableText),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'when a note is written and sent, and the server then takes it, '
        'then the server holds the one note, and its thread shows its words once.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await compose(tester);

          await sendNote(tester, 'Too hard for real projects?');
          takes.complete();
          await letPageSettle(tester);

          expect(
            [for (final (_, entry) in backend.pageNotes) entry.words],
            ['Too hard for real projects?'],
          );
          expect(threadWordsIn('Too hard for real projects?'), findsOneWidget);
        },
      );

      testWidgets(
        "when a note is written and sent, the card's title clicked to note and words written in its box, and the server then takes the first, "
        "then the title's card stays open, its box holding those words.",
        (tester) async {
          final takes = loseNextAnswer(backend);
          await compose(tester);

          await sendNote(tester, 'Too hard for real projects?');
          web.shown.tell(cardTitleClicked);
          await letPageSettle(tester);
          await tester.enterText(pageWords, 'Say what the card is for');
          await tester.pump();
          takes.complete();
          await letPageSettle(tester);

          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: newNoteCard,
                    matching: find.byType(EditableText),
                  ),
                )
                .controller
                .text,
            'Say what the card is for',
          );
        },
      );
    },
  );

  group(
    "Given the composer open on P7's rule, the server at build 1290, before the app's 1300, and the server's answer to the next note lost past the app's wait,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;
      late Completer<void> takes;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb();
        takes = loseNextAnswer(backend);
      });

      Future<void> compose(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          web,
          overrides: builds(backend, app: 1300, server: 1290),
        );
        await openPageIn(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
      }

      testWidgets(
        'when a note is written and sent, '
        "then its card holds its words again, saying the server didn't take them.",
        (tester) async {
          await compose(tester);

          await sendNote(tester, 'Too hard for real projects?');
          final reported = tester.takeException();

          expect(
            (
              lost: reported is TimeoutException,
              box: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: newNoteCard,
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
                  .text,
              why: find
                  .descendant(
                    of: newNoteCard,
                    matching: find.text("Not sent: the server didn't take it"),
                  )
                  .evaluate()
                  .length,
            ),
            (lost: true, box: 'Too hard for real projects?', why: 1),
          );
        },
      );

      testWidgets(
        'when a note is written and sent, and the server then takes it, '
        'then it went to the server once, which holds the one note.',
        (tester) async {
          await compose(tester);

          await sendNote(tester, 'Too hard for real projects?');
          tester.takeException();
          takes.complete();
          await letPageSettle(tester);

          expect(
            (sent: backend.noteSendIds.length, held: backend.pageNotes.length),
            (sent: 1, held: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the composer open on P7's rule, the app's build with no number, as one of your own, the server at build 1300, and the server's answer to the next note lost past the app's wait, "
    'when a note is written and sent, '
    "then its card holds its words again, saying the server didn't take them.",
    (tester) async {
      final backend = PagesPage.backend();
      final web = FakePageWeb();
      loseNextAnswer(backend);
      await startWithPage(
        tester,
        backend,
        web,
        overrides: builds(backend, app: null, server: 1300),
      );
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);

      await sendNote(tester, 'Too hard for real projects?');
      final reported = tester.takeException();

      expect(
        (
          lost: reported is TimeoutException,
          box: tester
              .widget<EditableText>(
                find.descendant(
                  of: newNoteCard,
                  matching: find.byType(EditableText),
                ),
              )
              .controller
              .text,
          why: find
              .descendant(
                of: newNoteCard,
                matching: find.text("Not sent: the server didn't take it"),
              )
              .evaluate()
              .length,
        ),
        (lost: true, box: 'Too hard for real projects?', why: 1),
      );
    },
  );

  group(
    "Given the answered note's thread open on v2, the server at the app's build, and the server's answer to the next words lost past the app's wait,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
        web = FakePageWeb();
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          web,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await openPageIn(tester, shows: const PageNoteShows('n1'));
      }

      Future<void> reply(WidgetTester tester, String words) async {
        await tester.enterText(pageWords, words);
        await tester.pump();
        await tester.tap(pageSend);
        await letPageSettle(tester);
      }

      testWidgets('when words are written in its field and sent, '
          "then they stand at its thread's foot, dimmed as on their way.", (
        tester,
      ) async {
        loseNextAnswer(backend);
        await show(tester);

        await reply(tester, 'Keep the App tab as it is');

        expect(
          drawnAt(tester, threadWordsIn('Keep the App tab as it is')),
          PendingDim.dim,
        );
      });

      testWidgets(
        'when words are written in its field and sent, and the server then takes them, '
        'then they stand once where they stood, the server holding them once in n1.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await show(tester);

          await reply(tester, 'Keep the App tab as it is');
          final stood = tester.getRect(
            threadWordsIn('Keep the App tab as it is'),
          );
          takes.complete();
          await letPageSettle(tester);

          expect(
            tester.getRect(threadWordsIn('Keep the App tab as it is')),
            stood,
          );
          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.kind, entry.note, entry.words),
            ],
            [(PageEntryKind.write, 'n1', 'Keep the App tab as it is')],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the answered note's thread open on v2, on a server before S491, which carries back no send's id, "
    'when words are written in its field and sent, '
    "then they stand once at its thread's foot.",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p9],
      )..sendIdsBack = false;
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester, shows: const PageNoteShows('n1'));

      await tester.enterText(pageWords, 'Keep the App tab as it is');
      await tester.pump();
      await tester.tap(pageSend);
      await letPageSettle(tester);

      expect(threadWordsIn('Keep the App tab as it is'), findsOneWidget);
    },
  );

  group(
    "Given the answered note's thread open on v2, and the server refusing your words on the page as it moved to another chat,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        )..pageRefusals[PagesPage.id] = 'the page moved to another chat',
      );

      testWidgets('when words are written in its field and sent, '
          'then its field holds them again, saying why they were not sent.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageIn(tester, shows: const PageNoteShows('n1'));

        await tester.enterText(pageWords, 'Keep the App tab as it is');
        await tester.pump();
        await tester.tap(pageSend);
        await letPageSettle(tester);

        expect(
          tester.widget<EditableText>(pageWords).controller.text,
          'Keep the App tab as it is',
        );
        expect(
          inPage(find.text('Not sent: the page moved to another chat')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole, no words of yours in it, the server at the app's build, and the server's answer to the next words lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      Future<void> show(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await openReviewExpanded(tester);
        await openGitHubThread(tester);
      }

      testWidgets('when "Say it keeps nothing" is written in its box and sent, '
          'then the words stand in its card, dimmed as on their way.', (
        tester,
      ) async {
        loseNextAnswer(backend);
        await show(tester);

        await sendInGitHubCard(tester, 'Say it keeps nothing');

        expect(
          drawnAt(
            tester,
            inGitHubCard(
              find.textContaining('Say it keeps nothing', findRichText: true),
            ),
          ),
          PendingDim.dim,
        );
      });

      testWidgets(
        'when "Say it keeps nothing" is written in its box and sent, and the server then takes it, '
        'then its card shows the words once, your note in it begun with them once.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await show(tester);

          await sendInGitHubCard(tester, 'Say it keeps nothing');
          takes.complete();
          await letPageSettle(tester);

          expect(
            inGitHubCard(
              find.textContaining('Say it keeps nothing', findRichText: true),
            ),
            findsOneWidget,
          );
          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.kind, entry.words),
            ],
            [(PageEntryKind.note, 'Say it keeps nothing')],
          );
        },
      );

      testWidgets(
        'when Draft comment is clicked with "Say it keeps nothing" in its box, and the server then takes it, '
        'then the server holds one Draft comment, sent under one id, and the box stays empty.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await show(tester);

          await askDraftWith(tester, 'Say it keeps nothing');
          takes.complete();
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.asksDraft, entry.words),
            ],
            [(true, 'Say it keeps nothing')],
          );
          expect(backend.noteSendIds.toSet(), hasLength(1));
          expect(boxWords(tester), '');
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole, and the server refusing your words on it as the review moved on,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PullReview.backend()
              ..pageRefusals[ReviewPage.id] = 'the review moved on',
      );

      Future<void> show(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openGitHubThread(tester);
      }

      testWidgets(
        'when "Say it keeps nothing" is written in its box and sent, '
        'then its box holds the words again, saying why they were not sent.',
        (tester) async {
          await show(tester);

          await sendInGitHubCard(tester, 'Say it keeps nothing');

          expect(boxWords(tester), 'Say it keeps nothing');
          expect(
            inGitHubCard(find.text('Not sent: the review moved on')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Draft comment is clicked with "Say it keeps nothing" in its box, '
        'then its box holds the words again, saying why they were not sent.',
        (tester) async {
          await show(tester);

          await askDraftWith(tester, 'Say it keeps nothing');

          expect(boxWords(tester), 'Say it keeps nothing');
          expect(
            inGitHubCard(find.text('Not sent: the review moved on')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, your note in tvaldez's thread on GitHub open whole, the server at the app's build, and the server's answer to the next words lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: [yourGitHubNote]));

      testWidgets(
        'when Draft comment is clicked with "Say it keeps nothing" in its box, '
        'then the box stays empty, the words on their way.',
        (tester) async {
          loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

          await askDraftWith(tester, 'Say it keeps nothing');

          expect(boxWords(tester), '');
        },
      );

      testWidgets(
        'when Draft comment is clicked with "Say it keeps nothing" in its box, and the server then takes it, '
        'then your note holds one Draft comment, sent under one id.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);
          await openGitHubThread(tester);

          await askDraftWith(tester, 'Say it keeps nothing');
          takes.complete();
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.note, entry.asksDraft, entry.words),
            ],
            [('n4', true, 'Say it keeps nothing')],
          );
          expect(backend.noteSendIds.toSet(), hasLength(1));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole, the server at the app's build, "
    'and the server\'s answer to the next words held on its way back, '
    'when Draft comment is clicked with "Say it keeps nothing" in its box, the review closed, that answer then lost past the app\'s wait, and the thread opened again, '
    'then the server holds one Draft comment of those words, under one id, and the box stays empty, with nothing failing (A338).',
    (tester) async {
      final backend = PullReview.backend();
      final comes = holdNextAnswer(backend);
      await startWithReview(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await openReviewExpanded(tester);
      await openGitHubThread(tester);

      await askDraftWith(tester, 'Say it keeps nothing');
      containerOf(tester).read(sidePanelProvider.notifier).close();
      await letPageSettle(tester);
      comes.completeError(TimeoutException('lost past the wait'));
      await letPageSettle(tester);
      await openReviewExpanded(tester);
      await openGitHubThread(tester);

      expect(
        (
          failed: tester.takeException(),
          ids: backend.noteSendIds.toSet().length,
          box: boxWords(tester),
        ),
        (failed: null, ids: 1, box: ''),
      );
      expect(
        [
          for (final (_, entry) in backend.pageNotes)
            (entry.asksDraft, entry.words),
        ],
        [(true, 'Say it keeps nothing')],
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your note in tvaldez's thread on GitHub open whole, and the server refusing your words on it as the review moved on, "
    'when Draft comment is clicked with "Say it keeps nothing" in its box, '
    'then its box holds the words again, saying why they were not sent.',
    (tester) async {
      final backend = PullReview.backend(thread: [yourGitHubNote])
        ..pageRefusals[ReviewPage.id] = 'the review moved on';
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openGitHubThread(tester);

      await askDraftWith(tester, 'Say it keeps nothing');

      expect(
        (
          box: boxWords(tester),
          why: inGitHubCard(
            find.text('Not sent: the review moved on'),
          ).evaluate().length,
        ),
        (box: 'Say it keeps nothing', why: 1),
      );
    },
  );

  group(
    "Given the review given the desktop's window, no note on it yet, the server at the app's build, and the server's answer to the next note lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when a note on line 42 is written and sent, '
        "then its words stand in its card in its box's place, dimmed as on their way.",
        (tester) async {
          loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');

          expect(
            drawnAt(
              tester,
              find.descendant(
                of: newNote,
                matching: find.textContaining('Why here?'),
              ),
            ),
            PendingDim.dim,
          );
        },
      );

      testWidgets(
        'when a note on line 42 is written and sent, and Escape is pressed, '
        'then its card closes (review/p5 D).',
        (tester) async {
          loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(newNote, findsNothing);
        },
      );

      testWidgets(
        'when a note on line 42 is written and sent, Escape pressed, and line 43 Ctrl-clicked, '
        "then the new note's card on line 43 holds its empty box, with none of the words sent on line 42.",
        (tester) async {
          loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await ctrlClick(tester, line43);

          expect(
            (
              box: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: newNote,
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
                  .text,
              sent: find
                  .descendant(
                    of: newNote,
                    matching: find.textContaining('Why here?'),
                  )
                  .evaluate()
                  .length,
            ),
            (box: '', sent: 0),
          );
        },
      );

      testWidgets(
        'when a note on line 42 is written and sent, and the server then takes it, '
        'then the server keeps the one note on line 42, its words shown once.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await startWithReview(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');
          takes.complete();
          await letPageSettle(tester);

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                '${entry.path} ${entry.words}',
            ],
            ['${ReviewPage.picker}:42 Why here?'],
          );
          expect(inReview(find.textContaining('Why here?')), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review given the window, no note on it yet, the server at the app's build, the server's answer to the next note lost past the app's wait, and its answer to it sent again held,",
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        backend = ReviewPage.backend();
        takes = loseNextAnswer(backend);
        holdNextAnswer(backend);
      });

      testWidgets(
        'when a note on line 42 is written and sent, and the server then takes it, '
        'then its words show once in the review (chat/p5 C).',
        (tester) async {
          await startWithReview(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');
          takes.complete();
          await letPageSettle(tester);

          expect(inReview(find.textContaining('Why here?')), findsOneWidget);
        },
      );

      testWidgets(
        'when a note on line 42 is written and sent, and the server then takes it, '
        "then the new note's card is gone, its thread in its place.",
        (tester) async {
          await startWithReview(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');
          takes.complete();
          await letPageSettle(tester);

          expect(newNote, findsNothing);
        },
      );
    },
  );

  group(
    'Given the review given the window, no note on it yet, and the server refusing notes on it as the review moved on,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ReviewPage.backend()
              ..pageRefusals[ReviewPage.id] = 'the review moved on',
      );

      testWidgets(
        'when a note on line 42 is written and sent, '
        "then the new note's card holds its words again, saying why they were not sent.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await sendNoteOnLine42(tester, 'Why here?');

          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: newNote,
                    matching: find.byType(EditableText),
                  ),
                )
                .controller
                .text,
            'Why here?',
          );
          expect(
            find.descendant(
              of: newNote,
              matching: find.text('Not sent: the review moved on'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Observações's screen check in the side panel, the server at the app's build, and the server's answer to the next note lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsPage.backend());

      testWidgets('when words are written and Send is clicked, '
          "then they stand at its thread's foot, dimmed as on their way.", (
        tester,
      ) async {
        loseNextAnswer(backend);
        await showDecision(
          tester,
          backend,
          DecisionsPage.screenCheck.id,
          overrides: builds(backend, app: 1300, server: 1300),
        );

        await writeInDecision(tester, 'Which build is it on?');
        await clickFoot(tester, 'Send');

        expect(
          drawnAt(
            tester,
            inThread(find.textContaining('Which build is it on?')),
          ),
          PendingDim.dim,
        );
      });

      testWidgets('when words are written and Send is clicked, '
          'then its thread no longer says it has no notes.', (tester) async {
        loseNextAnswer(backend);
        await showDecision(
          tester,
          backend,
          DecisionsPage.screenCheck.id,
          overrides: builds(backend, app: 1300, server: 1300),
        );

        await writeInDecision(tester, 'Which build is it on?');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(inThread(find.textContaining('No notes yet')), findsNothing);
      });

      testWidgets(
        'when words are written and Send is clicked, and the server then takes them, '
        'then they stand where they stood on their way (chat/p5 C).',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await showDecision(
            tester,
            backend,
            DecisionsPage.screenCheck.id,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await writeInDecision(tester, 'Which build is it on?');
          await clickFoot(tester, 'Send');
          await settle(tester);
          final stood = tester.getRect(
            inThread(find.textContaining('Which build is it on?')),
          );
          takes.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            tester.getRect(
              inThread(find.textContaining('Which build is it on?')),
            ),
            stood,
          );
        },
      );

      testWidgets(
        'when words are written and Send is clicked, and the server then takes them, '
        'then its thread shows them once, the server holding the one note.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await showDecision(
            tester,
            backend,
            DecisionsPage.screenCheck.id,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await writeInDecision(tester, 'Which build is it on?');
          await clickFoot(tester, 'Send');
          takes.complete();
          await deliver(tester);

          expect(
            inThread(find.textContaining('Which build is it on?')),
            findsOneWidget,
          );
          expect(takenBy(backend), [
            [
              DecisionEntryKind.note,
              <String>[],
              'q',
              1,
              'Which build is it on?',
            ],
          ]);
        },
      );
    },
  );

  group(
    "Given Observações's screen check in the side panel, and the server refusing what you give it, as it settled meanwhile,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend()
          ..refusals[DecisionsPage.screenCheck.id] = 'C1 is settled already',
      );

      testWidgets('when words are written and Send is clicked, '
          'then its field holds them again, saying why they were not sent.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.screenCheck.id);

        await writeInDecision(tester, 'Which build is it on?');
        await clickFoot(tester, 'Send');

        expect(
          tester.widget<EditableText>(decisionWords).controller.text,
          'Which build is it on?',
        );
        expect(
          inFoot(find.text('Not sent: C1 is settled already')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given P8 in the side panel, the server at the app's build, and the server's answer to the next answer lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsPage.backend());

      testWidgets(
        'when A is picked, Answer A clicked, and the server then takes it, '
        'then the server holds the one answer, of A.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await tester.tap(inPanel(find.text('Docked, with Pop out')));
          await settle(tester);

          await clickFoot(tester, 'Answer A');
          takes.complete();
          await deliver(tester);

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', ')),
            ],
            [(DecisionEntryKind.answer, 'A')],
          );
        },
      );
    },
  );

  group(
    "Given Observações's screen check's card in its chat, waiting on you, the server at the app's build, and the server's answer to the next answer lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
      );

      testWidgets('when its Done is clicked, '
          'then Done reads as taken while it is on its way, taking no press.', (
        tester,
      ) async {
        loseNextAnswer(backend);
        await showObservacoes(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );

        await tester.tap(cardDone);
        await settle(tester);

        expect(takesPress(tester, cardDone), isFalse);
      });

      testWidgets('when its Done is clicked, and the server then takes it, '
          'then the server took the one answer.', (tester) async {
        final takes = loseNextAnswer(backend);
        await showObservacoes(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );

        await tester.tap(cardDone);
        await settle(tester);
        takes.complete();
        await settle(tester);

        expect(takenFor(backend, DecisionsPage.screenCheck.id), 1);
      });
    },
  );
}
