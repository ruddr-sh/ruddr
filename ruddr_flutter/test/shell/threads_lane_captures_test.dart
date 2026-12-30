import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/threads.dart';

// Captures of Threads in its lane (A713; design page 74's `#wide-a`), for the
// coordinator: Design pages with its Threads between it and a decision, and
// between it and a review, in the drawing's window, 1920 × 900 of the app's
// points.

const _window = Size(2112, 990);

Future<void> _start(
  WidgetTester tester,
  FakeBackend backend,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    withThreads(backend),
    FakePageWeb(),
    frame: FakeFrame(),
    size: _window,
  );
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 beside Design pages in a wide window, in the light theme, '
    "when the chat's Threads opens and the window is captured, "
    'then the capture is the size of the window.',
    (tester) async {
      await _start(tester, PagesPage.backend(), Brightness.light);
      openDecision(tester, DecisionsPage.p8.id);
      await letPageOpen(tester);

      await goThrough(tester, PanelKind.threads);
      await decodePictures(tester);

      expect(await captureWindow(tester, 'a713-lane.light'), _window);
    },
  );

  testWidgets(
    'Given P8 beside Design pages in a wide window, in the dark theme, '
    "when the chat's Threads opens and the window is captured, "
    'then the capture is the size of the window.',
    (tester) async {
      await _start(tester, PagesPage.backend(), Brightness.dark);
      openDecision(tester, DecisionsPage.p8.id);
      await letPageOpen(tester);

      await goThrough(tester, PanelKind.threads);
      await decodePictures(tester);

      expect(await captureWindow(tester, 'a713-lane.dark'), _window);
    },
  );

  testWidgets('Given a review beside Design pages in a wide window, '
      "when the chat's Threads opens and the window is captured, "
      'then the capture is the size of the window.', (tester) async {
    await _start(tester, ReviewPage.backend(), Brightness.light);
    await openReviewDocked(tester);

    await goThrough(tester, PanelKind.threads);
    // The card you're to read grows as its messages come.
    await letPageSettle(tester);

    expect(await captureWindow(tester, 'a713-review.light'), _window);
  });
}
