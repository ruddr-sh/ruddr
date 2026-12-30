import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart'
    show BoxDraft, DraftPlace;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart' show ChatShortcuts;
import 'package:ruddr_flutter/src/shell/decision_card.dart'
    show DecisionCardView;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, DraftCommentChip;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart' show FakeFrame, deliver, drawingClock;
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/picks.dart' show pickIn, sentAs;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show openConversation;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart' show ShortcutsPage, pressIn;
import '../support/thread_cards.dart' show commentOver, sendIn;
import 'answer_lost_test.dart'
    show editWaitingTo, sendNoteOnLine42, yourGitHubNote;
import 'answer_on_its_way_test.dart' show saidInThread;
import 'answer_unreached_test.dart' show alone, showBesideItsCard;
import 'decision_press_test.dart' show cardDone, showObservacoes, takenFor;
import 'page_answers_test.dart' show openP9;
import 'page_margin_test.dart' show n4Card, newNoteCard, webWith;
import 'page_resolve_note_test.dart' show resolveOf;
import 'page_notes_test.dart' show drawnAt, restOn, threadWordsIn, wordsIn;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked, sendNote;
import 'review_github_comment_test.dart' show inPending;
import 'review_github_threads_test.dart'
    show askDraftWith, gitHubCard, inGitHubCard, inTalkCard, openGitHubThread;
import 'review_note_card_test.dart' show clickInNewNote, writeInNewNote;
import 'review_notes_test.dart' show ctrlClick, line44;
import 'review_outdated_test.dart' show showThreads;
import 'review_pull_test.dart' show editSummaryTo, yourReviewCard;

// What you answered or noted with no connection goes by itself after a
// restart of the app too (A517; chat.md, *Your message shows as you send
// it*): the next start shows each where it stood, and the server has it
// once, under the id it first went with. Here, on decisions, pages and
// reviews; `sends_after_restart_in_chats_test.dart` holds the rest.

/// How many times a decision's card in its chat says [words].
int saidOnCard(String words) => find
    .descendant(of: find.byType(DecisionCardView), matching: find.text(words))
    .evaluate()
    .length;

