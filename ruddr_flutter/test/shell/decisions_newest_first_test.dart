import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/window_frame.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/pages.dart';

// A chat's Decisions lists each group newest first (L280; decisions.md):
// the owner, 2026-11-30, "The decisions panel should be sorted from recent
// to old", as the project's Decisions view and Find do.

/// The tops of the chat's Decisions' rows coded [codes], those that show,
/// as their codes, top to bottom.
List<String> codesDownChatDecisions(WidgetTester tester, List<String> codes) {
  final rows = {
    for (final code in codes)
      code: find.descendant(
        of: find.byType(ChatDecisions),
        matching: find.text(code),
      ),
  };
  final shown = [
    for (final MapEntry(key: code, value: row) in rows.entries)
      if (row.evaluate().isNotEmpty) code,
  ];
  double top(String code) => tester.getTopLeft(rows[code]!.first).dy;
  return shown..sort((a, b) => top(a).compareTo(top(b)));
}

/// Shows Design pages on the desktop, in a window of [frame] when given,
/// its decisions as [decisions] has them, and opens its Decisions.
Future<void> showDesignPagesDecisions(
  WidgetTester tester,
  List<Decision> decisions, {
  WindowFrame? frame,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: DecisionsPage.backend(decisions: decisions),
    frame: frame,
  );
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
  await goThrough(tester, PanelKind.decisions);
}

void main() {
  testWidgets(
    'Given P8 opened at 14:00, P10 at 14:10 and P17 at 14:20, waiting on you in Design pages, '
    'when its Decisions opens, '
    'then Waiting on you lists P17, P10 and P8, the newest first.',
    (tester) async {
      await showDesignPagesDecisions(tester, [
        DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14)),
        DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 10)),
        DecisionsPage.p17.copyWith(
          openedAt: DateTime(2026, 11, 6, 14, 20),
          state: DecisionState.waiting,
        ),
      ]);

      expect(codesDownChatDecisions(tester, ['P8', 'P10', 'P17']), [
        'P17',
        'P10',
        'P8',
      ]);
    },
  );

  testWidgets(
    'Given P8 opened at 14:20, P10 at 14:10 and P17 at 14:00, answered and waiting on Design pages, '
    'when its Decisions opens, '
    'then Answered lists P8, P10 and P17, the newest first.',
    (tester) async {
      Decision answered(Decision decision, int minute) => decision.copyWith(
        openedAt: DateTime(2026, 11, 6, 14, minute),
        state: DecisionState.waiting,
        waitsOn: () => WaitsOn.agent,
        answered: () => const [TitledOption('A', 'A')],
      );
      await showDesignPagesDecisions(tester, [
        answered(DecisionsPage.p8, 20),
        answered(DecisionsPage.p10, 10),
        answered(DecisionsPage.p17, 0),
      ]);

      expect(codesDownChatDecisions(tester, ['P8', 'P10', 'P17']), [
        'P8',
        'P10',
        'P17',
      ]);
    },
  );
}
