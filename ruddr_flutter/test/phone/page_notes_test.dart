import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_notes_test.dart'
    show deleteOf, inSendNotes, sendNotes, togetherSwitch, waitingBackend;
import '../shell/page_pane_test.dart' show threadOn;
import '../support/app.dart';
import '../support/buttons.dart' show barButtonFaceOf, goldFace, paletteOf;
import '../support/descendant.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';

// A page's notes going together on the phone (S81): the notes' switch and
// Send notes at the head of the list in the page's sheet, gold while notes
// wait (small/p1 A; A205), and a waiting
// note's Delete in its thread there, shown once its words are tapped.

/// Where n4's element and n1's are in the page's window on the phone.
const n4OnPhone = Rect.fromLTWH(24, 30, 300, 22);
const n1OnPhone = Rect.fromLTWH(24, 82, 340, 22);

/// [finder]'s widgets in the page's sheet.
Finder inSheet(Finder finder) => descendant(of: theSheet, matching: finder);

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the phone, the decisions page going together with n4 and your write in it waiting, P9 open on it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = waitingBackend());

      /// Opens Design pages and taps the page's card's Open page, which
      /// opens the page at P9, whole in the sheet, and its ‹ Threads, which
      /// takes the sheet to the page's threads.
      Future<void> openFromCard(WidgetTester tester) async {
        await startPhoneWithPage(
          tester,
          backend,
          webWith(n4: n4OnPhone, n1: n1OnPhone),
        );
        await showChat(tester, PagesPage.chat.id);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        await backToTheList(tester);
      }

      testWidgets("when its card's Open page and ‹ Threads are tapped, "
          "then the sheet's list has the notes' switch on Together.", (
        tester,
      ) async {
        await openFromCard(tester);

        expect(inSheet(togetherSwitch), findsOneWidget);
      });

      testWidgets("when its card's Open page and ‹ Threads are tapped, "
          'then the sheet has Send notes, its words and the two waiting.', (
        tester,
      ) async {
        await openFromCard(tester);

        expect(
          [
            inSendNotes('Send notes'),
            inSendNotes('2'),
          ].map((each) => inSheet(each).evaluate().length),
          [1, 1],
        );
      });

      testWidgets(
        "when its card's Open page and ‹ Threads are tapped, "
        "then the sheet's Send notes stands on the accent's gold, its icon in the ink drawn on it.",
        (tester) async {
          await openFromCard(tester);

          expect(
            barButtonFaceOf(tester, inSheet(sendNotes)),
            goldFace(paletteOf(tester, inSheet(sendNotes))),
          );
        },
      );

      testWidgets(
        "when its card's Open page, ‹ Threads and the sheet's Send notes are tapped, "
        "then the server sends the page's notes.",
        (tester) async {
          await openFromCard(tester);

          await tester.tap(inSheet(sendNotes));
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
        },
      );

      testWidgets(
        "when its card's Open page, ‹ Threads, n4's row and n4's words are tapped, "
        "then n4's Delete shows beside its line.",
        (tester) async {
          await openFromCard(tester);
          await tester.tap(n4Row);
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: threadOn(PagesPage.n4.text!),
              matching: find.textContaining(PagesPage.n4.words!),
            ),
          );
          await letPageSettle(tester);

          expect(deleteOf(PagesPage.n4.words!), findsOneWidget);
        },
      );

      testWidgets(
        "when its card's Open page, ‹ Threads, n4's row, n4's words and its Delete are tapped, "
        'then the server deletes n4.',
        (tester) async {
          await openFromCard(tester);
          await tester.tap(n4Row);
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: threadOn(PagesPage.n4.text!),
              matching: find.textContaining(PagesPage.n4.words!),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(deleteOf(PagesPage.n4.words!));
          await letPageSettle(tester);

          expect(backend.pageNotesDeleted, [(PagesPage.id, 'n4')]);
        },
      );

      testWidgets(
        "when its card's Open page, ‹ Threads, n4's row, n4's words and its Delete are tapped, "
        "then the sheet shows the page's list in n4's place.",
        (tester) async {
          await openFromCard(tester);
          await tester.tap(n4Row);
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: threadOn(PagesPage.n4.text!),
              matching: find.textContaining(PagesPage.n4.words!),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(deleteOf(PagesPage.n4.words!));
          await letPageSettle(tester);

          expect(inSheet(togetherSwitch), findsOneWidget);
          expect(threadOn(PagesPage.n4.text!), findsNothing);
        },
      );
    },
  );
}
