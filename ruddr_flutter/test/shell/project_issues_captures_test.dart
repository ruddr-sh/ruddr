import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/issues.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/system.dart';

// A project's Issues view captured (A400; design page 106, The list): its
// states as you open it on Community, Yours, a row's hover, its Start's
// sheet and a coordinator started, at the page's 1280 × 800, light and
// dark, for the coordinator to draw its As built from.

void main() {
  testWidgets(
    "Given harbor's open issues, your last look a day ago, and the light theme, "
    'when its Issues opens on Community and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnIssues(tester, HarborIssues.backend());
      await showIssueTab(tester, IssueTab.community);

      final size = await captureWindow(tester, 'project-issues-new');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's open issues, your last look a day ago, and the dark theme, "
    'when its Issues opens on Community and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnIssues(tester, HarborIssues.backend());
      await showIssueTab(tester, IssueTab.community);

      final size = await captureWindow(tester, 'project-issues-new.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given harbor's open issues and the light theme, "
      'when its Yours is chosen and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);

    final size = await captureWindow(tester, 'project-issues-yours');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues and the dark theme, "
      'when its Yours is chosen and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);

    final size = await captureWindow(tester, 'project-issues-yours.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the light theme, "
      "when you rest on #6021's row and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await restOnIssue(tester, 6021);

    final size = await captureWindow(tester, 'project-issues-hover');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the dark theme, "
      "when you rest on #6021's row and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await restOnIssue(tester, 6021);

    final size = await captureWindow(tester, 'project-issues-hover.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the light theme, "
      "when #6021's Start is clicked and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await openStart(tester, 6021);

    final size = await captureWindow(tester, 'project-issues-start');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the dark theme, "
      "when #6021's Start is clicked and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await openStart(tester, 6021);

    final size = await captureWindow(tester, 'project-issues-start.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the light theme, "
      "when a new coordinator is started on #6021 by its Start and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await openStart(tester, 6021);
    await clickInStart(tester, 'New coordinator');
    await clickInStart(tester, 'Start coordinator');

    final size = await captureWindow(tester, 'project-issues-sent');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's open issues, Yours open, and the dark theme, "
      "when a new coordinator is started on #6021 by its Start and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnIssues(tester, HarborIssues.backend());
    await showIssueTab(tester, IssueTab.yours);
    await openStart(tester, 6021);
    await clickInStart(tester, 'New coordinator');
    await clickInStart(tester, 'Start coordinator');

    final size = await captureWindow(tester, 'project-issues-sent.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's open issues, none yours, GitHub out of reach since it was read 5 minutes before, and the light theme, "
    'when its Yours is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborIssues.backend(issues: [HarborIssues.grpc])
        ..issuesOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborIssues.ago(const Duration(minutes: 5)),
        );
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.yours);

      final size = await captureWindow(tester, 'project-issues-none-unreached');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's open issues, none yours, GitHub out of reach since it was read 5 minutes before, and the dark theme, "
    'when its Yours is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborIssues.backend(issues: [HarborIssues.grpc])
        ..issuesOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborIssues.ago(const Duration(minutes: 5)),
        );
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.yours);

      final size = await captureWindow(
        tester,
        'project-issues-none-unreached.dark',
      );

      expect(size, desktopDrawing);
    },
  );
}
