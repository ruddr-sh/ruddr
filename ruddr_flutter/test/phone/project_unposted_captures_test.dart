import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone_issues.dart' show startOnIssuesPhone;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/system.dart';
import '../support/unposted.dart';

// What you haven't posted, captured in a project's PRs and Issues on the
// phone (A398, A473; design page 122): its rows and a row's long press,
// light and dark.

/// The phone's screen between its bars, as its PRs' captures are.
const _screen = Size(412, 861);

void main() {
  testWidgets(
    "Given your reviews of three of harbor's PRs wait for Post, on the phone in the light theme, "
    'when its Unposted is chosen and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'phone-unposted-prs.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given your reviews of three of harbor's PRs wait for Post, on the phone in the dark theme, "
    'when its Unposted is chosen and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'phone-unposted-prs.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    'Given your reviews listed under Unposted, on the phone in the light theme, '
    "when #5007's row is pressed long and the screen is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');
      await tester.longPress(unpostedRow(5007));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-unposted-menu.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    'Given your reviews listed under Unposted, on the phone in the dark theme, '
    "when #5007's row is pressed long and the screen is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');
      await tester.longPress(unpostedRow(5007));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-unposted-menu.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given your replies to two of harbor's issues wait for Post, on the phone in the light theme, "
    'when its Unposted is chosen among its Issues and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnIssuesPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.replies),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'phone-unposted-issues.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given your replies to two of harbor's issues wait for Post, on the phone in the dark theme, "
    'when its Unposted is chosen among its Issues and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnIssuesPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.replies),
        size: _screen,
      );
      await chooseTab(tester, 'Unposted');

      final size = await captureWindow(tester, 'phone-unposted-issues.dark');

      expect(size, _screen);
    },
  );
}
