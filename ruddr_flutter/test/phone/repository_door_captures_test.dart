import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';
import '../support/system.dart';

// The repository harbor's PRs read on the phone, as a door under PRs in the
// app bar and its sheet opened (A471; design page 116's PRs and Its
// repositories), at the page's screen between its bars, light and dark:
// harbor reading harbor-dev/harbor, the source of your fork, with page
// 98's PRs, and your fork harbor-owner/harbor, which gh reads, with none.

/// The phone's screen between its bars, as page 116's captures are.
const _screen = Size(412, 861);

void main() {
  const source = 'harbor-dev/harbor';
  const fork = 'harbor-owner/harbor';

  group("Given harbor reading harbor-dev/harbor, the source of your fork, with page 98's PRs, "
      'and your fork harbor-owner/harbor, which gh reads, with none,', () {
    late FakeBackend backend;

    setUp(
      () => backend = forkedBackend(
        harborForked(
          source: source,
          fork: fork,
          ghDefault: fork,
          reads: source,
        ),
        rows: HarborPulls.all,
        others: {fork: const []},
      ),
    );

    testWidgets(
      'when its PRs show on the phone in the light theme and the screen is captured, '
      "then the capture is the size of the phone's screen.",
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnHarborPhone(tester, backend, size: _screen);

        final size = await captureWindow(tester, 'phone-prs-door.light');

        expect(size, _screen);
      },
    );

    testWidgets(
      'when its PRs show on the phone in the dark theme and the screen is captured, '
      "then the capture is the size of the phone's screen.",
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnHarborPhone(tester, backend, size: _screen);

        final size = await captureWindow(tester, 'phone-prs-door.dark');

        expect(size, _screen);
      },
    );

    testWidgets(
      'when its door is tapped on the phone in the light theme, its counts come, and the screen is captured, '
      "then the capture is the size of the phone's screen.",
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnHarborPhone(tester, backend, size: _screen);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(tester, 'phone-prs-door-sheet.light');

        expect(size, _screen);
      },
    );

    testWidgets(
      'when its door is tapped on the phone in the dark theme, its counts come, and the screen is captured, '
      "then the capture is the size of the phone's screen.",
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnHarborPhone(tester, backend, size: _screen);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(tester, 'phone-prs-door-sheet.dark');

        expect(size, _screen);
      },
    );
  });
}
