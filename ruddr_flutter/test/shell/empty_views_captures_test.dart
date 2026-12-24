import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/captures.dart';
import '../support/decisions_view.dart' show clickInView;
import '../support/empty_views.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/system.dart';

// harbor's Decisions, Pages, Notes and Terminals with nothing in them,
// captured (A474), at page 115's 1280 × 800 and on the phone, light and dark,
// for the coordinator to hold to how that page draws its PRs with none.

void main() {
  testWidgets('Given harbor with nothing in its views, and the light theme, '
      'when its Decisions shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.decisions,
    );

    final size = await captureWindow(tester, 'project-decisions-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the dark theme, '
      'when its Decisions shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.decisions,
    );

    final size = await captureWindow(tester, 'project-decisions-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the light theme, '
      'when its Decisions shows, Built is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.decisions,
    );
    await clickInView(tester, 'Built');

    final size = await captureWindow(tester, 'project-decisions-none-built');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the dark theme, '
      'when its Decisions shows, Built is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.decisions,
    );
    await clickInView(tester, 'Built');

    final size = await captureWindow(
      tester,
      'project-decisions-none-built.dark',
    );

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the light theme, '
      'when its Pages shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.pages);

    final size = await captureWindow(tester, 'project-pages-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the dark theme, '
      'when its Pages shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.pages);

    final size = await captureWindow(tester, 'project-pages-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the light theme, '
      'when its Notes shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.notes);

    final size = await captureWindow(tester, 'project-notes-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the dark theme, '
      'when its Notes shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.notes);

    final size = await captureWindow(tester, 'project-notes-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the light theme, '
      'when its Terminals shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.terminals,
    );

    final size = await captureWindow(tester, 'project-terminals-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with nothing in its views, and the dark theme, '
      'when its Terminals shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(
      tester,
      HarborViews.backend(),
      page: ProjectPage.terminals,
    );

    final size = await captureWindow(tester, 'project-terminals-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given harbor with nothing in its views on the phone, and the light theme, '
    'when its Decisions shows, Built is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.decisions,
      );
      await clickInView(tester, 'Built');

      final size = await captureWindow(
        tester,
        'project-decisions-none-built.phone',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor with nothing in its views on the phone, and the dark theme, '
    'when its Decisions shows, Built is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.decisions,
      );
      await clickInView(tester, 'Built');

      final size = await captureWindow(
        tester,
        'project-decisions-none-built.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor with nothing in its views on the phone, and the light theme, '
    'when its Terminals shows and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.terminals,
      );

      final size = await captureWindow(tester, 'project-terminals-none.phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor with nothing in its views on the phone, and the dark theme, '
    'when its Terminals shows and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.terminals,
      );

      final size = await captureWindow(
        tester,
        'project-terminals-none.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
