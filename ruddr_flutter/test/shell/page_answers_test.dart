import 'dart:async';

import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show agentPagesProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/focus.dart' show countsOn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'decision_passing_test.dart' show answerWith;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart'
    show inSendNotes, restOn, sendNotes, waitsLine, wordsIn;

// A page's answers waiting with its notes (S136; decisions.md, *An answer
// waits with them*): on a page whose notes go together, your answer to its
// question waits for Send notes, counted with them, yours to change or take
// back meanwhile, its question out of Needs you; and a note that waits
// edited in the box it was written in (*A note that waits can be edited*).

/// P9's options' titles, as its panel lists them.
const p9A = 'An overlay with its own instance';
const p9B = 'In the App tab';

/// Opens P9 in the side panel, as its row does, and lets it come.
Future<void> openP9(WidgetTester tester) async {
  openDecision(tester, PagesPage.p9.id);
  await tester.pump();
  await settle(tester);
}

/// P9's row as the backend has it now.
Decision p9Of(FakeBackend backend) =>
    backend.decisions.firstWhere((each) => each.id == PagesPage.p9.id);

/// The letters of the options P9's row holds as answered, none while it
/// holds no answer.
List<String> p9Answered(FakeBackend backend) => [
  for (final option in p9Of(backend).answered ?? const <TitledOption>[])
    option.id,
];

/// The icon [label], Edit or Delete, beside what [what] finds of yours
/// waiting, in the page or the panel, where it can be clicked.
Finder actionOf(Finder what, String label) => find
    .descendant(
      of: find.ancestor(of: what, matching: find.byType(WaitingToSend)).first,
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.label == label,
      ),
    )
    .first
    .hitTestable();

/// Any Edit, wherever it is drawn.
Finder get anyEdit => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Edit',
);

/// The box your words that wait are edited in.
Finder get editBox => find.descendant(
  of: find.byType(NoteEditBox),
  matching: find.byType(EditableText),
);

/// Your words [words] as they are drawn, past the box they're edited in.
Finder drawnWords(String words) => find.descendant(
  of: find.byType(WaitingToSend),
  matching: find.textContaining(words, findRichText: true),
  skipOffstage: false,
);

/// P9's options' labels in its panel, as its options read them.
const p9ALabel = 'A. $p9A';
const p9BLabel = 'B. $p9B';

/// P9's options in the panel, A then B, as they read picked or not.
List<SemanticsNode> p9Options(WidgetTester tester) => [
  for (final label in [p9ALabel, p9BLabel])
    tester.getSemantics(optionOf(label)),
];

/// Matches an option that reads picked, or ticked, with [picked], else
/// one that doesn't.
Matcher pickedAs(bool picked) => isSemantics(isChecked: picked);

