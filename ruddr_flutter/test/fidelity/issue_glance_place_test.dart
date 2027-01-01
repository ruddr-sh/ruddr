import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;

import '../support/captures.dart';
import '../support/issue_threads.dart' show number;
import '../support/issues.dart';
import '../support/motion.dart' show settle;
import '../support/system.dart';

// An issue at a glance in the middle of its view (A805), for the coordinator:
// harbor's #6150 over Issues, in windows 1,280 and 1,920 points wide.

/// Shows harbor's #6150 at a glance over Issues, in [theme], in a window of
/// [size] in the app's own points.
Future<void> _glances(WidgetTester tester, Brightness theme, Size size) async {
  setSystemBrightness(tester, theme);
  await startOnIssues(tester, HarborIssues.backend());
  tester.view.physicalSize = size;
  await settle(tester);
  await showIssueTab(tester, IssueTab.community);
  await shiftClickIssueRow(tester, number);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given harbor's Issues in a window 1,280 wide, in the light theme, "
    'when #6150 is shown at a glance and the window is captured, '
    'then the capture is as wide as the window.',
    (tester) async {
      await _glances(tester, Brightness.light, const Size(1280, 800));

      final size = await captureWindow(
        tester,
        'issue-glance-middle.1280.light',
      );

      expect(size.width, 1280);
    },
  );

  testWidgets(
    "Given harbor's Issues in a window 1,280 wide, in the dark theme, "
    'when #6150 is shown at a glance and the window is captured, '
    'then the capture is as wide as the window.',
    (tester) async {
      await _glances(tester, Brightness.dark, const Size(1280, 800));

      final size = await captureWindow(tester, 'issue-glance-middle.1280.dark');

      expect(size.width, 1280);
    },
  );

  testWidgets(
    "Given harbor's Issues in a window 1,920 wide, in the light theme, "
    'when #6150 is shown at a glance and the window is captured, '
    'then the capture is as wide as the window.',
    (tester) async {
      await _glances(tester, Brightness.light, const Size(1920, 1080));

      final size = await captureWindow(
        tester,
        'issue-glance-middle.1920.light',
      );

      expect(size.width, 1920);
    },
  );

  testWidgets(
    "Given harbor's Issues in a window 1,920 wide, in the dark theme, "
    'when #6150 is shown at a glance and the window is captured, '
    'then the capture is as wide as the window.',
    (tester) async {
      await _glances(tester, Brightness.dark, const Size(1920, 1080));

      final size = await captureWindow(tester, 'issue-glance-middle.1920.dark');

      expect(size.width, 1920);
    },
  );
}
