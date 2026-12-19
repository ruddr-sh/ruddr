import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../shell/page_answers_test.dart'
    show actionOf, anyEdit, drawnWords, editBox, p9A, p9Answered, p9Of;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_notes_test.dart' show inSendNotes, sendNotes;
import '../shell/page_pane_test.dart' show threadOn;
import '../support/app.dart';
import '../support/focus.dart' show countsOn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' as phone;
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;

// A page's answers waiting with its notes on the phone (S136): your answer
// to its question, given with its screen's Choose, waits for the sheet's
// Send notes, counted with them, yours to change or take back meanwhile;
// and a note that waits edited in the box it was written in, Edit beside
// Delete where a tap shows them.

/// Starts the app on the phone on [backend], its pages drawn where the
/// phone has them.
Future<void> startOnPhone(WidgetTester tester, FakeBackend backend) =>
    startPhoneWithPage(tester, backend, webWith(n4: n4OnPhone, n1: n1OnPhone));

/// Opens P9's screen, swipes to its option [option], [pages] pages on,
/// taps its Choose and then the answer sheet's Answer, and lets the server
/// take it.
Future<void> answerP9(
  WidgetTester tester, {
  required String option,
  required int pages,
}) async {
  await phone.openPhoneDecision(tester, PagesPage.p9.id);
  await phone.chooseOn(tester, option: option, pages: pages);
  await phone.tapAndSettle(tester, phone.inSheet(find.text('Answer')));
}

