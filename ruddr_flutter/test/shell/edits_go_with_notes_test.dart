import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show NoteEditBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PageQuestionShows;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/begun.dart' show heldIn;
import '../support/fixtures.dart' show MadeUp;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/semantics.dart';
import 'page_answers_test.dart' show actionOf, drawnWords, editBox;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show sendNotes, togetherSwitch, wordsIn;

// Your notes go as you've just edited them (S136, L691): what sends the notes
// that wait keeps each edit open on them first.

/// Opens the box [words], a note's of yours that waits, are edited in: rests
/// [mouse] on them, and clicks their Edit.
Future<void> clickEdit(
  WidgetTester tester,
  TestGesture mouse,
  String words,
) async {
  final note = wordsIn(words);
  await tester.ensureVisible(note.first);
  await letPageSettle(tester);
  await mouse.moveTo(tester.getCenter(note.first));
  await tester.pump();
  await tester.pump(Motion.cardRest);
  await letPageSettle(tester);
  await tester.tap(actionOf(note, 'Edit'));
  await letPageSettle(tester);
}

/// The box that holds [words].
Finder boxHolding(String words) => find.descendant(
  of: find.byType(NoteEditBox),
  matching: find.byWidgetPredicate(
    (widget) => widget is EditableText && widget.controller.text == words,
  ),
);

void main() {
  readsSemantics();

  group(
    "Given n4 and your write in it, n5, waiting for Send notes, n4's Edit open on Only who opened it., not kept yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        ),
      );

      Future<TestGesture> editN4(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith(), frame: FakeFrame());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        final mouse = await mouseIn(tester);
        await clickEdit(tester, mouse, PagesPage.n4.words!);
        await tester.enterText(editBox, 'Only who opened it.');
        await tester.pump();
        return mouse;
      }

      testWidgets('when Send notes is clicked, '
          'then n4 goes as Only who opened it., its box gone.', (tester) async {
        await editN4(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(backend.pageNotesEdited, [
          (PagesPage.id, 'n4', 'Only who opened it.'),
        ]);
        expect(backend.notesSent, [PagesPage.id]);
        expect(editBox, findsNothing);
        expect(drawnWords('Only who opened it.'), findsOneWidget);
        expect(drawnWords(PagesPage.n4.words!), findsNothing);
      });

      testWidgets(
        "when n5's Edit is opened too, on And when., and Send notes is clicked, "
        'then both go as you edited them.',
        (tester) async {
          final mouse = await editN4(tester);
          await clickEdit(tester, mouse, PagesPage.n4More.words!);
          await tester.enterText(
            boxHolding(PagesPage.n4More.words!),
            'And when.',
          );
          await tester.pump();

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(
            backend.pageNotesEdited,
            unorderedEquals([
              (PagesPage.id, 'n4', 'Only who opened it.'),
              (PagesPage.id, 'n5', 'And when.'),
            ]),
          );
          expect(backend.notesSent.length, 1);
        },
      );

      testWidgets('when the server refuses the edit as Send notes is clicked, '
          'then its box still holds it, with why, and no note went.', (
        tester,
      ) async {
        backend.pageRefusals[PagesPage.id] = 'connection changed';
        await editN4(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(tester.takeException(), isA<Refused>());
        expect(heldIn(tester, editBox), 'Only who opened it.');
        expect(find.text('Not saved · connection changed'), findsOneWidget);
        expect(backend.notesSent, isEmpty);
      });

      testWidgets(
        'when Enter is pressed, Send notes is clicked before the server answers, and it answers, '
        'then n4 goes as Only who opened it.',
        (tester) async {
          await editN4(tester);
          final slow = Completer<void>();
          backend.notedAfter = slow.future;
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          await tester.tap(sendNotes);
          await letPageSettle(tester);
          final before = backend.notesSent.length;
          slow.complete();
          await letPageSettle(tester);

          expect(
            (before: before, after: backend.notesSent.length),
            (before: 0, after: 1),
          );
          expect(drawnWords('Only who opened it.'), findsOneWidget);
        },
      );

      testWidgets('when its notes are turned to go at once, '
          'then n4 goes as Only who opened it.', (tester) async {
        await editN4(tester);

        await tester.tap(togetherSwitch);
        await letPageSettle(tester);

        expect(backend.pageNotesEdited, [
          (PagesPage.id, 'n4', 'Only who opened it.'),
        ]);
        expect(backend.pageNotesSet, [(PagesPage.id, PageNotes.atOnce)]);
        expect(drawnWords('Only who opened it.'), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given n4 waiting for Send notes, its Edit open with its words as they were, "
    'when Send notes is clicked, '
    'then it goes, the server asked for no edit.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Waiting,
      );
      await startWithPage(tester, backend, webWith(), frame: FakeFrame());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await clickEdit(tester, await mouseIn(tester), PagesPage.n4.words!);

      await tester.tap(sendNotes);
      await letPageSettle(tester);

      expect(backend.pageNotesEdited, isEmpty);
      expect(backend.notesSent, [PagesPage.id]);
      expect(editBox, findsNothing);
    },
  );

  testWidgets(
    "Given your note on P9, a question of the page, waiting for Send notes, its Edit open on Would it keep its size?, not kept yet, "
    'when Send notes is clicked, '
    'then it goes as Would it keep its size?',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9],
      )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
      await startWithPage(tester, backend, webWith(), frame: FakeFrame());
      await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));
      await clickEdit(tester, await mouseIn(tester), PagesPage.p9Note.text!);
      await tester.enterText(editBox, 'Would it keep its size?');
      await tester.pump();

      await tester.tap(sendNotes);
      await letPageSettle(tester);

      expect(backend.decisionNotesEdited, [
        (PagesPage.p9.id, 'n2', 'Would it keep its size?'),
      ]);
      expect(backend.notesSent, [PagesPage.id]);
      expect(drawnWords('Would it keep its size?'), findsOneWidget);
    },
  );

  testWidgets(
    "Given your note on PR #5602's review waiting for an agent, its edit to Name the port. begun on your phone, "
    "when the review is given to Docs pass from the PR's row, "
    'then the note is kept as Name the port. before the review goes.',
    (tester) async {
      final backend = HarborAsk.backend(thread: [HarborAsk.note]);
      final note = HarborAsk.note.id!;
      backend.boxDrafts.write(
        DraftPlace.page(HarborAsk.page, 'edit:$note'),
        const BoxDraft(text: 'Name the port.'),
      );
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);

      await clickInSheet(tester, 'Docs pass');
      await letPageSettle(tester);

      // The server refuses an edit of a note that went.
      expect(backend.pageNotesEdited, [
        (HarborAsk.page, note, 'Name the port.'),
      ]);
      expect(find.textContaining('went to its agent'), findsNothing);
      expect(backend.reviewsGiven.single.$2, MadeUp.docsPass.id);
    },
  );
}
