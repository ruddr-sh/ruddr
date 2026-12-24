import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/startup_test.dart' show loseServer;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet;
import 'page_question_reopen_test.dart' show sheetFoot;
import 'page_settled_questions_test.dart' show openList, p9Row;

// The phone says what the desktop does of an answer that hasn't gone yet
// (L607): under the decision's title, on its options and in a page's list;
// and an option you pick in a page's sheet stands whole over the foot that
// grows for it.

/// P9 with the options A to F, a question longer than the sheet.
final longP9 = DecisionView(
  version: 1,
  thread: PagesPage.p9View.thread,
  blocks: [
    ...PagesPage.p9View.blocks.take(2),
    for (final (index, id) in ['A', 'B', 'C', 'D', 'E', 'F'].indexed)
      DecisionBlock(
        id: id,
        title: 'Place ${index + 1}',
        text: 'It opens there, and closes back to where you were.',
      ),
  ],
);

/// The option of the sheet's question a screen reader names [label].
Finder sheetOption(String label) => inSheet(find.bySemanticsLabel(label));

/// Scrolls the sheet so that [option] stands right over its foot, whole.
Future<void> bringOverFoot(WidgetTester tester, Finder option) async {
  await Scrollable.ensureVisible(tester.element(option), alignment: 1);
  await tester.pump();
}

/// Scrolls the sheet so that [option] stands at the top of what it shows,
/// clear of its foot.
Future<void> bringToTop(WidgetTester tester, Finder option) async {
  await Scrollable.ensureVisible(tester.element(option));
  await tester.pump();
}

void main() {
  readsSemantics();

  testWidgets(
    "Given P13 alone waiting on you in Design pages, on the phone's screen, the server out of reach, "
    'when you answer A, '
    'then under its title it says it was answered and is on its way.',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      );
      holdAnswers(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);
      await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
      await loseServer(tester, backend);
      await swipeToOption(tester, pages: 1);

      await tester.tap(answerButton);
      await tester.pump();
      await settle(tester);

      expect(
        find.textContaining('answered, on its way', findRichText: true),
        findsOneWidget,
      );
    },
  );

  group(
    "Given Design pages' page open on the phone, its question P9 of six options in the sheet,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = marginBackend()..tellView(PagesPage.p9.id, longP9);
      });

      Future<void> show(WidgetTester tester) async {
        await openList(tester, backend);
        await tester.tap(p9Row);
        await letPageSettle(tester);
      }

      testWidgets(
        'when the last option, right over the foot, is tapped, '
        "then it stands whole over the foot midway as it grows and by motion.md's limit.",
        (tester) async {
          await show(tester);
          final last = sheetOption('F. Place 6');
          await bringOverFoot(tester, last);
          final footAtRest = tester.getTopLeft(sheetFoot).dy;

          await tester.tap(last);
          await tester.pump();
          await tester.pump(midMotion);
          await tester.pump();
          final midway = (
            foot: tester.getTopLeft(sheetFoot).dy,
            option: tester.getBottomLeft(last).dy,
          );
          await tester.pump(motionLimit - midMotion);
          await settle(tester);
          final atEnd = (
            foot: tester.getTopLeft(sheetFoot).dy,
            option: tester.getBottomLeft(last).dy,
          );

          expect(atEnd.foot, lessThan(footAtRest));
          expect(midway.option, lessThanOrEqualTo(midway.foot + 1));
          expect(atEnd.option, lessThanOrEqualTo(atEnd.foot + 1));
        },
      );

      testWidgets(
        "when the first option, at the sheet's top clear of the foot, is tapped, "
        'then it stays where it was.',
        (tester) async {
          await show(tester);
          final first = sheetOption('A. Place 1');
          await bringToTop(tester, first);
          final before = tester.getTopLeft(first).dy;

          await tester.tap(first);
          await letPageSettle(tester);

          expect(tester.getTopLeft(first).dy, before);
        },
      );

      testWidgets(
        'when you answer A with the server out of reach and go back to the list, '
        "then P9's row says it is on its way.",
        (tester) async {
          holdAnswers(backend);
          await show(tester);
          await loseServer(tester, backend);
          await tester.tap(sheetOption('A. Place 1'));
          await letPageSettle(tester);

          await tester.tap(inSheet(find.text('Answer A')));
          await letPageSettle(tester);
          await backToTheList(tester);

          expect(
            inSheet(find.textContaining('on its way', findRichText: true)),
            findsOneWidget,
          );
        },
      );
    },
  );
}
