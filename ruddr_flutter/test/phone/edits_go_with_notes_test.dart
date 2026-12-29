import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/page_answers_test.dart' show actionOf, drawnWords, editBox;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_notes_test.dart' show sendNotes;
import '../support/begun.dart' show heldIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' as phone;
import '../support/semantics.dart';
import 'page_answers_test.dart' show editN4, openP9InItsSheet, startOnPhone;
import 'page_notes_test.dart' show inSheet;

// Your notes go from the phone as you've just edited them (S136, L691).

void main() {
  readsSemantics();

  group(
    "Given n4 waiting for Send notes on the phone, its Edit open on Only who opened it., not kept yet, and the page's threads listed again,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        ),
      );

      Future<void> editAndLeave(WidgetTester tester) async {
        await startOnPhone(tester, backend);
        await editN4(tester);
        await tester.enterText(editBox, 'Only who opened it.');
        await tester.pump();
        await backToTheList(tester);
      }

      testWidgets("when the sheet's Send notes is tapped, "
          'then n4 goes as Only who opened it.', (tester) async {
        await editAndLeave(tester);

        await tester.tap(inSheet(sendNotes));
        await letPageSettle(tester);

        expect(backend.pageNotesEdited, [
          (PagesPage.id, 'n4', 'Only who opened it.'),
        ]);
        expect(backend.notesSent, [PagesPage.id]);
      });

      testWidgets(
        "when the server refuses the edit as the sheet's Send notes is tapped, and n4 is opened again, "
        'then its box holds it, with why, and no note went.',
        (tester) async {
          backend.pageRefusals[PagesPage.id] = 'connection changed';
          await editAndLeave(tester);

          await tester.tap(inSheet(sendNotes));
          await letPageSettle(tester);
          await tester.tap(n4Row);
          await letPageSettle(tester);

          expect(tester.takeException(), isA<Refused>());
          expect(heldIn(tester, editBox), 'Only who opened it.');
          expect(find.text('Not saved · connection changed'), findsOneWidget);
          expect(backend.notesSent, isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given your note on P9 waiting for Send notes on the phone, its Edit open on Would it keep its size?, not kept yet, and the page's threads listed again, "
    "when the sheet's Send notes is tapped, "
    'then it goes as Would it keep its size?',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9],
      )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
      await startOnPhone(tester, backend);
      await openP9InItsSheet(tester);
      final note = inSheet(drawnWords(PagesPage.p9Note.text!));
      await tester.ensureVisible(note);
      await letPageSettle(tester);
      await phone.tapAndSettle(tester, note);
      await phone.tapAndSettle(tester, actionOf(note, 'Edit'));
      await tester.enterText(editBox, 'Would it keep its size?');
      await tester.pump();
      await backToTheList(tester);

      await tester.tap(inSheet(sendNotes));
      await letPageSettle(tester);

      expect(backend.decisionNotesEdited, [
        (PagesPage.p9.id, 'n2', 'Would it keep its size?'),
      ]);
      expect(backend.notesSent, [PagesPage.id]);
    },
  );
}
