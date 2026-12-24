import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';
import '../support/system.dart';

// The repository harbor's PRs read, as a door in their head and its menu
// opened (A471; design page 115's states a and menu), at the page's
// 1280 × 800, light and dark, for the coordinator to draw its As built
// from, and in a window 1000 px wide, where its words give way: harbor reading harbor-dev/harbor, the source of your fork, with
// page 98's PRs, and your fork harbor-owner/harbor, which gh reads, with
// none.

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
      'when its PRs show in the light theme and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnHarbor(tester, backend);

        final size = await captureWindow(tester, 'project-prs-door');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when its PRs show in the dark theme and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnHarbor(tester, backend);

        final size = await captureWindow(tester, 'project-prs-door.dark');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when its door is clicked in the light theme, its counts come, and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnHarbor(tester, backend);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(tester, 'project-prs-door-menu');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when its door is clicked in the dark theme, its counts come, and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnHarbor(tester, backend);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(tester, 'project-prs-door-menu.dark');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when its PRs show in a window 1000 px wide, too narrow for its head whole, and the window is captured, '
      'then the capture is the size of that window.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnHarbor(tester, backend, window: const Size(1000, 800));

        final size = await captureWindow(tester, 'project-prs-door-narrow');

        expect(size, const Size(1000, 800));
      },
    );
  });
}
