import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/side_panel_test.dart' show showP8;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import '../support/system.dart';

// L99, beside the owner's capture of 2026-11-13: the side panel docked beside
// Design pages, which shows its state under its header, its head and the bar
// under it ending on the header's line and the state's.

/// Starts the app as a desktop drawing in [brightness], with Design pages
/// open and showing Round 2's state at rest under its header.
Future<void> openWithState(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    KestrelPages.backend(states: {PagesPage.chat.id: QuietPage.atRest}),
    FakePageWeb()..still = pageStill(1, width: 472),
    frame: FakeFrame(),
  );
}

void main() {
  testWidgets('Given Where things stand open under Pages beside a chat '
      'showing its state, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await openWithState(tester, Brightness.light);
    await openPageIn(tester, id: KestrelPages.state.id);

    final size = await captureWindow(tester, 'panel-bars.pages.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Where things stand open under Pages beside a chat '
      'showing its state, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await openWithState(tester, Brightness.dark);
    await openPageIn(tester, id: KestrelPages.state.id);

    final size = await captureWindow(tester, 'panel-bars.pages.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 open under Decisions beside a chat showing its state, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await openWithState(tester, Brightness.light);
    await showP8(tester);

    final size = await captureWindow(tester, 'panel-bars.decisions.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 open under Decisions beside a chat showing its state, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await openWithState(tester, Brightness.dark);
    await showP8(tester);

    final size = await captureWindow(tester, 'panel-bars.decisions.dark');

    expect(size, desktopDrawing);
  });
}
