import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/semantics.dart';
import '../support/system.dart' show setSystemBrightness;

// Captures of the panel's two widths (A712; design page 74's `#room-a`), for
// the coordinator: Design pages with a decision beside it and with a page, in
// a window of 1745 × 900 points.

const _window = Size(1920, 990);

Future<void> _start(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    KestrelPages.backend(),
    FakePageWeb()..still = pageStill(2, width: 736),
    frame: FakeFrame(),
    size: _window,
  );
}

void main() {
  readsSemantics();

  testWidgets('Given Design pages in a full-HD window, in the light theme, '
      'when P8 opens beside it and the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await _start(tester, Brightness.light);

    openDecision(tester, DecisionsPage.p8.id);
    await letPageOpen(tester);
    await decodePictures(tester);

    expect(await captureWindow(tester, 'a712-decision.light'), _window);
  });

  testWidgets('Given Design pages in a full-HD window, in the light theme, '
      'when the decisions page opens beside it and the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await _start(tester, Brightness.light);

    await openPageIn(tester);
    await decodePictures(tester);

    expect(await captureWindow(tester, 'a712-page.light'), _window);
  });

  testWidgets('Given Design pages in a full-HD window, in the dark theme, '
      'when P8 opens beside it and the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await _start(tester, Brightness.dark);

    openDecision(tester, DecisionsPage.p8.id);
    await letPageOpen(tester);
    await decodePictures(tester);

    expect(await captureWindow(tester, 'a712-decision.dark'), _window);
  });

  testWidgets('Given Design pages in a full-HD window, in the dark theme, '
      'when the decisions page opens beside it and the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await _start(tester, Brightness.dark);

    await openPageIn(tester);
    await decodePictures(tester);

    expect(await captureWindow(tester, 'a712-page.dark'), _window);
  });
}