/// Opens Design pages, taps the page's card's Open page and its ‹ Threads,
/// which takes the sheet to the page's threads.
Future<void> openPageSheet(WidgetTester tester) async {
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// Opens Design pages and taps the page's card's Open page, which opens
/// the page at P9, whole in the sheet.
Future<void> openP9InItsSheet(WidgetTester tester) async {
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

/// Picks the option titled [title] of the question whole in the page's
/// sheet, then its Answer [option], and waits out what that moves.
Future<void> answerInSheet(
  WidgetTester tester, {
  required String title,
  required String option,
}) async {
  final picked = inSheet(find.text(title));
  await tester.ensureVisible(picked);
  await tester.tap(picked);
  await settle(tester);
  await phone.tapAndSettle(tester, inSheet(find.text('Answer $option')));
}

/// Opens the page's sheet, taps n4's row and n4's words, which shows its
/// Edit and Delete, and taps its Edit.
Future<void> editN4(WidgetTester tester) async {
  await openPageSheet(tester);
  await tester.tap(n4Row);
  await letPageSettle(tester);
  final words = find.descendant(
    of: threadOn(PagesPage.n4.text!),
    matching: find.textContaining(PagesPage.n4.words!),
  );
  await tester.tap(words);
  await letPageSettle(tester);
  await tester.tap(actionOf(words, 'Edit'));
  await letPageSettle(tester);
}

/// [what] on P9's screen, brought into sight and tapped, which shows its
/// Edit and Delete while it waits.
Future<void> tapOnP9(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await settle(tester);
  await phone.tapAndSettle(tester, what);
}

/// The button [label] at the foot of P9's screen.
Finder p9Button(String label) =>
    phone.onDecision(find.widgetWithText(Button, label));

/// Opens P9's screen, ticks its options A and B on their pages, then taps
/// Answer and the answer sheet's Answer, and lets the server take it.
Future<void> answerP9WithAB(WidgetTester tester) async {
  await phone.openPhoneDecision(tester, PagesPage.p9.id);
  await phone.swipeLeft(tester);
  await phone.tapAndSettle(tester, p9Button('Tick A'));
  await phone.swipeLeft(tester);
  await phone.tapAndSettle(tester, p9Button('Tick B'));
  await phone.tapAndSettle(tester, p9Button('Answer'));
  await phone.tapAndSettle(tester, phone.inSheet(find.text('Answer')));
}

/// What [finder] finds in P9's screen's thread.
Finder inP9Thread(Finder finder) => phone.onDecision(
  find.descendant(of: find.byType(DecisionThread), matching: finder),
);

/// The Send of the box your words that wait are edited in.
Finder get editSend => find.descendant(
  of: find.byType(NoteEditBox),
  matching: find.byType(SendButton),
);

void main() {
  readsSemantics();

  group(
    'Given the decisions page going together on the phone, n4 and your write in it, n5, waiting, and P9 open on it waiting on you, the newest in Design pages,',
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
        "when you open the page from its card and answer P9 with A in its sheet, "
        "then the sheet's list has Send notes counting 3, and P9 waits for Send notes, kept with the notes.",
        (tester) async {
          await startOnPhone(tester, backend);
          await openP9InItsSheet(tester);

          await answerInSheet(tester, title: p9A, option: 'A');

          expect(inSheet(inSendNotes('3')), findsOneWidget);
          expect(backend.answeredWithNotes, [PagesPage.p9.id]);
          expect(p9Of(backend).answerWaits, isTrue);
        },
      );

      testWidgets(
        "when you open the page from its card, answer P9 with A in its sheet and tap the sheet's Send notes, "
        'then the three go, P9 waiting on Design pages with A.',
        (tester) async {
          await startOnPhone(tester, backend);
          await openP9InItsSheet(tester);
          await answerInSheet(tester, title: p9A, option: 'A');

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
          expect(p9Answered(backend), ['A']);
          expect(p9Of(backend).onAgent, isTrue);
        },
      );

      testWidgets(
        'when you answer P9 with A on its screen, and again with B, '
        'then its thread holds your answer B alone, waiting, the server keeping B in place of A.',
        (tester) async {
          await startOnPhone(tester, backend);
          await answerP9(tester, option: 'A', pages: 1);

          await answerP9(tester, option: 'B', pages: 2);
          await phone.openPhoneDecision(tester, PagesPage.p9.id);

          expect(
            (
              a: inP9Thread(find.text('answered A')).evaluate().length,
              b: inP9Thread(find.text('answered B')).evaluate().length,
              waits: inP9Thread(
                find.text(WaitingToSend.line),
              ).evaluate().length,
            ),
            (a: 0, b: 1, waits: 1),
          );
          expect(p9Answered(backend), ['B']);
        },
      );

      testWidgets(
        "when you answer P9 with A on its screen, open it again and tap your answer and its Delete, "
        'then the server takes it back, and P9 waits on you again.',
        (tester) async {
          await startOnPhone(tester, backend);
          await answerP9(tester, option: 'A', pages: 1);
          await phone.openPhoneDecision(tester, PagesPage.p9.id);
          await tapOnP9(tester, inP9Thread(find.text('answered A')));

          await phone.tapAndSettle(
            tester,
            actionOf(inP9Thread(find.text('answered A')), 'Delete'),
          );

          expect(backend.decisionNotesDeleted, [(PagesPage.p9.id, 'n2')]);
          expect(p9Of(backend).onYou, isTrue);
        },
      );

      testWidgets(
        "when you answer P9 with A on its screen, and Android's Back then takes you back to Home, "
        "then Design pages' row on Home no longer counts it, beside P8, where it did before.",
        (tester) async {
          await startOnPhone(tester, backend);
          final before = countsOn(tester, 'Design pages');

          await answerP9(tester, option: 'A', pages: 1);
          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(
            (before: before, after: countsOn(tester, 'Design pages')),
            (before: 'gold 2', after: 'gold 1'),
          );
        },
      );

      testWidgets(
        "when you open the page's sheet, tap n4's row, n4's words and its Edit, change them to Only who opened it. and tap Send, "
        'then the server keeps them, and n4 reads them, still waiting.',
        (tester) async {
          await startOnPhone(tester, backend);
          await editN4(tester);

          await tester.enterText(editBox, 'Only who opened it.');
          await tester.pump();
          await tester.tap(editSend);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, [
            (PagesPage.id, 'n4', 'Only who opened it.'),
          ]);
          expect(
            (
              box: editBox.evaluate().length,
              reads: drawnWords('Only who opened it.').evaluate().length,
              old: drawnWords(PagesPage.n4.words!).evaluate().length,
            ),
            (box: 0, reads: 1, old: 0),
          );
        },
      );
    },
  );

  group(
    'Given the decisions page going together on the phone, n4 and your write in it, n5, waiting, P9 open on it, and the server refusing your edits as connection changed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        )..pageRefusals[PagesPage.id] = 'connection changed',
      );

      testWidgets(
        "when you edit n4 in the page's sheet to Only who opened it., tap Send while the server is slow to answer, and it answers, "
        'then its box still holds Only who opened it., saying why it was not kept.',
        (tester) async {
          await startOnPhone(tester, backend);
          await editN4(tester);
          await tester.enterText(editBox, 'Only who opened it.');
          await tester.pump();

          // Made here, in the test's own zone, which its frames run.
          final slow = Completer<void>();
          backend.notedAfter = slow.future;
          await tester.tap(editSend);
          await letPageSettle(tester);
          slow.complete();
          await letPageSettle(tester);

          expect(
            tester.widget<EditableText>(editBox).controller.text,
            'Only who opened it.',
          );
          expect(find.text('Not kept: connection changed'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given the decisions page going together on the phone, P9 open on it with your note on its option A waiting, n2, after n1 it came from, sent,',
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
        'when you open P9, tap your note and its Edit, change it to Would it keep its size? and tap Send, '
        "then the server keeps them, and P9's thread reads them.",
        (tester) async {
          await startOnPhone(tester, backend);
          await phone.openPhoneDecision(tester, PagesPage.p9.id);
          final note = inP9Thread(find.text(PagesPage.p9Note.text!));
          await tapOnP9(tester, note);
          await phone.tapAndSettle(tester, actionOf(note, 'Edit'));

          await tester.enterText(editBox, 'Would it keep its size?');
          await tester.pump();
          await phone.tapAndSettle(tester, editSend);

          expect(backend.decisionNotesEdited, [
            (PagesPage.p9.id, 'n2', 'Would it keep its size?'),
          ]);
          expect(
            inP9Thread(drawnWords('Would it keep its size?')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you open P9 and tap n1, sent, '
          'then it shows no Edit.', (tester) async {
        await startOnPhone(tester, backend);
        await phone.openPhoneDecision(tester, PagesPage.p9.id);

        await tapOnP9(
          tester,
          inP9Thread(find.textContaining(PagesPage.note.words!)).first,
        );

        expect(anyEdit.hitTestable(), findsNothing);
      });
    },
  );

  group(
    'Given the decisions page going at once on the phone, P9 open on it waiting on you,',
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
        'when you answer P9 with A on its screen, '
        'then it goes at once, not with the notes: P9 waits on Design pages with A.',
        (tester) async {
          await startOnPhone(tester, backend);

          await answerP9(tester, option: 'A', pages: 1);

          expect(backend.answeredWithNotes, isEmpty);
          expect(p9Answered(backend), ['A']);
          expect(p9Of(backend).onAgent, isTrue);
        },
      );
    },
  );

  group(
    'Given the decisions page going together on the phone, P9 of several choices open on it waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9Several],
        ),
      );

      testWidgets(
        'when you answer P9 with A and B on its screen, open it again and swipe to A, '
        'then A reads Ticked, with no Answer beside it.',
        (tester) async {
          await startOnPhone(tester, backend);
          await answerP9WithAB(tester);
          await phone.openPhoneDecision(tester, PagesPage.p9.id);

          await phone.swipeLeft(tester);

          expect(p9Button('Ticked'), findsOneWidget);
          expect(p9Button('Answer'), findsNothing);
        },
      );

      testWidgets(
        'when you answer P9 with A and B on its screen, open it again, swipe to A and tap its Ticked, '
        'then A reads Tick A, and Answer comes beside it for B alone.',
        (tester) async {
          await startOnPhone(tester, backend);
          await answerP9WithAB(tester);
          await phone.openPhoneDecision(tester, PagesPage.p9.id);
          await phone.swipeLeft(tester);

          await phone.tapAndSettle(tester, p9Button('Ticked'));

          expect(p9Button('Tick A'), findsOneWidget);
          expect(p9Button('Answer'), findsOneWidget);
        },
      );
    },
  );
}
