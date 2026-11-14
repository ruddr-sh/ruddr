import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/page_margin_piles_test.dart'
    show manyNotesBackend, ruleAt, ruleCount;
import '../support/captures.dart';
import '../support/pages.dart';
import 'doors_test.dart' show navigationDrawing;
import 'pages_test.dart' show drawPage;

// A page's margin with many threads, beside the owner's three captures of
// L113: twenty-two notes, ten on a state the page doesn't show; at rest, the
// top's pile and the foot's, every card whole; scrolled 300 pixels down;
// and at the page's end, its lowest card whole.

/// Where the page stands as it is drawn: at its top, 300 pixels down, or
/// at its end.
enum Down { none, some, end }

/// The page given the window in [brightness], as wide as page 14 draws
/// it, its threads beside it, the page 1,300 pixels tall, scrolled [down].
Future<void> drawMany(
  WidgetTester tester,
  Brightness brightness, {
  required Down down,
}) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: manyNotesBackend(),
    window: navigationDrawing,
    notePlaces: {for (var i = 0; i < ruleCount; i++) 'r$i': ruleAt(i)},
  );
  web.shown
    ..height = 1300
    ..tellPlaces();
  await openThreads(tester);
  await letPageSettle(tester);
  final by = switch (down) {
    Down.none => 0.0,
    Down.some => 300.0,
    Down.end => web.shown.height - web.shown.sizes.last.height,
  };
  if (by != 0) {
    web.shown.scrollBy(by);
    await letPageSettle(tester);
  }
}

void main() {
  testWidgets(
    'Given twenty-two notes beside the page at rest, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.dark, down: Down.none);

      final size = await captureWindow(tester, 'margin-piles.rest.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given twenty-two notes beside the page at rest, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.light, down: Down.none);

      final size = await captureWindow(tester, 'margin-piles.rest.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given twenty-two notes beside the page scrolled 300 pixels down, in '
    'the dark theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.dark, down: Down.some);

      final size = await captureWindow(tester, 'margin-piles.down.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given twenty-two notes beside the page scrolled 300 pixels down, in '
    'the light theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.light, down: Down.some);

      final size = await captureWindow(tester, 'margin-piles.down.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given twenty-two notes beside the page at its end, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.dark, down: Down.end);

      final size = await captureWindow(tester, 'margin-piles.end.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given twenty-two notes beside the page at its end, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawMany(tester, Brightness.light, down: Down.end);

      final size = await captureWindow(tester, 'margin-piles.end.light');

      expect(size, navigationDrawing);
    },
  );
}
