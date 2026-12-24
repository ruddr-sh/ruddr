import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/captures.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';
import '../support/unposted.dart';

// What you haven't posted, captured in a project's PRs and Issues (A398;
// design page 122): its reviews, a row's hover, and its replies, at the
// page's 1280 × 800, light and dark.

void main() {
  testWidgets(
    "Given your reviews of three of harbor's PRs wait for Post, in the light theme, "
    'when its Unposted is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'unposted-prs.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your reviews of three of harbor's PRs wait for Post, in the dark theme, "
    'when its Unposted is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'unposted-prs.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given your reviews listed under Unposted, in the light theme, '
      "when you rest on #5007's row and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(
      tester,
      HarborUnposted.backend(waits: HarborUnposted.reviews),
    );
    await chooseTab(tester, 'Unposted');
    await restOnUnposted(tester, 5007);

    final size = await captureWindow(tester, 'unposted-row.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given your reviews listed under Unposted, in the dark theme, '
      "when you rest on #5007's row and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(
      tester,
      HarborUnposted.backend(waits: HarborUnposted.reviews),
    );
    await chooseTab(tester, 'Unposted');
    await restOnUnposted(tester, 5007);

    final size = await captureWindow(tester, 'unposted-row.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given your replies to two of harbor's issues wait for Post, in the light theme, "
    'when its Unposted is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.replies),
        page: ProjectPage.issues,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'unposted-issues.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your replies to two of harbor's issues wait for Post, in the dark theme, "
    'when its Unposted is chosen and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.replies),
        page: ProjectPage.issues,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'unposted-issues.dark');

      expect(size, desktopDrawing);
    },
  );
}
