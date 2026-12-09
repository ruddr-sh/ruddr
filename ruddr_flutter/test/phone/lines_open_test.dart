import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';

// A line of a chat's run opens what it names on the phone, as on the
// desktop (A250): your answer's line its decision from a tap anywhere on
// its row, a thumb's room, where its code's word alone is too small; and
// an agent's line of its page or its review, its version's or its
// commit's, that page or that review.

/// The line [id] of the chat's run, as the phone draws it.
Finder lineOfRun(String id) => find.byWidgetPredicate(
  (widget) =>
      (widget is DecisionLineView && widget.line.id == id) ||
      (widget is PageLineView && widget.line.id == id),
);

void main() {
  testWidgets(
    "Given Design pages on the phone, P8's card in its thread, the agent's word after it, and then your answer's line alone, "
    'when You answered in that line is tapped, beside its P8, '
    'then P8 opens on its own screen.',
    (tester) async {
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [
            DecisionsPage.p8Card,
            AgentMessage(
              id: 'waits',
              at: DateTime(2026, 11, 6, 14, 32),
              text: 'I will wait for your answer.',
            ),
            DecisionsPage.p8AnswerLine,
          ],
        },
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);

      await tester.tapOnText(
        find.textRange.ofSubstring(
          'You answered',
          descendentOf: lineOfRun(DecisionsPage.p8AnswerLine.id),
        ),
      );
      await letPageSettle(tester);

      expect(
        tester.widget<DecisionScreen>(find.byType(DecisionScreen)).id,
        DecisionsPage.p8.id,
      );
    },
  );

  testWidgets(
    "Given Design pages on the phone, the decisions page's card in its thread, and then its agent's line of its v2, "
    'when that line is tapped, '
    'then the page takes the whole screen.',
    (tester) async {
      final backend = PagesPage.backend(
        lines: [
          PageLine(
            id: 'page:1:v2',
            at: PagesPage.v2Entry.at,
            page: PagesPage.id,
            entry: PagesPage.v2Entry,
          ),
        ],
      );
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, PagesPage.chat.id);

      await tester.tap(lineOfRun('page:1:v2'));
      await letPageSettle(tester);

      expect(tester.getRect(find.byType(PagePane)), Offset.zero & phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone, the review of its branch in its thread, and then the line of its second commit landing, "
    'when that line is tapped, '
    "then the review opens on the commit's lens: its changes in both files.",
    (tester) async {
      final backend = ReviewPage.backend(lines: [ReviewPage.commitLine]);
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, ReviewPage.chat.id);

      await tester.tap(lineOfRun(ReviewPage.commitLine.id));
      await letPageSettle(tester);

      expect(
        wordsIn(tester, find.byType(ReviewPane)),
        containsAllInOrder([
          ReviewPage.picker,
          '2 changes',
          ReviewPage.pickerTest,
          '1 change',
        ]),
      );
    },
  );
}
