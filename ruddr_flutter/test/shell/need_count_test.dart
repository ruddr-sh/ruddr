import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/phone_decision.dart';

// A row of Needs you counts its entries in a ring, as wide as its number
// whatever the time above it reads (the owner, 2026-11-19: "Why is the
// second one so large?").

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

/// The row of Needs you whose first line reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

/// What the row of Needs you whose first line reads [line] says, its
/// first line, its wait and its second line.
String rowWords(WidgetTester tester, String line) => tester
    .widgetList<Text>(
      find.descendant(of: needOf(line), matching: find.byType(Text)),
    )
    .map((text) => text.data ?? text.textSpan?.toPlainText())
    .join(' | ');

/// How wide the ring of the row whose first line reads [line] is.
double ringOf(WidgetTester tester, String line) => tester
    .getSize(
      find.descendant(of: needOf(line), matching: find.byType(NeedCount)),
    )
    .width;

const briefsRow =
    'Brief · herdr | 11 min | Decision · Which next steps start now? | 1';
const designPagesRow =
    "Design pages · herdr | now | Decision · Where does the live app's window go? | 1";

void main() {
  group("Given Brief's row waiting 11 min and Design pages' since now, "
      'each counting 1,', () {
    testWidgets('when the desktop lists Needs you, '
        'then the rows read 11 min and now.', (tester) async {
      await pumpApp(tester, backend: twoRowsBackend());
      await readDecisions(tester);

      expect(
        [
          rowWords(tester, 'Brief · herdr'),
          rowWords(tester, 'Design pages · herdr'),
        ],
        [briefsRow, designPagesRow],
      );
    });

    testWidgets('when the desktop lists Needs you, '
        "then Brief's ring is as wide as Design pages'.", (tester) async {
      await pumpApp(tester, backend: twoRowsBackend());
      await readDecisions(tester);

      expect(
        ringOf(tester, 'Brief · herdr'),
        ringOf(tester, 'Design pages · herdr'),
      );
    });

    testWidgets("when the phone's Home lists Needs you, "
        'then the rows read 11 min and now.', (tester) async {
      await showHome(tester, twoRowsBackend());

      expect(
        [
          rowWords(tester, 'Brief · herdr'),
          rowWords(tester, 'Design pages · herdr'),
        ],
        [briefsRow, designPagesRow],
      );
    });

    testWidgets("when the phone's Home lists Needs you, "
        "then Brief's ring is as wide as Design pages'.", (tester) async {
      await showHome(tester, twoRowsBackend());

      expect(
        ringOf(tester, 'Brief · herdr'),
        ringOf(tester, 'Design pages · herdr'),
      );
    });
  });
}
