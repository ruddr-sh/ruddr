import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../support/app.dart' show showChat;
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show FakePageWeb, letPageSettle, startPhoneWithPage, theSheet;
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';

// On the phone, the keyboard closes once the server takes your answer to a
// decision: an option, an option with a note, or a check's Done; a refused
// one keeps it up. A note given alone closes it as it goes, as the
// composer's Send puts it away (L129, L174).

/// The field of the decision's question's page, at its foot.
final questionField = onDecision(find.byType(EditableText)).first;

/// The note's field on the answer sheet.
final sheetField = inSheet(find.byType(EditableText));

/// [finder]'s widgets in the page's sheet.
Finder inPageSheet(Finder finder) =>
    find.descendant(of: theSheet, matching: finder);

/// The decision's field in the page's sheet.
final pageSheetField = inPageSheet(find.byType(EditableText));

/// Starts the phone on [backend], opens Design pages and taps its page's
/// card's Open page, which opens the page full screen at P9, whole in the
/// page's sheet (A67c, A78).
Future<void> showP9InItsSheet(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

/// Picks P9's A in the page's sheet.
Future<void> pickP9sA(WidgetTester tester) async {
  final option = inPageSheet(find.text('An overlay with its own instance'));
  await tester.ensureVisible(option);
  await tester.tap(option);
  await settle(tester);
}

void main() {
  readsSemantics();

  group('Given P13 the one decision waiting on you, on its screen,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      ),
    );

    testWidgets(
      "when you choose A, tap the sheet's note to bring the keyboard up and tap Answer, "
      'then the keyboard goes down.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await chooseOn(tester, option: 'A', pages: 1);
        await tester.showKeyboard(sheetField);

        await tapAndSettle(tester, inSheet(find.text('Answer')));

        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets(
      'when you choose A, write As drawn. in the sheet with the keyboard up and tap Answer, '
      'then the keyboard goes down.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await chooseOn(tester, option: 'A', pages: 1);
        await tester.showKeyboard(sheetField);
        await tester.enterText(sheetField, 'As drawn.');
        await tester.pump();

        await tapAndSettle(tester, inSheet(find.text('Answer')));

        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets(
      'when you write Keep the bar. on its question with the keyboard up and tap Send, '
      'then the keyboard goes down.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await tester.showKeyboard(questionField);
        await tester.enterText(questionField, 'Keep the bar.');
        await tester.pump();

        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets(
      'when you write Keep the bar. on its question with the keyboard up and tap Send, '
      'then the note goes.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await tester.showKeyboard(questionField);
        await tester.enterText(questionField, 'Keep the bar.');
        await tester.pump();

        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        final (id, note) = backend.decided.single;
        expect(id, PhoneDecisionPage.p13.id);
        expect(note.kind, DecisionEntryKind.note);
        expect(note.text, 'Keep the bar.');
      },
    );
  });

  testWidgets(
    'Given P13, and P8 opened after it at 14:40, waiting on you in Design pages, P13 on its screen, '
    'when you choose A, write As drawn. in the sheet with the keyboard up and tap Answer, '
    "then P8's screen shows with the keyboard down.",
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: [
          ...PhoneDecisionPage.p13Alone,
          DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
        ],
      );
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await chooseOn(tester, option: 'A', pages: 1);
      await tester.showKeyboard(sheetField);
      await tester.enterText(sheetField, 'As drawn.');
      await tester.pump();

      await tapAndSettle(tester, inSheet(find.text('Answer')));

      expect(screenOf(DecisionsPage.p8.id), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  group(
    "Given the screen of Observações's screen check, nothing else on you, Seen it. written in its field with the keyboard up,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [DecisionsPage.screenCheck],
        ),
      );

      Future<void> showWritten(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);
        await tester.showKeyboard(questionField);
        await tester.enterText(questionField, 'Seen it.');
        await tester.pump();
      }

      testWidgets('when you tap Done, '
          'then the keyboard goes down.', (tester) async {
        await showWritten(tester);

        await tapAndSettle(tester, onDecision(find.text('Done')));

        expect(tester.testTextInput.isVisible, isFalse);
      });

      testWidgets('when you tap Send, '
          'then the keyboard goes down.', (tester) async {
        await showWritten(tester);

        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        expect(tester.testTextInput.isVisible, isFalse);
      });
    },
  );

  testWidgets(
    "Given the screen of Observações's screen check, a server that refuses answers to it as settled already, and Seen it. written in its field with the keyboard up, "
    'when you tap Done, '
    'then the keyboard stays up.',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: [DecisionsPage.screenCheck],
      );
      backend.refusals[DecisionsPage.screenCheck.id] = 'C1 is settled already';
      await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);
      await tester.showKeyboard(questionField);
      await tester.enterText(questionField, 'Seen it.');
      await tester.pump();

      await tapAndSettle(tester, onDecision(find.text('Done')));

      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  group(
    "Given P9 the one question waiting on you on the decisions page, whole in the page's sheet on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when you pick A, write As drawn. in its field with the keyboard up and tap Answer A, '
        'then the keyboard goes down.',
        (tester) async {
          await showP9InItsSheet(tester, backend);
          await pickP9sA(tester);
          await tester.showKeyboard(pageSheetField);
          await tester.enterText(pageSheetField, 'As drawn.');
          await tester.pump();

          await tapAndSettle(tester, inPageSheet(find.text('Answer A')));

          expect(tester.testTextInput.isVisible, isFalse);
        },
      );

      testWidgets(
        'when you write Keep the bar. in its field with the keyboard up and tap Send, '
        'then the keyboard goes down.',
        (tester) async {
          await showP9InItsSheet(tester, backend);
          await tester.showKeyboard(pageSheetField);
          await tester.enterText(pageSheetField, 'Keep the bar.');
          await tester.pump();

          await tapAndSettle(tester, inPageSheet(find.text('Send')));

          expect(tester.testTextInput.isVisible, isFalse);
        },
      );
    },
  );

  testWidgets(
    "Given P9 and P10 waiting on you on the decisions page, P9 whole in the page's sheet on the phone, "
    'when you pick A, bring the keyboard up on its field and tap Answer A, '
    'then the sheet shows P10, 2 of 2, with the keyboard down.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p9, PagesPage.p10],
      );
      await showP9InItsSheet(tester, backend);
      await pickP9sA(tester);
      await tester.showKeyboard(pageSheetField);

      await tapAndSettle(tester, inPageSheet(find.text('Answer A')));

      expect(inPageSheet(find.text('2 of 2')), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );
}
