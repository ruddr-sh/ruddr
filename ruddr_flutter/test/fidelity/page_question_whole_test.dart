import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../shell/page_one_margin_test.dart'
    show marginBackend, n1At, n4At, p9At;
import '../shell/page_question_whole_test.dart' show windows;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'pages_test.dart' show drawPage;

// A question whole in the page's margin on Windows, beside the owner's
// capture of L109: P9 open whole beside a page three windows tall,
// scrolled down past P9's element, and both scrollbars shown, as a scroll
// shows each: P9's at the margin's end, the page's at the page's edge by
// the line, and P9's line meeting the page's view at its top edge.

/// The owner's window in their capture, at one pixel a point.
const ownersWindow = Size(1124, 638);

/// P9 whole in the margin in [brightness], the page docked beside the chat
/// when [docked], else given the window in the owner's window: the page three
/// windows tall and scrolled 400 points down, past P9's element, and the
/// wheel turned once over P9.
Future<void> drawWhole(
  WidgetTester tester,
  Brightness brightness, {
  required bool docked,
}) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: marginBackend(),
    shows: PageQuestionShows(PagesPage.p9.id),
    docked: docked,
    window: ownersWindow,
    notePlaces: {'n4': n4At, 'n1': n1At},
    questionPlaces: {'9': p9At},
  );
  web.shown
    ..height = 3 * web.shown.sizes.last.height
    ..tellPlaces();
  await tester.pump();
  web.shown.scrollBy(400);
  await tester.pump();
  final margin = tester.getRect(theMargin);
  await turnWheel(tester, margin.center, 40);
  // Each scrollbar in, as a scroll shows it, before it fades.
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P9 whole beside the page given the window, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await drawWhole(tester, Brightness.light, docked: false);

      final size = await captureWindow(tester, 'question-whole.window.light');

      expect(size, ownersWindow);
    },
    variant: windows,
  );

  testWidgets(
    'Given P9 whole beside the page given the window, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await drawWhole(tester, Brightness.dark, docked: false);

      final size = await captureWindow(tester, 'question-whole.window.dark');

      expect(size, ownersWindow);
    },
    variant: windows,
  );

  testWidgets(
    'Given P9 whole beside the page docked by the chat, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await drawWhole(tester, Brightness.light, docked: true);

      final size = await captureWindow(tester, 'question-whole.docked.light');

      expect(size, ownersWindow);
    },
    variant: windows,
  );

  testWidgets(
    'Given P9 whole beside the page docked by the chat, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await drawWhole(tester, Brightness.dark, docked: true);

      final size = await captureWindow(tester, 'question-whole.docked.dark');

      expect(size, ownersWindow);
    },
    variant: windows,
  );
}
