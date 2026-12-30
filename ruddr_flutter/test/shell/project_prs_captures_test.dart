import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/system.dart';

// A project's PRs view captured (A381; design page 98, its lane in
// today's window), harbor's Collaborators in page 98's shapes, its
// Collaborators list's sheet (A385), an issue at a glance (A397), and what
// you ignored as it goes and in its fold (A663; design page 138), at the
// page's 1280 × 800, light and dark, for the coordinator to draw its As
// built from; and its head in two narrow windows (A385): at 860, the
// Collaborators list its glyph alone, and at 720, the lanes' switch in its
// band over the lane.

void main() {
  testWidgets("Given harbor's PRs in page 98's shapes and the light theme, "
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));

    final size = await captureWindow(tester, 'project-prs-collaborators');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the dark theme, "
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));

    final size = await captureWindow(tester, 'project-prs-collaborators.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no open PR and the light theme, '
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing (A470).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(const []));

    final size = await captureWindow(tester, 'project-prs-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no open PR and the dark theme, '
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing (A470).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(const []));

    final size = await captureWindow(tester, 'project-prs-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the light theme, "
      "when you rest on #5690's badge of #3410 and the window is captured, "
      'then the capture is the size of a desktop drawing (github-prs/p2 B).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await restOnBadge(tester, 3410);

    final size = await captureWindow(tester, 'project-prs-issue-card');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the dark theme, "
      "when you rest on #5690's badge of #3410 and the window is captured, "
      'then the capture is the size of a desktop drawing (github-prs/p2 B).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await restOnBadge(tester, 3410);

    final size = await captureWindow(tester, 'project-prs-issue-card.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's PRs in page 98's shapes, #3410 read with its post and comments, and the light theme, "
    "when #5690's badge of #3410 is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (github-prs/p4 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
      );
      await clickBadge(tester, 3410);

      final size = await captureWindow(tester, 'project-prs-issue-glance');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, #3410 read with its post and comments, and the dark theme, "
    "when #5690's badge of #3410 is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing (github-prs/p4 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
      );
      await clickBadge(tester, 3410);

      final size = await captureWindow(tester, 'project-prs-issue-glance.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, its Collaborators list and the light theme, "
    'when Collaborators list is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      );
      await openCollaborators(tester);

      final size = await captureWindow(
        tester,
        'project-prs-collaborators-list',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, its Collaborators list and the dark theme, "
    'when Collaborators list is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      );
      await openCollaborators(tester);

      final size = await captureWindow(
        tester,
        'project-prs-collaborators-list.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, in a window 860 wide, in the light theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of the window (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
      setWindowSize(tester, const Size(860, 800));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-head.860');

      expect(size, const Size(860, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, in a window 860 wide, in the dark theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of the window (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
      setWindowSize(tester, const Size(860, 800));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-head.860.dark');

      expect(size, const Size(860, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, in a window 720 wide, in the light theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of the window (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
      setWindowSize(tester, const Size(720, 800));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-head.720');

      expect(size, const Size(720, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, in a window 720 wide, in the dark theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of the window (A385).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
      setWindowSize(tester, const Size(720, 800));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-head.720.dark');

      expect(size, const Size(720, 800));
    },
  );

  testWidgets(
    "Given harbor's PRs, GitHub out of reach since it was read 5 minutes before, and the light theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend(HarborPulls.all)
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarbor(tester, backend);

      final size = await captureWindow(tester, 'project-prs-unreached');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor with no open PR, GitHub out of reach since it was read 5 minutes before, and the light theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarbor(tester, backend);

      final size = await captureWindow(tester, 'project-prs-none-unreached');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, GitHub out of reach since it was read 5 minutes before, and the dark theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend(HarborPulls.all)
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarbor(tester, backend);

      final size = await captureWindow(tester, 'project-prs-unreached.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor with no open PR, GitHub out of reach since it was read 5 minutes before, and the dark theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarbor(tester, backend);

      final size = await captureWindow(
        tester,
        'project-prs-none-unreached.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given harbor's PRs in page 98's shapes and the light theme, "
      'when you ignore #5603 and the window is captured, '
      'then the capture is the size of a desktop drawing (prs-open/p2 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await clickPrAct(tester, 5603, 'Ignore');
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'project-prs-ignored');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's PRs in page 98's shapes, #5603, #4882 and #5812 ignored, and the light theme, "
    'when you open their fold, rest on #4882 and the window is captured, '
    'then the capture is the size of a desktop drawing (prs-open/p2 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend([
        for (final row in HarborPulls.all)
          [5603, 4882, 5812].contains(row.number) ? row.ignoring(true) : row,
      ]);
      await startOnHarbor(tester, backend);
      await tester.drag(prsLane, const Offset(0, -300));
      await waitOutMotion(tester);
      await tester.tap(prFold('3 ignored'));
      await waitOutMotion(tester);
      await tester.drag(prsLane, const Offset(0, -300));
      await waitOutMotion(tester);
      await restOnPr(tester, 4882);
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-ignored-fold');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given harbor's PRs in page 98's shapes and the dark theme, "
      'when you ignore #5603 and the window is captured, '
      'then the capture is the size of a desktop drawing (prs-open/p2 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await clickPrAct(tester, 5603, 'Ignore');
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'project-prs-ignored.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's PRs in page 98's shapes, #5603, #4882 and #5812 ignored, and the dark theme, "
    'when you open their fold, rest on #4882 and the window is captured, '
    'then the capture is the size of a desktop drawing (prs-open/p2 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend([
        for (final row in HarborPulls.all)
          [5603, 4882, 5812].contains(row.number) ? row.ignoring(true) : row,
      ]);
      await startOnHarbor(tester, backend);
      await tester.drag(prsLane, const Offset(0, -300));
      await waitOutMotion(tester);
      await tester.tap(prFold('3 ignored'));
      await waitOutMotion(tester);
      await tester.drag(prsLane, const Offset(0, -300));
      await waitOutMotion(tester);
      await restOnPr(tester, 4882);
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'project-prs-ignored-fold.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, two with checks cancelled, and the light theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing (S897).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, HarborPulls.backend(cancelledPulls));

      final size = await captureWindow(tester, 'project-prs-cancelled');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, two with checks cancelled, and the dark theme, "
    'when its Collaborators shows and the window is captured, '
    'then the capture is the size of a desktop drawing (S897).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, HarborPulls.backend(cancelledPulls));

      final size = await captureWindow(tester, 'project-prs-cancelled.dark');

      expect(size, desktopDrawing);
    },
  );
}