void main() {
  readsSemantics();

  group(
    'Given P8 answered with A and "As today." with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = DecisionsPage.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> answerAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await writeInDecision(tester, 'As today.');
        await clickFoot(tester, 'Answer A');
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with the server still out of reach, '
        'then its pill and its foot say it is on its way, and its words stand once in its thread.',
        (tester) async {
          await answerAndClose(tester);

          await open(tester);
          await settle(tester);

          expect(
            (
              pill: inPanel(
                find.text('Answered · on its way'),
              ).evaluate().length,
              foot: inFoot(find.text('On its way')).evaluate().length,
              words: saidInThread('As today.').evaluate().length,
            ),
            (pill: 1, foot: 1, words: 1),
          );
        },
      );

      testWidgets('when it starts again with the server there, '
          'then the server holds the one answer, of A, with its words.', (
        tester,
      ) async {
        await answerAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          [
            for (final (_, entry) in backend.decided)
              (entry.kind, entry.options.join(', '), entry.text),
          ],
          [(DecisionEntryKind.answer, 'A', 'As today.')],
        );
        expect(backend.noteSendIds.toSet(), hasLength(1));
      });
    },
  );

  group(
    'Given "Check the margins." noted on P8 with the server out of reach, and Ruddr closed on it, "Keep the small margin." begun there since on another device,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;
      final box = DraftPlace.decision(DecisionsPage.p8.id);

      setUp(() {
        backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
        sends = SendsOnDevice();
      });

      Future<void> show(WidgetTester tester) => showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: sends),
      );

      testWidgets(
        'when Ruddr starts again, and the note goes before the server tells what your boxes hold, '
        'then the server has the note, and still holds what was begun.',
        (tester) async {
          await show(tester);
          await writeInDecision(tester, 'Check the margins.');
          await tester.pump(draftPause);
          await deliver(tester);
          cutOff(backend);
          await deliver(tester);
          await tester.tap(footSend);
          await deliver(tester);
          await closeWindow(tester);
          backend.boxDrafts.write(
            box,
            const BoxDraft(text: 'Keep the small margin.'),
          );
          final tells = Completer<void>();
          backend.boxDrafts.watchesWait = tells.future;
          reachAgain(backend);

          await show(tester);
          await deliver(tester);
          await settle(tester);
          final noted = [for (final (_, entry) in backend.decided) entry.text];
          tells.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              noted: noted.join(' | '),
              held: backend.boxDrafts.heldAt(box)?.text,
            ),
            (noted: 'Check the margins.', held: 'Keep the small margin.'),
          );
        },
      );
    },
  );

  group(
    'Given P8 answered with A, simplify picked in its words, with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = DecisionsPage.backend()
          ..shortcuts = {DecisionsPage.p8.chat: ShortcutsPage.claudeLists};
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        frame: FakeFrame(),
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> answerAndClose(WidgetTester tester) async {
        await open(tester);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await pickIn(tester, decisionWords, r'Prefer it after $simp');
        cutOff(backend);
        await pressIn(tester, LogicalKeyboardKey.enter);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server there, '
          'then the answer goes with the pick where it stands.', (
        tester,
      ) async {
        await answerAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        final answer = backend.decided.single.$2;
        expect(
          sentAs(answer.text, answer.chips),
          'Prefer it after {skill simplify} ',
        );
      });

      testWidgets(
        'when it starts again with the server there, whose agent lists simplify no more, '
        'then the answer goes with the pick as the words it is.',
        (tester) async {
          await answerAndClose(tester);
          backend.shortcuts = {
            DecisionsPage.p8.chat: const ChatShortcuts(agent: AgentKind.claude),
          };
          reachAgain(backend);

          await open(tester);
          await settle(tester);

          final answer = backend.decided.single.$2;
          expect(
            sentAs(answer.text, answer.chips),
            r'Prefer it after $simplify',
          );
        },
      );
    },
  );

  group(
    "Given Done clicked on Observações's screen check in its chat with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showObservacoes(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> clickDoneAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.tap(cardDone);
        await settle(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then its card reads Done, on its way.', (tester) async {
        await clickDoneAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(
          (
            onItsWay: saidOnCard('Done · on its way'),
            done: cardDone.evaluate().length,
          ),
          (onItsWay: 1, done: 0),
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server took the one answer.', (tester) async {
        await clickDoneAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(takenFor(backend, DecisionsPage.screenCheck.id), 1);
      });

      testWidgets(
        'when it starts again with the server there, which refuses it as settled meanwhile, '
        'then its card takes Done again, and says why.',
        (tester) async {
          await clickDoneAndClose(tester);
          backend.refusals[DecisionsPage.screenCheck.id] =
              'C1 is settled already';
          reachAgain(backend);

          await open(tester);
          await settle(tester);

          expect(
            (
              done: cardDone.evaluate().length,
              why: saidOnCard('Not sent · C1 is settled already'),
            ),
            (done: 1, why: 1),
          );
        },
      );

      testWidgets(
        'when it starts again a day later with the server there, '
        'then the server took no answer, and its card says that it waited over a day.',
        (tester) async {
          await clickDoneAndClose(tester);
          sends.waitADay();
          reachAgain(backend);

          await open(tester);
          await settle(tester);

          expect(
            (
              taken: takenFor(backend, DecisionsPage.screenCheck.id),
              why: saidOnCard('Not sent · It waited over a day.'),
            ),
            (taken: 0, why: 1),
          );
        },
      );
    },
  );

  group(
    'Given "Which build is it on?" sent on Observações\'s screen check with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = DecisionsPage.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showDecision(
        tester,
        backend,
        DecisionsPage.screenCheck.id,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> noteAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await writeInDecision(tester, 'Which build is it on?');
        await clickFoot(tester, 'Send');
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with the server still out of reach, '
        "then the words stand at its thread's foot, dimmed as on their way.",
        (tester) async {
          await noteAndClose(tester);

          await open(tester);
          await settle(tester);

          expect(
            drawnAt(
              tester,
              inThread(find.textContaining('Which build is it on?')),
            ),
            PendingDim.dim,
          );
        },
      );

      testWidgets('when it starts again with the server there, '
          'then the server holds the one note, and its thread shows it once.', (
        tester,
      ) async {
        await noteAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          (
            notes: [for (final (_, entry) in backend.decided) entry.text],
            shown: inThread(
              find.textContaining('Which build is it on?'),
            ).evaluate().length,
          ).toString(),
          (notes: ['Which build is it on?'], shown: 1).toString(),
        );
      });

      testWidgets(
        'when it starts again with the server still out of reach, "And on the phone?" is written in its box, and the server is back, '
        'then the server holds the note, and still "And on the phone?" as your draft.',
        (tester) async {
          await noteAndClose(tester);
          await open(tester);
          await settle(tester);

          await writeInDecision(tester, 'And on the phone?');
          await tester.pump(const Duration(seconds: 2));
          reachAgain(backend);
          await settle(tester);
          await tester.pump(const Duration(seconds: 2));

          expect(
            (
              notes: [
                for (final (_, entry) in backend.decided) entry.text,
              ].join(' / '),
              draft: backend.boxDrafts
                  .heldAt(DraftPlace.decision(DecisionsPage.screenCheck.id))
                  ?.text,
            ),
            (notes: 'Which build is it on?', draft: 'And on the phone?'),
          );
        },
      );

      testWidgets(
        'when it starts again with the server there, which refuses it as the check settled meanwhile, '
        'then the words are back in its box, saying why.',
        (tester) async {
          await noteAndClose(tester);
          reachAgain(backend);
          backend.refusals[DecisionsPage.screenCheck.id] =
              'C1 is settled already';

          await open(tester);
          await settle(tester);

          expect(
            (
              box: tester.widget<EditableText>(decisionWords).controller.text,
              why: inFoot(
                find.text('Not sent · C1 is settled already'),
              ).evaluate().length,
            ),
            (box: 'Which build is it on?', why: 1),
          );
        },
      );
    },
  );

  group(
    "Given your waiting note on P9's option A edited to \"Would it keep its size?\" with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          webWith(),
          frame: FakeFrame(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openP9(tester);
      }

      Future<void> editAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await editWaitingTo(
          tester,
          inThread(find.text(PagesPage.p9Note.text!)),
          'Would it keep its size?',
        );
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then the note reads its new words.', (tester) async {
        await editAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(
          (
            now: inThread(
              find.text('Would it keep its size?'),
            ).evaluate().length,
            before: inThread(
              find.text(PagesPage.p9Note.text!),
            ).evaluate().length,
          ),
          (now: 1, before: 0),
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server took the one edit.', (tester) async {
        await editAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          [for (final (_, _, words) in backend.decisionNotesEdited) words],
          ['Would it keep its size?'],
        );
      });

      testWidgets(
        'when it starts again with the server there, and another device edits it to "Would it keep its place?", '
        'then the note reads those words.',
        (tester) async {
          await editAndClose(tester);
          reachAgain(backend);
          await open(tester);
          await settle(tester);

          await backend.editDecisionNote(
            PagesPage.p9.id,
            PagesPage.p9Note.id!,
            'Would it keep its place?',
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (
              now: inThread(
                find.text('Would it keep its place?'),
              ).evaluate().length,
              before: inThread(
                find.text('Would it keep its size?'),
              ).evaluate().length,
            ),
            (now: 1, before: 0),
          );
        },
      );
    },
  );

  group(
    "Given \"Too hard for real projects?\" noted on the decisions page's P7 with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PagesPage.backend();
        sends = SendsOnDevice();
      });

      Future<FakePageWeb> open(WidgetTester tester) async {
        final web = FakePageWeb();
        await startWithPage(
          tester,
          backend,
          web,
          overrides: cutOffStart(backend, sends: sends),
        );
        return web;
      }

      Future<void> noteAndClose(WidgetTester tester) async {
        final web = await open(tester);
        await openPageIn(tester);
        cutOff(backend);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await sendNote(tester, 'Too hard for real projects?');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then the note stands on its page, dimmed as on its way.', (
        tester,
      ) async {
        await noteAndClose(tester);

        await open(tester);
        await openPageIn(
          tester,
          shows: PageNoteShows('going:${backend.noteSendIds.last}'),
        );

        expect(
          drawnAt(tester, wordsIn('Too hard for real projects?')),
          PendingDim.dim,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server holds the one note, and its thread shows it once.', (
        tester,
      ) async {
        await noteAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);
        await openPageIn(
          tester,
          shows: PageNoteShows(backend.pageNotes.last.$2.id!),
        );

        expect(
          (
            notes: [for (final (_, entry) in backend.pageNotes) entry.words],
            shown: threadWordsIn(
              'Too hard for real projects?',
            ).evaluate().length,
          ).toString(),
          (notes: ['Too hard for real projects?'], shown: 1).toString(),
        );
      });

      testWidgets(
        'when it was sent once the server had it as your draft, and Ruddr starts again on the page with the server there, '
        "then no new note's card stands open on it.",
        (tester) async {
          final web = await open(tester);
          await openPageIn(tester);
          web.shown.tell(ruleClicked());
          await letPageSettle(tester);
          await tester.enterText(pageWords, 'Too hard for real projects?');
          await tester.pump(const Duration(seconds: 2));
          final drafted = backend.boxDrafts.held.length;
          cutOff(backend);
          await tester.tap(pageSend);
          await letPageSettle(tester);
          await closeWindow(tester);
          reachAgain(backend);

          await open(tester);
          await openPageIn(tester);
          await settle(tester);

          expect(
            (
              drafted: drafted,
              cards: newNoteCard.evaluate().length,
              notes: backend.pageNotes.length,
            ),
            (drafted: 1, cards: 0, notes: 1),
          );
        },
      );
    },
  );

  group(
    'Given "Keep the App tab as it is" sent in the answered note\'s thread on v2 with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openPageIn(tester, shows: const PageNoteShows('n1'));
      }

      Future<void> replyAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.enterText(pageWords, 'Keep the App tab as it is');
        await tester.pump();
        await tester.tap(pageSend);
        await letPageSettle(tester);
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with the server still out of reach, '
        "then the words stand at its thread's foot, dimmed as on their way.",
        (tester) async {
          await replyAndClose(tester);

          await open(tester);

          expect(
            drawnAt(tester, threadWordsIn('Keep the App tab as it is')),
            PendingDim.dim,
          );
        },
      );

      testWidgets('when it starts again with the server there, '
          'then the server holds the one reply, in that note.', (tester) async {
        await replyAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          [
            for (final (_, entry) in backend.pageNotes)
              (entry.kind, entry.note, entry.words),
          ],
          [(PageEntryKind.write, 'n1', 'Keep the App tab as it is')],
        );
      });
    },
  );

  group(
    'Given your waiting note n4 on the decisions page edited to "Only who opened it." with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          webWith(),
          frame: FakeFrame(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      }

      Future<void> editAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await editWaitingTo(
          tester,
          wordsIn(PagesPage.n4.words!),
          'Only who opened it.',
        );
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then the note reads its new words.', (tester) async {
        await editAndClose(tester);

        await open(tester);

        expect(
          (
            now: wordsIn('Only who opened it.').evaluate().length,
            before: wordsIn(PagesPage.n4.words!).evaluate().length,
          ),
          (now: 1, before: 0),
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server took the one edit.', (tester) async {
        await editAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          [
            for (final (_, note, words) in backend.pageNotesEdited)
              (note, words),
          ],
          [('n4', 'Only who opened it.')],
        );
      });

      testWidgets(
        'when it starts again with the server there, and another device edits it to "Only its reader.", '
        'then the note reads those words.',
        (tester) async {
          await editAndClose(tester);
          reachAgain(backend);
          await open(tester);

          final (page, note, _) = backend.pageNotesEdited.single;
          await backend.editPageNote(page, note, 'Only its reader.');
          await deliver(tester);
          await settle(tester);

          expect(
            (
              now: wordsIn('Only its reader.').evaluate().length,
              before: wordsIn('Only who opened it.').evaluate().length,
            ),
            (now: 1, before: 0),
          );
        },
      );
    },
  );

  group(
    "Given n4 on the decisions page resolved from its card with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = marginBackend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          marginWeb(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      Future<void> resolveAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.tap(n4Card);
        await letPageSettle(tester);
        await tester.tap(resolveOf(n4Card));
        await letPageSettle(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then n4 isn't among the margin's open threads.", (tester) async {
        await resolveAndClose(tester);

        await open(tester);

        expect(n4Card, findsNothing);
      });

      testWidgets('when it starts again with the server there, '
          'then the server resolved n4 once.', (tester) async {
        await resolveAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(backend.pageNotesResolved, [(PagesPage.id, 'n4')]);
      });
    },
  );

  group(
    "Given tvaldez's thread on GitHub, with no note of yours in it, resolved here with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          // Past tvaldez's comment, which would open it again.
          clock: drawingClock(DateTime(2026, 11, 23, 15)),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
      }

      Future<void> resolveAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await openGitHubThread(tester);
        await restOn(tester, inGitHubCard(find.text('Lines 42–43')));
        await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
        await letPageSettle(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then its row stands under Resolved in the list's Threads.", (
        tester,
      ) async {
        await resolveAndClose(tester);

        await open(tester);
        await showThreads(tester);

        expect(
          (
            resolved: reviewListed(tester).contains('RESOLVED'),
            waiting: reviewListed(tester).contains('WAITING ON YOU'),
          ),
          (resolved: true, waiting: false),
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server resolved it once.', (tester) async {
        await resolveAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(backend.reviewThreadsResolved, [(ReviewPage.id, 501)]);
      });
    },
  );

  group(
    "Given a draft asked with \"Say it keeps nothing\" in your note in tvaldez's thread on GitHub with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend(thread: [yourGitHubNote]);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
      }

      Future<void> askAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await askDraftWith(tester, 'Say it keeps nothing');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then the words stand in its thread, dimmed as on their way.", (
        tester,
      ) async {
        await askAndClose(tester);

        await open(tester);

        expect(
          drawnAt(
            tester,
            inTalkCard(
              find.textContaining('Say it keeps nothing', findRichText: true),
            ),
          ),
          PendingDim.dim,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then your note holds the one ask.', (tester) async {
        await askAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          [
            for (final (_, entry) in backend.pageNotes)
              (entry.note, entry.asksDraft, entry.words),
          ],
          [('n4', true, 'Say it keeps nothing')],
        );
      });
    },
  );

  group(
    "Given PR #212's review, tvaldez's thread on GitHub open whole, and the server out of reach,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
      }

      Finder drafted() => inPending(
        gitHubCard,
        find.textContaining('It keeps nothing.', findRichText: true),
      );

      testWidgets(
        'when "It keeps nothing." is sent from its box, '
        "then your comment stands under tvaldez's at once, before the server has it.",
        (tester) async {
          await open(tester);
          cutOff(backend);

          await sendIn(tester, gitHubCard, 'It keeps nothing.');

          expect(
            (
              shown: drafted().evaluate().length,
              had: backend.reviewComments.length,
            ),
            (shown: 1, had: 0),
          );
        },
      );

      testWidgets(
        'when "It keeps nothing." is sent from its box, and Ruddr closed and started again, '
        "then your comment still stands under tvaldez's, dimmed as on its way.",
        (tester) async {
          await open(tester);
          cutOff(backend);
          await sendIn(tester, gitHubCard, 'It keeps nothing.');
          await closeWindow(tester);

          await open(tester);

          expect(drawnAt(tester, drafted()), PendingDim.dim);
        },
      );

      testWidgets(
        'when "It keeps nothing." is sent from its box, and Ruddr closed and started again with the server there, '
        'then the server took the one Comment.',
        (tester) async {
          await open(tester);
          cutOff(backend);
          await sendIn(tester, gitHubCard, 'It keeps nothing.');
          await closeWindow(tester);
          reachAgain(backend);

          await open(tester);

          expect(backend.reviewComments, [
            (ReviewPage.id, 501, 'It keeps nothing.'),
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, \"Keep it once.\" sent for GitHub from the box Comment opens over your note on the picker's lines 42 to 43 with the server out of reach, Ruddr closed on it, and a draft of its agent's taken there since, "
    'when it starts again with the server there, '
    'then the server holds your comment under that draft, a blank line between (A620; thread-apart/p1 A).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note],
        github: PullReview.githubOf(threads: const []),
      );
      final sends = SendsOnDevice();
      Future<void> open() async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
      }

      await open();
      await commentOver(tester, reviewCode);
      cutOff(backend);
      await sendIn(tester, gitHubCard, 'Keep it once.');
      await closeWindow(tester);
      reachAgain(backend);
      backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');

      await open();

      expect(
        backend.reviewDrafts.last.$2.words,
        'It returns early.\n\nKeep it once.',
      );
    },
  );

  group(
    "Given your review's summary on PR #212, which its agent drafted, edited to \"The pick reads well.\" with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend(
          thread: [PullReview.summaryAsked, PullReview.summaryDrafted],
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewExpanded(tester);
        await openConversation(tester);
      }

      Future<void> editAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await editSummaryTo(tester, 'The pick reads well.');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then the summary reads your words, dimmed as on their way.', (
        tester,
      ) async {
        await editAndClose(tester);

        await open(tester);

        expect(
          drawnAt(
            tester,
            yourReviewCard(
              find.textContaining('The pick reads well.', findRichText: true),
            ),
          ),
          PendingDim.dim,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server holds your words as its draft, sent under one id.', (
        tester,
      ) async {
        await editAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          (
            drafts: [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.kind, entry.words, entry.byYou),
            ],
            ids: backend.noteSendIds.toSet().length,
          ).toString(),
          (
            drafts: [(PageEntryKind.draft, 'The pick reads well.', true)],
            ids: 1,
          ).toString(),
        );
      });
    },
  );

  group(
    'Given "Why here?" noted on line 42 of a review with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = ReviewPage.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewExpanded(tester);
      }

      Future<void> noteAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await sendNoteOnLine42(tester, 'Why here?');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then the note stands on its line.', (tester) async {
        await noteAndClose(tester);

        await open(tester);

        expect(
          inReviewCode(find.textContaining('Why here?', findRichText: true)),
          findsOneWidget,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server holds the one note, on line 42.', (tester) async {
        await noteAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          [
            for (final (_, entry) in backend.pageNotes)
              (entry.path, entry.words),
          ],
          [('${ReviewPage.picker}:42', 'Why here?')],
        );
      });
    },
  );

  group(
    "Given PR #212's review open on picker.dart, no note on its line 44, and the server out of reach,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
      }

      testWidgets(
        'when a draft is asked on line 44 with "Keep it once.", and Ruddr closed and started again with the server there, '
        'then the server took the one ask, on line 44.',
        (tester) async {
          await open(tester);
          cutOff(backend);
          await ctrlClick(tester, line44);
          await writeInNewNote(tester, 'Keep it once.');
          await clickInNewNote(tester, DraftCommentChip.label);
          await closeWindow(tester);
          reachAgain(backend);

          await open(tester);

          expect(
            [
              for (final (_, path, _, words) in backend.reviewLineDrafts)
                (path, words),
            ],
            [('${ReviewPage.picker}:44', 'Keep it once.')],
          );
        },
      );

      testWidgets(
        'when a review is started with "Keep it once." on line 44, and Ruddr closed and started again with the server there, '
        'then the server took the one comment, waiting for Post.',
        (tester) async {
          await open(tester);
          cutOff(backend);
          await ctrlClick(tester, line44);
          await clickInNewNote(tester, BoxSwitch.commentLabel);
          await writeInNewNote(tester, 'Keep it once.');
          await clickInNewNote(tester, 'Start a review');
          await closeWindow(tester);
          reachAgain(backend);

          await open(tester);

          expect(
            [
              for (final (_, path, _, words, :now)
                  in backend.reviewLineComments)
                (path, words, now),
            ],
            [('${ReviewPage.picker}:44', 'Keep it once.', false)],
          );
        },
      );
    },
  );
}
