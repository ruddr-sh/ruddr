import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/shell/decision_field.dart' show DecisionFoot;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PageQuestionShows;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/begun.dart' show heldIn;
import '../support/handed_view.dart' show closeRuddr;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show boxIn;
import 'edits_go_with_notes_test.dart' show clickEdit;
import 'page_answers_test.dart' show drawnWords, editBox;
import 'page_margin_test.dart' show n4Card, webWith;
import 'page_notes_test.dart' show sendNotes;
import 'page_presses_test.dart' show letServer;

// An edit you leave of a note that waits for Send notes is kept for its next
// Edit (A702), as a draft for GitHub's is (L727): it holds the note back from
// nothing, and once the note went, it waits in the thread's box.

/// n4's words, as it waits.
final n4Words = PagesPage.n4.words!;

/// Where the server keeps what n4 is edited to.
final n4EditAt = DraftPlace.page(PagesPage.id, 'edit:n4');

/// The decisions page with its notes going together, n4 waiting on it.
FakeBackend n4Waits() =>
    PagesPage.backend(row: PagesPage.together, view: PagesPage.v1Waiting);

/// Opens the page on [backend] with n4 whole, given the window.
Future<void> openN4(WidgetTester tester, FakeBackend backend) async {
  await startWithPage(tester, backend, webWith(), frame: FakeFrame());
  await openPageExpanded(tester, shows: const PageNoteShows('n4'));
}

/// Writes [words] in the box a note is edited in, in place of its own, and
/// presses Escape.
Future<void> leaveOn(WidgetTester tester, String words) async {
  await tester.enterText(editBox, words);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
}

