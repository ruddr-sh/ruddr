import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/repository_door.dart';
import '../support/system.dart';

// The Issues' head with the repository's door and its menu open (A493;
// design page 98's head, page 106's list), at the page's 1280 × 800 and in a
// window 1000 px wide, light and dark, for the coordinator: harbor reading
// harbor-dev/harbor, the source of your fork, with page 106's issues, and
// your fork harbor-owner/harbor, which gh reads.

void main() {
  const narrow = Size(1000, 800);

  group("Given harbor reading harbor-dev/harbor, the source of your fork, with page 106's issues, "
      'and your fork harbor-owner/harbor, which gh reads,', () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborIssues.backend(
        harbor: harborForked(
          source: 'harbor-dev/harbor',
          fork: 'harbor-owner/harbor',
          ghDefault: 'harbor-owner/harbor',
          reads: 'harbor-dev/harbor',
        ),
        others: {'harbor-owner/harbor': HarborForkIssues.all},
      ),
    );

    testWidgets(
      "when its Issues' door is clicked in the light theme, its counts come, and the window is captured, "
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(tester, 'project-issues-door-menu');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      "when its Issues' door is clicked in the dark theme, its counts come, and the window is captured, "
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(
          tester,
          'project-issues-door-menu.dark',
        );

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      "when its Issues' door is clicked in a window 1000 px wide in the light theme, its counts come, and the window is captured, "
      'then the capture is the size of that window.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startOnIssues(tester, backend, window: narrow);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(
          tester,
          'project-issues-door-menu-narrow',
        );

        expect(size, narrow);
      },
    );

    testWidgets(
      "when its Issues' door is clicked in a window 1000 px wide in the dark theme, its counts come, and the window is captured, "
      'then the capture is the size of that window.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startOnIssues(tester, backend, window: narrow);
        await openRepositories(tester);
        await waitOutMotion(tester);

        final size = await captureWindow(
          tester,
          'project-issues-door-menu-narrow.dark',
        );

        expect(size, narrow);
      },
    );
  });
}
