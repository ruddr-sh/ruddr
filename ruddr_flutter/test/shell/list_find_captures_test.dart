import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';

import '../support/bring_in.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show clickHistory, showDecision;
import '../support/list_find.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show inPanel, openCodeDoor;
import 'decision_history_test.dart' show p8V3;
import 'project_code_test.dart' show codeWork;

// Captures of Find as the first row of a chat's Code Work, Bring in and a
// decision's History on the desktop (A295; navigation.md, *Doors, menus and
// keys*, rule 4), at the desktop drawing, light and dark, for the
// coordinator to hold to every list's Find.

void main() {
  testWidgets(
    "Given Design pages' work in kestrel, its own, its team's and its review of PR #77, in the light theme, "
    'when its Code door opens and the window is captured, '
    'then the capture holds its Find over To review and its three rows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [
            CodeWork.designPagesWork,
            CodeWork.teamWork,
            CodeWork.designPagesPull,
          ],
        ),
      );

      await openCodeDoor(tester, CodeWork.designPages.id);
      await captureWindow(tester, 'code-door-find.light');

      expect(findIn(inPanel(codeWork)), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' work in kestrel, its own, its team's and its review of PR #77, in the dark theme, "
    'when its Code door opens and the window is captured, '
    'then the capture holds its Find over To review and its three rows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [
            CodeWork.designPagesWork,
            CodeWork.teamWork,
            CodeWork.designPagesPull,
          ],
        ),
      );

      await openCodeDoor(tester, CodeWork.designPages.id);
      await captureWindow(tester, 'code-door-find.dark');

      expect(findIn(inPanel(codeWork)), findsOneWidget);
    },
  );

  testWidgets(
    "Given a first start, no chat and page 17's sessions found, in the light theme, "
    'when Bring in shows and the window is captured, '
    "then the capture holds its Find over kestrel's heading.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await showBringInPage(tester, BringInPage.backend());
      await captureWindow(tester, 'bring-in-find.light');

      expect(findIn(bringInShown), findsOneWidget);
    },
  );

  testWidgets(
    "Given a first start, no chat and page 17's sessions found, in the dark theme, "
    'when Bring in shows and the window is captured, '
    "then the capture holds its Find over kestrel's heading.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showBringInPage(tester, BringInPage.backend());
      await captureWindow(tester, 'bring-in-find.dark');

      expect(findIn(bringInShown), findsOneWidget);
    },
  );

  testWidgets('Given P8 at v3 in the side panel, in the light theme, '
      'when you click History and the window is captured, '
      'then the capture holds its Find over the question and its lines.', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await showDecision(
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

    await clickHistory(tester);
    await captureWindow(tester, 'history-find.light');

    expect(findIn(find.byType(DecisionHistory)), findsOneWidget);
  });

  testWidgets('Given P8 at v3 in the side panel, in the dark theme, '
      'when you click History and the window is captured, '
      'then the capture holds its Find over the question and its lines.', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDecision(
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

    await clickHistory(tester);
    await captureWindow(tester, 'history-find.dark');

    expect(findIn(find.byType(DecisionHistory)), findsOneWidget);
  });
}
