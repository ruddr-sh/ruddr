import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';

import '../support/decision_panel.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show p9Card;
import 'page_notes_test.dart' show sendNotes;
import 'page_one_margin_test.dart' show marginBackend, marginWeb, resolvedTab;
import 'page_settled_questions_test.dart' show p9Settled;

// A page's settled question takes a note in the margin too (A383; the
// coordinator's answer 1): on a page whose notes go together, your note on
// it waits with the page's, the question still settled, and the page's
// Send notes reopens it, waiting on its agent with your note.

/// P9's row as the backend has it now.
Decision p9Of(FakeBackend backend) =>
    backend.decisions.firstWhere((each) => each.id == PagesPage.p9.id);

void main() {
  readsSemantics();

  group(
    "Given v1 given the window, its notes going together, its threads beside it, P9 settled on A and shown whole from the margin's Resolved,",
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
        await startWithPage(tester, backend, marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);
        await tester.tap(inMargin(p9Card));
        await letPageSettle(tester);
      }

      testWidgets(
        'when you write "Overlay after all?" in its field and click Send, '
        "then P9 stays settled, your note in its thread waiting for the page's Send notes.",
        (tester) async {
          await show(tester);

          await writeInDecision(tester, 'Overlay after all?');
          await clickFoot(tester, 'Send');
          await letPageSettle(tester);

          expect(
            (
              state: p9Of(backend).state,
              waits: inThread(find.text(WaitingToSend.line)).evaluate().length,
            ),
            (state: DecisionState.settled, waits: 1),
          );
        },
      );

      testWidgets(
        'when you write "Overlay after all?" in its field, click Send, then the page\'s Send notes, '
        'then P9 is open again, waiting on Design pages with your note.',
        (tester) async {
          await show(tester);

          await writeInDecision(tester, 'Overlay after all?');
          await clickFoot(tester, 'Send');
          await letPageSettle(tester);
          await tester.tap(sendNotes);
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
