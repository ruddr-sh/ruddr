import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/head_beside_page_test.dart'
    show clickPageTitle, closeThePage, openBeside, restOnPageTitle;
import '../shell/new_page_test.dart' show drift, testing;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'pages_test.dart' show decodeStill;

// The panel's head beside the page as design page 50 v8 draws it (*The head,
// as settled (p2 D)*; live.md, *Round 2: the head beside the page*), the
// panel given the window: the page on screen beside drift's and Flutter's
// testing docs' tabs, a site on screen, the pointer resting on the page's
// title, its × showing, the page closed, and no site open. Made-up sites,
// each a still.

/// Draws the decisions page given the window beside Design pages in
/// [brightness], in a window with its frame, [sites] open beside it, the
/// last on screen.
Future<void> drawBeside(
  WidgetTester tester,
  Brightness brightness,
  List<Uri> sites,
) async {
  setSystemBrightness(tester, brightness);
  await openBeside(tester, sites, frame: FakeFrame());
  await decodeStill(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the page on screen beside drift's and the testing docs' tabs, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.light, [drift, testing]);
      await clickPageTitle(tester);

      final size = await captureWindow(tester, 'phead-page.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the page on screen beside drift's and the testing docs' tabs, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.dark, [drift, testing]);
      await clickPageTitle(tester);

      final size = await captureWindow(tester, 'phead-page.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the testing docs on screen beside the page's title, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.light, [drift, testing]);

      final size = await captureWindow(tester, 'phead-site.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the testing docs on screen beside the page's title, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.dark, [drift, testing]);

      final size = await captureWindow(tester, 'phead-site.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the pointer resting on the page's title beside the sites, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.light, [drift, testing]);
      await restOnPageTitle(tester);

      final size = await captureWindow(tester, 'phead-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the pointer resting on the page's title beside the sites, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.dark, [drift, testing]);
      await restOnPageTitle(tester);

      final size = await captureWindow(tester, 'phead-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the page closed by its ×, drift's and the testing docs' tabs alone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.light, [drift, testing]);
      await closeThePage(tester);

      final size = await captureWindow(tester, 'phead-closed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the page closed by its ×, drift's and the testing docs' tabs alone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBeside(tester, Brightness.dark, [drift, testing]);
      await closeThePage(tester);

      final size = await captureWindow(tester, 'phead-closed.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the page with no site open, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawBeside(tester, Brightness.light, const []);

    final size = await captureWindow(tester, 'phead-alone.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the page with no site open, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawBeside(tester, Brightness.dark, const []);

    final size = await captureWindow(tester, 'phead-alone.dark');

    expect(size, desktopDrawing);
  });
}
