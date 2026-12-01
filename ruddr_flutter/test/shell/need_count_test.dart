import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/focus.dart';
import '../support/phone_decision.dart';

// A chat's row counts what needs you on gold, as wide as its number whatever
// the time beside it reads (the owner, 2026-11-19: "Why is the second one so
// large?"; needs-you/p2 E).

/// Brief's P3, opened at 14:20, eleven minutes before the drawing.
final briefsP3 = DecisionsPage.p3.copyWith(
  openedAt: DateTime(2026, 11, 6, 14, 20),
);

/// Brief's P3, waiting 11 min, and Design pages' P8, opened as the page is
/// drawn: one entry each.
FakeBackend twoRowsBackend() =>
    FakeBackend(
        chats: DecisionsPage.chats,
        decisions: [briefsP3, DecisionsPage.p8],
      )
      ..tellView(briefsP3.id, DecisionsPage.p3View)
      ..tellView(DecisionsPage.p8.id, DecisionsPage.p8View);

/// How wide the gold count on the row of the chat named [name] is.
double goldOf(WidgetTester tester, String name) => tester
    .getSize(
      find.descendant(of: chatRowOf(name), matching: find.byType(CountBadge)),
    )
    .width;

void main() {
  group(
    "Given Brief's P3 waiting 11 min and Design pages' P8 since now, each counting 1,",
    () {
      testWidgets('when the desktop lists Focus, '
          'then the rows read 11 min and now.', (tester) async {
        await pumpApp(tester, backend: twoRowsBackend(), clock: drawingClock());
        await readDecisions(tester);

        await lookThrough(tester, 'Focus');

        expect(
          (
            brief: rowReads(tester, 'Brief').time,
            designPages: rowReads(tester, 'Design pages').time,
          ),
          (brief: '11 min', designPages: 'now'),
        );
      });

      testWidgets('when the desktop lists Focus, '
          "then Brief's count is as wide as Design pages'.", (tester) async {
        await pumpApp(tester, backend: twoRowsBackend(), clock: drawingClock());
        await readDecisions(tester);

        await lookThrough(tester, 'Focus');

        expect(goldOf(tester, 'Brief'), goldOf(tester, 'Design pages'));
      });

      testWidgets("when the phone's Home lists Focus, "
          'then the rows read 11 min and now.', (tester) async {
        await showHome(tester, twoRowsBackend());

        await lookThrough(tester, 'Focus');

        expect(
          (
            brief: rowReads(tester, 'Brief').time,
            designPages: rowReads(tester, 'Design pages').time,
          ),
          (brief: '11 min', designPages: 'now'),
        );
      });

      testWidgets("when the phone's Home lists Focus, "
          "then Brief's count is as wide as Design pages'.", (tester) async {
        await showHome(tester, twoRowsBackend());

        await lookThrough(tester, 'Focus');

        expect(goldOf(tester, 'Brief'), goldOf(tester, 'Design pages'));
      });
    },
  );
}
