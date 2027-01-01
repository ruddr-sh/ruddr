import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../shell/decision_history_test.dart' show p8V3;
import '../support/app.dart' show showChat;
import '../support/bring_in.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/list_find.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'chat_head_test.dart' show onScreen;
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;

// Captures of Find on the phone in a chat's Code, its Work's first row, and
// in the app bars of Bring in and a decision's History (A295; navigation.md,
// *Doors, menus and keys*, the phone), at the phone's drawing, light and
// dark, for the coordinator to hold to every list's Find.

/// Opens Design pages' Code on the phone, on its work, its team's and its
/// review of PR #77, in [brightness].
Future<void> openDesignPagesCode(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startOnKestrelPhone(
    tester,
    CodeWork.backend(
      work: [
        CodeWork.designPagesWork,
        CodeWork.teamWork,
        CodeWork.designPagesPull,
      ],
    ),
  );
  await showChat(tester, CodeWork.designPages.id);
  await settle(tester);
  await tester.tap(onScreen(doorTo(PanelKind.code)));
  await letPageSettle(tester);
}

/// Opens P8's history at v3 on the phone, from its ⋮, in [brightness].
Future<void> openP8History(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(latestVersion: 3, seenVersion: 3),
      ),
      views: {DecisionsPage.p8.id: p8V3()},
      versions: {
        (DecisionsPage.p8.id, 1): DecisionsPage.p8View,
        (DecisionsPage.p8.id, 2): DecisionsPage.p8Thread,
      },
    ),
    DecisionsPage.p8.id,
  );
  await openDecisionMenu(tester);
  await chooseInSheet(tester, 'History');
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages' Code on the phone, on its own work, its team's and its review of PR #77, in the light theme, "
    'when the window is captured, '
    'then the capture holds its Find over To review and its three rows.',
    (tester) async {
      await openDesignPagesCode(tester, Brightness.light);

      await captureWindow(tester, 'phone-code-find.light');

      expect(findIn(find.byType(ChatCodeScreen)), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Code on the phone, on its own work, its team's and its review of PR #77, in the dark theme, "
    'when the window is captured, '
    'then the capture holds its Find over To review and its three rows.',
    (tester) async {
      await openDesignPagesCode(tester, Brightness.dark);

      await captureWindow(tester, 'phone-code-find.dark');

      expect(findIn(find.byType(ChatCodeScreen)), findsOneWidget);
    },
  );

  testWidgets(
    "Given a first start on the phone, no chat and page 17's sessions found, in the light theme, "
    'when Bring in shows and the window is captured, '
    'then the capture holds Find beside Bring in in its app bar.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await showBringInPageOnPhone(tester, BringInPage.backend());
      await captureWindow(tester, 'phone-bring-in-find.light');

      expect(findIn(find.byType(BringInScreen)), findsOneWidget);
    },
  );

  testWidgets(
    "Given a first start on the phone, no chat and page 17's sessions found, in the dark theme, "
    'when Bring in shows and the window is captured, '
    'then the capture holds Find beside Bring in in its app bar.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showBringInPageOnPhone(tester, BringInPage.backend());
      await captureWindow(tester, 'phone-bring-in-find.dark');

      expect(findIn(find.byType(BringInScreen)), findsOneWidget);
    },
  );

  testWidgets(
    "Given P8 at v3 on its own screen on the phone, its history open from its ⋮, in the light theme, "
    'when the window is captured, '
    'then the capture holds Find beside History in its app bar.',
    (tester) async {
      await openP8History(tester, Brightness.light);

      await captureWindow(tester, 'phone-history-find.light');

      expect(findIn(find.byType(DecisionHistoryScreen)), findsOneWidget);
    },
  );

  testWidgets(
    "Given P8 at v3 on its own screen on the phone, its history open from its ⋮, in the dark theme, "
    'when the window is captured, '
    'then the capture holds Find beside History in its app bar.',
    (tester) async {
      await openP8History(tester, Brightness.dark);

      await captureWindow(tester, 'phone-history-find.dark');

      expect(findIn(find.byType(DecisionHistoryScreen)), findsOneWidget);
    },
  );
}
