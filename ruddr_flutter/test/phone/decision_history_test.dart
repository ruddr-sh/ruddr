import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';

import '../shell/decision_history_test.dart' show p8V3;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show historyLines;
import '../support/list_find.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;

// A decision's history on the phone (A114; navigation.md, *Doors, menus
// and keys*, the phone, doors/p2 A: every list has Find): its Find in its
// app bar, beside History, narrowing its lines to those whose words hold
// what you type.

/// The history's screen, over its decision's.
Finder get historyScreen => find.byType(DecisionHistoryScreen);

void main() {
  readsSemantics();

  group(
    'Given P8 at v3 on its own screen on the phone, its agent having patched A after your note as v2, then B as v3,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(latestVersion: 3, seenVersion: 3),
          ),
          views: {DecisionsPage.p8.id: p8V3()},
          versions: {
            (DecisionsPage.p8.id, 1): DecisionsPage.p8View,
            (DecisionsPage.p8.id, 2): DecisionsPage.p8Thread,
          },
        ),
      );

      testWidgets('when History is chosen in its ⋮, '
          'then its app bar holds its Find (doors/p2 A).', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
        await openDecisionMenu(tester);

        await chooseInSheet(tester, 'History');

        expect(
          findIn(
            find.descendant(
              of: historyScreen,
              matching: find.byType(PhoneAppBar),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when History is chosen in its ⋮ and with Expand, v2's words alone, typed in its Find, "
        "then its lines are v2's alone (doors/p2 A).",
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await openDecisionMenu(tester);
          await chooseInSheet(tester, 'History');

          await typeInFind(tester, historyScreen, 'with Expand');

          expect(historyLines(tester).join(', '), 'v2');
        },
      );

      testWidgets(
        "when History is chosen in its ⋮ and with Expand typed in its Find, "
        'then its Find says 1 found.',
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await openDecisionMenu(tester);
          await chooseInSheet(tester, 'History');

          await typeInFind(tester, historyScreen, 'with Expand');

          expect(foundSaid(tester, historyScreen), '1 found');
        },
      );
    },
  );
}