/// Clicks the panel's options titled [titles], then Answer [options].
Future<void> answerWithAll(
  WidgetTester tester, {
  required List<String> titles,
  required String options,
}) async {
  for (final title in titles) {
    await tester.tap(inPanel(find.text(title)));
    await settle(tester);
  }
  await clickFoot(tester, 'Answer $options');
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page going together beside Design pages, n4 and your write in it, n5, waiting, and P9 open on it waiting on you, the newest in Design pages,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [
            PagesPage.p9.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
          ],
        ),
      );

      testWidgets(
        'when P9 is answered with A in the panel, '
        "then the page's Send notes counts 3, and P9 waits for Send notes, kept with the notes, Design pages given nothing of it.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);

          await answerWith(tester, title: p9A, option: 'A');
          await openPageIn(tester);

          expect(inSendNotes('3'), findsOneWidget);
          expect(backend.answeredWithNotes, [PagesPage.p9.id]);
          expect(
            (
              waits: p9Of(backend).answerWaits,
              given: p9Of(backend).watchedUpTo,
            ),
            (waits: true, given: 1),
          );
        },
      );

      testWidgets(
        "when P9 is answered with A in the panel and the page's Send notes then clicked, "
        'then the three go, P9 waiting on Design pages with A, nothing left to send.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');
          await openPageIn(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
          expect(p9Answered(backend), ['A']);
          expect(
            (
              onAgent: p9Of(backend).onAgent,
              toSend: sendNotes.evaluate().length,
            ),
            (onAgent: true, toSend: 0),
          );
        },
      );

      testWidgets(
        "when P9 is answered with A in the panel, and with no connection the page's Send notes is clicked and P9 opened again, "
        'then P9 says its answer is on its way (A568).',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');
          await openPageIn(tester);
          backend
            ..pageActsAfter = Completer<void>().future
            ..loseServer(after: const Duration(seconds: 4));
          await deliver(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          await openP9(tester);

          expect(inPanel(find.text('Answered · on its way')), findsOneWidget);
        },
      );

      testWidgets(
        "when P9 is answered with A in the panel, the page's Send notes clicked and P9 opened again, "
        'then its answer reads as sent, with nothing waiting.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');
          await openPageIn(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          await openP9(tester);

          expect(
            (
              answer: inThread(find.text('answered A')).evaluate().length,
              waits: inThread(find.text(WaitingToSend.line)).evaluate().length,
            ),
            (answer: 1, waits: 0),
          );
        },
      );

      testWidgets(
        'when P9 is answered with A in the panel, opened again and answered with B, '
        'then its thread holds your answer B alone, waiting, the server keeping B in place of A.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');

          await openP9(tester);
          await answerWith(tester, title: p9B, option: 'B');
          await openP9(tester);

          expect(
            (
              a: inThread(find.text('answered A')).evaluate().length,
              b: inThread(find.text('answered B')).evaluate().length,
              waits: inThread(find.text(WaitingToSend.line)).evaluate().length,
            ),
            (a: 0, b: 1, waits: 1),
          );
          expect(p9Answered(backend), ['B']);
        },
      );

      testWidgets(
        "when P9 is answered with A in the panel, opened again and its answer's Delete clicked, "
        'then the server takes it back, and P9 waits on you again, its thread holding no answer.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');
          await openP9(tester);
          await restOn(tester, inThread(find.text('answered A')));

          await tester.tap(
            actionOf(inThread(find.text('answered A')), 'Delete'),
          );
          await letPageSettle(tester);

          expect(backend.decisionNotesDeleted, [(PagesPage.p9.id, 'n2')]);
          expect(
            (
              onYou: p9Of(backend).onYou,
              answer: inThread(find.text('answered A')).evaluate().length,
            ),
            (onYou: true, answer: 0),
          );
        },
      );

      testWidgets(
        'when P9 is answered with A in the panel, '
        "then Design pages' row no longer counts it, beside P8, where it did before.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          final before = countsOn(tester, 'Design pages');
          await openP9(tester);

          await answerWith(tester, title: p9A, option: 'A');
          await letPageSettle(tester);

          expect(
            (before: before, after: countsOn(tester, 'Design pages')),
            (before: 'gold 2', after: 'gold 1'),
          );
        },
      );

      testWidgets(
        "when n4's Edit is clicked given the window, its words changed to Only who opened it. and Enter pressed, "
        'then the server keeps them, and n4 reads them, still waiting.',
        (tester) async {
          // Enter sends from a desktop's keyboard: in a desktop window.
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          await restOn(tester, wordsIn(PagesPage.n4.words!));
          await tester.tap(actionOf(wordsIn(PagesPage.n4.words!), 'Edit'));
          await letPageSettle(tester);

          await tester.enterText(editBox, 'Only who opened it.');
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, [
            (PagesPage.id, 'n4', 'Only who opened it.'),
          ]);
          expect(
            (
              box: editBox.evaluate().length,
              reads: drawnWords('Only who opened it.').evaluate().length,
              old: drawnWords(PagesPage.n4.words!).evaluate().length,
              waits: waitsLine.evaluate().isNotEmpty,
            ),
            (box: 0, reads: 1, old: 0, waits: true),
          );
        },
      );

      testWidgets(
        "when n4's Edit is clicked given the window, its words changed to Only who opened it. and Escape pressed, "
        'then n4 reads its words as they were, the server asked nothing.',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          await restOn(tester, wordsIn(PagesPage.n4.words!));
          await tester.tap(actionOf(wordsIn(PagesPage.n4.words!), 'Edit'));
          await letPageSettle(tester);

          await tester.enterText(editBox, 'Only who opened it.');
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, isEmpty);
          expect(
            (
              box: editBox.evaluate().length,
              reads: drawnWords(PagesPage.n4.words!).evaluate().length,
            ),
            (box: 0, reads: 1),
          );
        },
      );

      testWidgets(
        'when n1 shows whole given the window and the pointer rests on its words, '
        'then it has no Edit, as it was sent.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n1'));

          await restOn(tester, wordsIn(PagesPage.note.words!));

          expect(anyEdit.hitTestable(), findsNothing);
        },
      );
    },
  );

  group(
    'Given the decisions page going together, P9 open on it with your note on its option A waiting, n2,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted),
      );

      testWidgets(
        "when P9 opens in the panel and your note's Edit is clicked, "
        'then what it is on and when still stand over the box its words are edited in (small-r5/p2 A).',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openP9(tester);
          final note = inThread(find.text(PagesPage.p9Note.text!));
          await tester.ensureVisible(note);
          await settle(tester);

          await restOn(tester, note);
          await tester.tap(actionOf(note, 'Edit'));
          await letPageSettle(tester);

          final box = tester.getRect(editBox);
          final on = tester.getRect(inThread(find.text('on A')));
          final when = tester.getRect(inThread(find.text('14:24')));
          expect(on.bottom, lessThanOrEqualTo(box.top));
          expect(when.bottom, lessThanOrEqualTo(box.top));
        },
      );

      testWidgets(
        "when P9 opens in the panel, your note's Edit is clicked, its words changed to Would it keep its size? and Enter pressed, "
        "then the server keeps them, and P9's thread reads them.",
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openP9(tester);
          final note = inThread(find.text(PagesPage.p9Note.text!));
          await tester.ensureVisible(note);
          await settle(tester);
          await restOn(tester, note);
          await tester.tap(actionOf(note, 'Edit'));
          await letPageSettle(tester);

          await tester.enterText(editBox, 'Would it keep its size?');
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.decisionNotesEdited, [
            (PagesPage.p9.id, 'n2', 'Would it keep its size?'),
          ]);
          expect(
            inThread(drawnWords('Would it keep its size?')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given the decisions page going together, P9 on it a check waiting on you,',
    () {
      late FakeBackend backend;

      setUp(() {
        final p9 = PagesPage.p9;
        final check = Decision(
          id: p9.id,
          project: p9.project,
          topic: p9.topic,
          code: p9.code,
          chat: p9.chat,
          state: DecisionState.waiting,
          kind: DecisionKind.check,
          latestVersion: 1,
          openedAt: p9.openedAt,
          pageAt: p9.pageAt,
          pageOn: p9.pageOn,
          fromNote: p9.fromNote,
          watchedUpTo: 1,
        );
        backend =
            PagesPage.backend(
              row: PagesPage.together,
              view: PagesPage.v1Talked,
              questions: [check],
            )..tellView(
              p9.id,
              // A check: its question and its context, and no options.
              DecisionView(
                version: 1,
                thread: PagesPage.p9View.thread,
                blocks: [
                  for (final block in PagesPage.p9View.blocks)
                    if (block.id == 'q' || block.id == 'ctx') block,
                ],
              ),
            );
      });

      testWidgets('when P9 opens in the panel and its Done is clicked, '
          'then the Done waits with the notes, and the field holds no Done.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());
        await openP9(tester);

        await clickFoot(tester, 'Done');
        await openP9(tester);

        expect(backend.answeredWithNotes, [PagesPage.p9.id]);
        expect(p9Of(backend).answerWaits, isTrue);
        expect(footButton('Done'), findsNothing);
      });

      testWidgets(
        'when P9 opens in the panel and its Done is clicked, the server holding it, '
        'then its Done stands as it gave it, taking no click, as every foot does (A426; L197).',
        (tester) async {
          holdAnswers(backend);
          await startWithPage(tester, backend, webWith());
          await openP9(tester);

          await clickFoot(tester, 'Done');

          expect(tester.widget<Button>(footButton('Done')).onPressed, isNull);
        },
      );

      testWidgets(
        'when P9 opens in the panel, its Done is clicked and it opens again, '
        "then its field's hint asks for a note alone, as the Done waits with the notes (L361).",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);

          await clickFoot(tester, 'Done');
          await openP9(tester);

          expect(
            inFoot(find.text('Write a note for Design pages')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given the decisions page going together beside Design pages, n4 and your write in it, n5, waiting, P9 open on it waiting on you, and the window's list of pages not come yet,",
    () {
      late FakeBackend backend;
      late StreamController<List<AgentPage>> pages;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        );
        pages = StreamController<List<AgentPage>>();
      });

      tearDown(() => pages.close());

      testWidgets(
        'when P9 opens in the panel, the list comes after, the page going together in it, and P9 is answered with A, '
        'then the answer waits with the notes, Design pages given nothing of it.',
        (tester) async {
          await startWithPage(
            tester,
            backend,
            webWith(),
            overrides: [agentPagesProvider.overrideWith((ref) => pages.stream)],
          );
          await openP9(tester);
          // It waits for its page, and stands on it once the list has it.
          pages.add([PagesPage.together]);
          await letPageSettle(tester);
          await answerWith(tester, title: p9A, option: 'A');

          expect(backend.answeredWithNotes, [PagesPage.p9.id]);
          expect(p9Of(backend).answerWaits, isTrue);
        },
      );
    },
  );

  group(
    'Given the decisions page going at once beside Design pages, P9 open on it waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.atOnce,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when P9 is answered with A in the panel, '
        'then it goes at once, not with the notes: P9 waits on Design pages with A.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);

          await answerWith(tester, title: p9A, option: 'A');

          expect(backend.answeredWithNotes, isEmpty);
          expect(p9Answered(backend), ['A']);
          expect(p9Of(backend).onAgent, isTrue);
        },
      );
    },
  );

  group(
    'Given the decisions page going together beside Design pages, P9 open on it waiting on you, its options in the panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when P9 is answered with A and opened again, '
        'then A shows picked and B not, as its thread says your answer A waits.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');

          await openP9(tester);

          expect(p9Options(tester), [pickedAs(true), pickedAs(false)]);
          expect(inThread(find.text('answered A')), findsOneWidget);
        },
      );

      testWidgets(
        'when P9 is answered with A and opened again, '
        "then its field's hint asks for a note to your answer, or another pick, not for a pick to answer (L361).",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');

          await openP9(tester);

          expect(
            (
              waiting: inFoot(
                find.text('Add a note to your answer, or pick again'),
              ).evaluate().length,
              unanswered: inFoot(
                find.text('Write a note for Design pages'),
              ).evaluate().length,
            ),
            (waiting: 1, unanswered: 0),
          );
        },
      );

      testWidgets('when P9 is answered with A, opened again and B clicked, '
          'then B shows picked in place of A, and the foot offers Answer B.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());
        await openP9(tester);
        await answerWith(tester, title: p9A, option: 'A');
        await openP9(tester);

        await tester.tap(inPanel(find.text(p9B)));
        await settle(tester);

        expect(p9Options(tester), [pickedAs(false), pickedAs(true)]);
        expect(footButton('Answer B'), findsOneWidget);
      });

      testWidgets(
        "when P9 is answered with A, the page's Send notes clicked, P9 opened again and B clicked, "
        'then B takes no pick, A keeping its tick, and the foot offers no Answer B.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWith(tester, title: p9A, option: 'A');
          await openPageIn(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);
          await openP9(tester);

          await tester.tap(inPanel(find.text(p9B)));
          await settle(tester);

          expect(p9Options(tester), [pickedAs(true), pickedAs(false)]);
          expect(footButton('Answer B'), findsNothing);
        },
      );
    },
  );

  group(
    'Given the decisions page going together beside Design pages, P9 of several choices open on it waiting on you, its options in the panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9Several],
        ),
      );

      testWidgets('when P9 is answered with A and B and opened again, '
          'then A and B both show ticked.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openP9(tester);
        await answerWithAll(tester, titles: [p9A, p9B], options: 'A, B');

        await openP9(tester);

        expect(p9Options(tester), [pickedAs(true), pickedAs(true)]);
      });

      testWidgets('when P9 is answered with A and B and opened again, '
          'then its foot offers its ↑ for a note, and no Answer none.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());
        await openP9(tester);
        await answerWithAll(tester, titles: [p9A, p9B], options: 'A, B');

        await openP9(tester);

        expect(
          (
            send: footSend.evaluate().length,
            none: footButton('Answer none').evaluate().length,
          ),
          (send: 1, none: 0),
        );
      });

      testWidgets(
        'when P9 is answered with A and B, opened again, both unticked and Answer none clicked, the server slow to take it, '
        'then Answer none stands as it gave it, and takes no click (L197).',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWithAll(tester, titles: [p9A, p9B], options: 'A, B');
          await openP9(tester);
          final takes = Completer<void>();
          addTearDown(takes.complete);
          backend.decidedAfter = takes.future;

          await tester.tap(inPanel(find.text(p9A)));
          await settle(tester);
          await tester.tap(inPanel(find.text(p9B)));
          await settle(tester);
          await tester.tap(footButton('Answer none'));
          await settle(tester);

          expect(
            tester.widget<Button>(footButton('Answer none')).onPressed,
            isNull,
          );
        },
      );

      testWidgets(
        'when P9 is answered with A and B, opened again, B clicked and Answer A clicked, '
        'then the server keeps A alone in place of A and B.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openP9(tester);
          await answerWithAll(tester, titles: [p9A, p9B], options: 'A, B');
          await openP9(tester);

          await tester.tap(inPanel(find.text(p9B)));
          await settle(tester);
          await clickFoot(tester, 'Answer A');
          await settle(tester);

          expect(p9Answered(backend), ['A']);
        },
      );
    },
  );
}