/// The pause passes after which what's in a box goes to the server.
Future<void> isKept(WidgetTester tester) async {
  await tester.pump(draftPause);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given n4 waiting for Send notes, its Edit clicked, its words changed to Only who opened it. and Escape pressed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = n4Waits());

      Future<TestGesture> given(WidgetTester tester) async {
        await openN4(tester, backend);
        final mouse = await mouseIn(tester);
        await clickEdit(tester, mouse, n4Words);
        await leaveOn(tester, 'Only who opened it.');
        return mouse;
      }

      testWidgets('when its Edit is clicked again, '
          'then its box opens on Only who opened it.', (tester) async {
        final mouse = await given(tester);

        await clickEdit(tester, mouse, n4Words);

        expect(heldIn(tester, editBox), 'Only who opened it.');
      });

      testWidgets('when its Edit is clicked again and Enter pressed, '
          'then the server keeps Only who opened it. as its words.', (
        tester,
      ) async {
        final mouse = await given(tester);

        await clickEdit(tester, mouse, n4Words);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(backend.pageNotesEdited, [
          (PagesPage.id, 'n4', 'Only who opened it.'),
        ]);
      });

      testWidgets('when you quit Ruddr and open the page again, '
          'then n4 reads as it was, with no box open.', (tester) async {
        await given(tester);

        await closeRuddr(tester);
        await openN4(tester, backend);
        await letPageSettle(tester);

        expect(
          (
            boxes: editBox.evaluate().length,
            reads: drawnWords(n4Words).evaluate().length,
          ),
          (boxes: 0, reads: 1),
        );
      });

      testWidgets(
        'when you quit Ruddr, open the page again and click its Edit, '
        'then its box opens on Only who opened it.',
        (tester) async {
          final mouse = await given(tester);

          await closeRuddr(tester);
          await openN4(tester, backend);
          await clickEdit(tester, mouse, n4Words);

          expect(heldIn(tester, editBox), 'Only who opened it.');
        },
      );

      testWidgets(
        "when you quit Ruddr, open the page again before its row comes, and click its Edit once it's there, "
        'then its box opens on Only who opened it.',
        (tester) async {
          final mouse = await given(tester);
          await closeRuddr(tester);
          final listed = Completer<void>();
          final rows = backend.agentPages;
          backend
            ..pagesHeld = listed.future
            ..agentPages = [];

          await openN4(tester, backend);
          await letPageSettle(tester);
          backend.agentPages = rows;
          listed.complete();
          await letPageSettle(tester);
          await clickEdit(tester, mouse, n4Words);

          expect(heldIn(tester, editBox), 'Only who opened it.');
        },
      );

      testWidgets(
        'when its Edit is clicked again, and it is left on your phone, '
        'then its box closes here too, and n4 reads as it was.',
        (tester) async {
          final mouse = await given(tester);
          await isKept(tester);
          final left = backend.boxDrafts.heldAt(n4EditAt)!.box;

          await clickEdit(tester, mouse, n4Words);
          await isKept(tester);
          backend.boxDrafts.write(n4EditAt, left);
          await letPageSettle(tester);

          expect(
            (
              boxes: editBox.evaluate().length,
              reads: drawnWords(n4Words).evaluate().length,
            ),
            (boxes: 0, reads: 1),
          );
        },
      );

      testWidgets(
        'when Send notes is clicked, and the server is yet to take it, '
        "then its thread's box is empty.",
        (tester) async {
          await given(tester);
          holdPageActs(backend);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(heldIn(tester, boxIn(n4Card)), isEmpty);
        },
      );

      testWidgets(
        'when Send notes is clicked, and the server takes it after a while, '
        "then Only who opened it. waits in its thread's box.",
        (tester) async {
          await given(tester);
          final held = holdPageActs(backend);

          await tester.tap(sendNotes);
          await letPageSettle(tester);
          await letServer(tester, held);

          expect(heldIn(tester, boxIn(n4Card)), 'Only who opened it.');
        },
      );

      testWidgets('when Send notes is clicked, and the server refuses it, '
          "then its thread's box is empty.", (tester) async {
        await given(tester);
        backend.pageActFailure = const Refused('Its chat is archived.');

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(tester.takeException(), isA<Refused>());
        expect(heldIn(tester, boxIn(n4Card)), isEmpty);
      });

      testWidgets(
        'when Send notes is clicked, the server refuses it, and its Edit is clicked again, '
        'then its box opens on Only who opened it.',
        (tester) async {
          final mouse = await given(tester);
          backend.pageActFailure = const Refused('Its chat is archived.');

          await tester.tap(sendNotes);
          await letPageSettle(tester);
          await clickEdit(tester, mouse, n4Words);

          expect(tester.takeException(), isA<Refused>());
          expect(heldIn(tester, editBox), 'Only who opened it.');
        },
      );

      testWidgets('when Send notes is clicked, '
          'then n4 goes as it was.', (tester) async {
        await given(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(backend.pageNotesEdited, isEmpty);
        expect(backend.notesSent, [PagesPage.id]);
      });

      testWidgets('when Send notes is clicked, '
          "then Only who opened it. waits in its thread's box.", (
        tester,
      ) async {
        await given(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(heldIn(tester, boxIn(n4Card)), 'Only who opened it.');
      });

      testWidgets(
        "when And its time. is written in its thread's box, and Send notes is clicked, "
        'then the box holds Only who opened it. over it.',
        (tester) async {
          await given(tester);

          await tester.enterText(boxIn(n4Card), 'And its time.');
          await tester.pump();
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(
            heldIn(tester, boxIn(n4Card)),
            'Only who opened it.\n\nAnd its time.',
          );
        },
      );

      testWidgets(
        'when it is changed to Only who opened it. on your phone, and Send notes is clicked, '
        "then its thread's box is empty.",
        (tester) async {
          await given(tester);

          await backend.editPageNote(PagesPage.id, 'n4', 'Only who opened it.');
          await letPageSettle(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(heldIn(tester, boxIn(n4Card)), isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given n4 waiting for Send notes, its Edit clicked and Escape pressed with nothing changed, '
    'when Send notes is clicked, '
    "then its thread's box is empty.",
    (tester) async {
      final backend = n4Waits();
      await openN4(tester, backend);
      await clickEdit(tester, await mouseIn(tester), n4Words);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      await tester.tap(sendNotes);
      await letPageSettle(tester);

      expect(heldIn(tester, boxIn(n4Card)), isEmpty);
    },
  );

  group(
    'Given your note on P9, a question of the page, waiting for Send notes, its Edit clicked, its words changed to Would it keep its size? and Escape pressed,',
    () {
      final words = PagesPage.p9Note.text!;
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted),
      );

      Future<TestGesture> given(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith(), frame: FakeFrame());
        await openPageExpanded(
          tester,
          shows: PageQuestionShows(PagesPage.p9.id),
        );
        final mouse = await mouseIn(tester);
        await clickEdit(tester, mouse, words);
        await leaveOn(tester, 'Would it keep its size?');
        return mouse;
      }

      testWidgets('when its Edit is clicked again, '
          'then its box opens on Would it keep its size?', (tester) async {
        final mouse = await given(tester);

        await clickEdit(tester, mouse, words);

        expect(heldIn(tester, editBox), 'Would it keep its size?');
      });

      testWidgets('when Send notes is clicked, and the server refuses it, '
          "then P9's box is empty.", (tester) async {
        await given(tester);
        backend.pageActFailure = const Refused('Its chat is archived.');

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(tester.takeException(), isA<Refused>());
        expect(heldIn(tester, boxIn(find.byType(DecisionFoot))), isEmpty);
      });

      testWidgets(
        'when Send notes is clicked, '
        "then it goes as it was, and Would it keep its size? waits in P9's box.",
        (tester) async {
          await given(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(backend.decisionNotesEdited, isEmpty);
          expect(
            heldIn(tester, boxIn(find.byType(DecisionFoot))),
            'Would it keep its size?',
          );
        },
      );
    },
  );
}
