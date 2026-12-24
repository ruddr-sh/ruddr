import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/github_titles.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// Captures of the code in a PR's title on the phone (L587), for the
// coordinator: harbor's lane, one title cut in its code, and a row's sheet.

/// The phone's screen between its bars, as page 116's captures are.
const _screen = Size(412, 861);

/// harbor's lane, a code span in three of its titles, one cut short.
FakeBackend _lane() => HarborPulls.backend([
  pullTitled(5602, 'fix: Accept `BerthUri` in readers'),
  pullTitled(5603, 'refactor(cli): Drop the dock id'),
  pullTitled(5604, '`tide` reads the same everywhere'),
  pullTitled(5605, 'feat: Read every `harbor_with_its_berths.yaml` at once'),
]);

void main() {
  testWidgets(
    "Given harbor's PRs on the phone, code in three of their titles, in the light theme, "
    'when its lane shows and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, _lane(), size: _screen);

      final size = await captureWindow(
        tester,
        'phone-github-titles-lane.light',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, code in three of their titles, in the dark theme, "
    'when its lane shows and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, _lane(), size: _screen);

      final size = await captureWindow(tester, 'phone-github-titles-lane.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, code in three of their titles, in the light theme, "
    'when #5602\'s row is pressed long and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, _lane(), size: _screen);
      await pressRowLong(tester, 5602);

      final size = await captureWindow(
        tester,
        'phone-github-titles-press.light',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, code in three of their titles, in the dark theme, "
    'when #5602\'s row is pressed long and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, _lane(), size: _screen);
      await pressRowLong(tester, 5602);

      final size = await captureWindow(
        tester,
        'phone-github-titles-press.dark',
      );

      expect(size, _screen);
    },
  );
}
