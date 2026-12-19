import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart' show AnswerSheet;

import '../shell/box_grows_test.dart' show lineOf, linesShownIn, twentyLines;
import '../shell/message_boxes_test.dart' show boxOf;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/thread_fold_test.dart' show longN4Reply;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_decision.dart' as decision;
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;

// The box grows to half its place on the phone too (polish.md, *4*; A176's
// answer A): a page's thread box in the page's sheet, the sheet at its most
// over the keyboard its place, as the margin is on the desktop, and a
// decision's note in its answer sheet, the sheet at its most its place.

/// n4's box in the page's sheet.
final n4Field = inSheet(find.byType(EditableText));

/// The note's box in the answer sheet.
final noteField = decision.inSheet(find.byType(EditableText));

/// The answer sheet.
final answerSheet = find.byType(AnswerSheet);

/// Raises a keyboard [height] tall, until the test ends.
void raiseKeyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  addTearDown(tester.view.resetViewInsets);
}

/// Opens Design pages on the phone over [backend], then the decisions page
/// from its card; takes the sheet to its list and opens n4's thread from
/// its row.
Future<void> openN4(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(
    tester,
    backend,
    webWith(n4: n4OnPhone, n1: n1OnPhone),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
  await tester.tap(n4Row);
  await letPageSettle(tester);
}

/// Opens [id] on the phone over [backend], ticks each of [options] on its
/// page, and opens the answer sheet with Answer.
Future<void> openAnswerSheet(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId id, {
  required List<String> options,
}) async {
  await decision.showPhoneDecision(tester, backend, id);
  for (final option in options) {
    await decision.swipeLeft(tester);
    await decision.tapAndSettle(
      tester,
      decision.onDecision(find.text('Tick $option')),
    );
  }
  await decision.tapAndSettle(tester, decision.onDecision(find.text('Answer')));
}

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, the decisions page with your open note n4 in its sheet, and a keyboard 300 tall,",
    () {
      testWidgets("when twenty lines are written in n4's box, "
          'then it grows past its 6 lines.', (tester) async {
        await openN4(tester, marginBackend());
        await tester.showKeyboard(n4Field);
        raiseKeyboard(tester, 300);

        await tester.enterText(n4Field, twentyLines);
        await letPageSettle(tester);
        // The sheet glides on to its height past the page's settling.
        await settle(tester);

        expect(linesShownIn(tester, n4Field), greaterThan(6));
      });

      testWidgets(
        "when twenty lines are written in n4's box, "
        "then the sheet's foot, n4's box in it, stands whole on the keyboard.",
        (tester) async {
          await openN4(tester, marginBackend());
          await tester.showKeyboard(n4Field);
          raiseKeyboard(tester, 300);

          await tester.enterText(n4Field, twentyLines);
          await letPageSettle(tester);
          // The sheet glides on to its height past the page's settling.
          await settle(tester);

          final sheet = tester.getRect(theSheet);
          expect(
            [
              sheet.bottom,
              tester.getRect(boxOf(n4Field)).bottom <= sheet.bottom,
            ],
            [moreOrLessEquals(phoneDrawing.height - 300), true],
          );
        },
      );
    },
  );

  // The box's place is the sheet at its most over the keyboard, whatever
  // its thread holds; a thread taller than its room makes the sheet stand
  // there, so that its height is that place.
  testWidgets(
    "Given Design pages open on the phone, the decisions page with your open note n4 in its sheet, its thread taller than the sheet with n4's reply of forty lines, and a keyboard 300 tall, "
    "when twenty lines are written in n4's box, "
    "then it stands within half the sheet's height, short of it by less than a line.",
    (tester) async {
      await openN4(tester, marginBackend(also: [longN4Reply]));
      await tester.showKeyboard(n4Field);
      raiseKeyboard(tester, 300);

      await tester.enterText(n4Field, twentyLines);
      await letPageSettle(tester);
      // The sheet glides on to its height past the page's settling.
      await settle(tester);

      final half = tester.getSize(theSheet).height / 2;
      expect(
        tester.getSize(boxOf(n4Field)).height,
        inInclusiveRange(half - lineOf(tester, n4Field), half),
      );
    },
  );

  group(
    "Given P3 rewritten with six choices, all six ticked, its answer sheet open with Answer, and a keyboard 300 tall,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          views: {
            DecisionsPage.p3.id: const DecisionView(
              version: 1,
              blocks: [
                DecisionBlock(id: 'q', text: 'What should this include?'),
                DecisionBlock(id: '1', title: 'Captures', text: ''),
                DecisionBlock(id: '2', title: 'Live view', text: ''),
                DecisionBlock(id: '3', title: 'Spike', text: ''),
                DecisionBlock(id: '4', title: 'Keyboard controls', text: ''),
                DecisionBlock(id: '5', title: 'Both themes', text: ''),
                DecisionBlock(id: '6', title: 'Smoke tests', text: ''),
              ],
            ),
          },
        ),
      );

      testWidgets("when twenty lines are written in the sheet's note, "
          'then it grows past its 6 lines.', (tester) async {
        await openAnswerSheet(
          tester,
          backend,
          DecisionsPage.p3.id,
          options: ['1', '2', '3', '4', '5', '6'],
        );
        await tester.showKeyboard(noteField);
        raiseKeyboard(tester, 300);

        await tester.enterText(noteField, twentyLines);
        await settle(tester);

        expect(linesShownIn(tester, noteField), greaterThan(6));
      });

      testWidgets(
        "when twenty lines are written in the sheet's note, "
        "then it stands within half the sheet's height, short of it by less than a line.",
        (tester) async {
          await openAnswerSheet(
            tester,
            backend,
            DecisionsPage.p3.id,
            options: ['1', '2', '3', '4', '5', '6'],
          );
          await tester.showKeyboard(noteField);
          raiseKeyboard(tester, 300);

          await tester.enterText(noteField, twentyLines);
          await settle(tester);

          final half = tester.getSize(answerSheet).height / 2;
          expect(
            tester.getSize(boxOf(noteField)).height,
            inInclusiveRange(half - lineOf(tester, noteField), half),
          );
        },
      );

      testWidgets(
        "when twenty lines are written in the sheet's note, "
        "then the sheet's foot, its Answer, stands whole on the keyboard, to tap.",
        (tester) async {
          await openAnswerSheet(
            tester,
            backend,
            DecisionsPage.p3.id,
            options: ['1', '2', '3', '4', '5', '6'],
          );
          await tester.showKeyboard(noteField);
          raiseKeyboard(tester, 300);

          await tester.enterText(noteField, twentyLines);
          await settle(tester);

          final answer = decision.inSheet(find.text('Answer'));
          expect(
            [
              tester.getRect(answer).bottom <= phoneDrawing.height - 300,
              answer.hitTestable().evaluate().length,
            ],
            [true, 1],
          );
        },
      );
    },
  );
}
