import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageQuestionShows;

import '../shell/page_one_margin_test.dart' show marginWeb;
import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/option_pictures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;

// An option's picture whole (design page 137, `design/small/round11.html`),
// in a window of 1589 × 993: beside its words, opened over the window, and in
// a page's margin, a square one and a phone's screen.

const _theirs = Size(1589, 993);

/// Draws a decision in [brightness], an option with a square picture over one
/// with a wide one.
Future<void> _drawDesk(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPictured(
    tester,
    picturedBackend([
      optionWith(square, title: 'On LinkedIn, the whole story'),
      optionWith(
        wide,
        title: 'On the site, one more sentence',
        words: 'It goes there once you pick it.',
      ),
    ]),
    size: _theirs,
  );
  await decodeCaptures(tester);
}

/// Draws a page's question in its margin in [brightness], the option with
/// [picture] at the view's top.
Future<void> _drawMargin(
  WidgetTester tester,
  Brightness brightness,
  Size picture,
) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    picturedOnPage([
      optionWith(picture, title: 'One price at a time'),
      optionWith(wide, title: 'The month beside the year'),
    ]),
    marginWeb(),
    frame: FakeFrame(),
    size: _theirs,
  );
  await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));
  await tester.ensureVisible(wellOf('A'));
  await settle(tester);
  await decodeCaptures(tester);
}

/// Opens the picture of A over the window.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(wellOf('A'));
  await tester.pump();
  await settle(tester);
  await decodeCaptures(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given options with a square and a wide picture, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await _drawDesk(tester, Brightness.light);

      expect(await captureWindow(tester, 'a654-desk.light'), _theirs);
    },
  );

  testWidgets(
    'Given options with a square and a wide picture, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await _drawDesk(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a654-desk.dark'), _theirs);
    },
  );

  testWidgets(
    'Given the square picture opened over the window, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await _drawDesk(tester, Brightness.light);
      await _open(tester);

      expect(await captureWindow(tester, 'a654-desk-open.light'), _theirs);
    },
  );

  testWidgets(
    'Given the square picture opened over the window, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the owner's window.",
    (tester) async {
      await _drawDesk(tester, Brightness.dark);
      await _open(tester);

      expect(await captureWindow(tester, 'a654-desk-open.dark'), _theirs);
    },
  );

  testWidgets("Given a square picture in a page's margin, in the light theme, "
      'when the window is captured, '
      "then the capture is the size of the owner's window.", (tester) async {
    await _drawMargin(tester, Brightness.light, square);

    expect(await captureWindow(tester, 'a654-margin.light'), _theirs);
  });

  testWidgets("Given a square picture in a page's margin, in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of the owner's window.", (tester) async {
    await _drawMargin(tester, Brightness.dark, square);

    expect(await captureWindow(tester, 'a654-margin.dark'), _theirs);
  });

  testWidgets("Given a phone's screen in a page's margin, in the light theme, "
      'when the window is captured, '
      "then the capture is the size of the owner's window.", (tester) async {
    await _drawMargin(tester, Brightness.light, phoneScreen);

    expect(await captureWindow(tester, 'a654-margin-tall.light'), _theirs);
  });

  testWidgets("Given a phone's screen in a page's margin, in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of the owner's window.", (tester) async {
    await _drawMargin(tester, Brightness.dark, phoneScreen);

    expect(await captureWindow(tester, 'a654-margin-tall.dark'), _theirs);
  });
}
