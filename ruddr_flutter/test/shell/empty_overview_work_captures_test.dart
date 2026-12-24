import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/captures.dart';
import '../support/empty_views.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/system.dart';
import 'empty_overview_work_test.dart' show notHarbors;

// harbor's Overview with no chat and its Code's Work with no changes,
// captured (L550), on the desktop and on the phone, light and dark, beside
// A474's (empty_views_captures_test).

void main() {
  testWidgets('Given harbor with no chat, and the light theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(
      tester,
      HarborViews.backend(chats: notHarbors),
      page: ProjectPage.overview,
    );

    final size = await captureWindow(tester, 'project-overview-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no chat, and the dark theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(
      tester,
      HarborViews.backend(chats: notHarbors),
      page: ProjectPage.overview,
    );

    final size = await captureWindow(tester, 'project-overview-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no changes in its Work, and the light theme, '
      'when its Code shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.code);

    final size = await captureWindow(tester, 'project-work-none');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no changes in its Work, and the dark theme, '
      'when its Code shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborViews.backend(), page: ProjectPage.code);

    final size = await captureWindow(tester, 'project-work-none.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given harbor with no chat on the phone, and the light theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startPhoneOnHarbor(
      tester,
      HarborViews.backend(chats: notHarbors),
      page: ProjectPage.overview,
    );

    final size = await captureWindow(tester, 'project-overview-none.phone');

    expect(size, phoneDrawing);
  });

  testWidgets('Given harbor with no chat on the phone, and the dark theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startPhoneOnHarbor(
      tester,
      HarborViews.backend(chats: notHarbors),
      page: ProjectPage.overview,
    );

    final size = await captureWindow(
      tester,
      'project-overview-none.phone.dark',
    );

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given harbor with no changes in its Work on the phone, and the light theme, '
    'when its Code shows and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.code,
      );

      final size = await captureWindow(tester, 'project-work-none.phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor with no changes in its Work on the phone, and the dark theme, '
    'when its Code shows and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.code,
      );

      final size = await captureWindow(tester, 'project-work-none.phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
