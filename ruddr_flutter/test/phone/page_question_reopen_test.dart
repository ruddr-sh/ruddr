import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_field.dart'
    show PhoneDecisionFoot;
import 'package:ruddr_flutter/src/shell/decision_thread.dart';

import '../shell/page_notes_test.dart' show sendNotes;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/page_question_reopen_test.dart' show p9Of;
import '../shell/page_settled_questions_test.dart' show p9Settled;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet;
import 'page_settled_questions_test.dart' show openList, p9Row, resolvedOf;

// A page's settled question takes a note in the phone's sheet too (A383;
// the coordinator's answer 1): on a page whose notes go together, your
// note on it waits with the page's, the question still settled, and the
// sheet's Send notes reopens it, waiting on its agent with your note.

/// The foot of the question the sheet shows: the phone's one foot (A418).
Finder get sheetFoot => inSheet(find.byType(PhoneDecisionFoot));

/// Writes [words] in the sheet's question's box and taps its ↑.
Future<void> sendInSheet(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(of: sheetFoot, matching: find.byType(EditableText)),
    words,
  );
  await tester.pump();
  await tester.tap(
    find.descendant(of: sheetFoot, matching: find.byType(SendButton)),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, the decisions page's notes going together, P9 settled on A and shown in the sheet from its Resolved,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = marginBackend()..agentPages = [PagesPage.together];
        backend.decisions = [
          for (final each in backend.decisions)
            each.id == PagesPage.p9.id ? p9Settled : each,
        ];
      });

      Future<void> show(WidgetTester tester) async {
        await openList(tester, backend);
        await tester.tap(resolvedOf(1));
        await letPageSettle(tester);
        await tester.tap(p9Row);
        await letPageSettle(tester);
      }

      testWidgets(
        'when you write "Overlay after all?" in its box and tap its ↑, '
        "then P9 stays settled, your note waiting for the page's Send notes.",
        (tester) async {
          await show(tester);

          await sendInSheet(tester, 'Overlay after all?');

          expect(
            (
              state: p9Of(backend).state,
              waits: inSheet(find.text(WaitingToSend.line)).evaluate().length,
            ),
            (state: DecisionState.settled, waits: 1),
          );
        },
      );

      testWidgets(
        'when you write "Overlay after all?" in its box, tap its ↑, go back to the list and tap Send notes, '
        'then P9 is open again, waiting on Design pages with your note.',
        (tester) async {
          await show(tester);

          await sendInSheet(tester, 'Overlay after all?');
          await backToTheList(tester);
          await tester.tap(inSheet(sendNotes));
          await letPageSettle(tester);

          expect(
            (state: p9Of(backend).state, onAgent: p9Of(backend).onAgent),
            (state: DecisionState.waiting, onAgent: true),
          );
        },
      );
    },
  );
}
