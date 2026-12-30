import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;

import '../support/captures.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// A rested row's actions over its title's end (L712), for the coordinator's
// look: PR #5602's at 1600, 1280 and 1000 wide and at 640, where Whose move and Age
// are the last columns left, and issue #6021's at 1280, light and dark.

void main() {
  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1600 wide, in the light theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1600, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1600');

      expect(size, const Size(1600, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1600 wide, in the dark theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1600, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1600.dark');

      expect(size, const Size(1600, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1280 wide, in the light theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1280, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1280');

      expect(size, const Size(1280, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1280 wide, in the dark theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1280, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1280.dark');

      expect(size, const Size(1280, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1000 wide, in the light theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1000, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1000');

      expect(size, const Size(1000, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 1000 wide, in the dark theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(1000, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.1000.dark');

      expect(size, const Size(1000, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 640 wide, in the light theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(640, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.640');

      expect(size, const Size(640, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602 in its lane, in a window 640 wide, in the dark theme, "
    "when the pointer rests on PR #5602's row and the window is captured, "
    'then the capture is the size of the window (L712).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborAsk.backend());
      setWindowSize(tester, const Size(640, 800));
      await waitOutMotion(tester);

      await restOnPr(tester, 5602);
      await settle(tester);
      final size = await captureWindow(tester, 'row-actions-pr.640.dark');

      expect(size, const Size(640, 800));
    },
  );

  testWidgets("Given harbor's open issues, Yours open, in the light theme, "
      "when the pointer rests on #6021's row and the window is captured, "
      'then the capture is the size of a desktop drawing (L712).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);

    await restOnIssue(tester, 6021);
    final size = await captureWindow(tester, 'row-actions-issue');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, in the dark theme, "
      "when the pointer rests on #6021's row and the window is captured, "
      'then the capture is the size of a desktop drawing (L712).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);

    await restOnIssue(tester, 6021);
    final size = await captureWindow(tester, 'row-actions-issue.dark');

    expect(size, desktopDrawing);
  });
}
