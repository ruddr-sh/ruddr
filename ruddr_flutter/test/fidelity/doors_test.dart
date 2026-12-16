import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'pages_test.dart' show decodeStill;

// The chat's doors and the panel without tabs (A76), beside design page
// 14's v9: state 1, Design pages with its doors; state 2, its decisions in
// the panel, and P9 on the decisions page, in its margin beside the page,
// the doors keeping their icons and counts; and the phone's app bar and its
// list of decisions.

/// Design page 14's window.
const navigationDrawing = Size(1600, 900);

/// Design pages open in [brightness], in a desktop window as wide as page
/// 14 draws it, the decisions page drawn where it opens.
Future<FakePageWeb> showDesignPages(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  await startWithPage(
    tester,
    KestrelPages.backend(),
    web,
    frame: FakeFrame(),
    size: navigationDrawing,
  );
  return web;
}

/// Design pages open on the phone in [brightness].
Future<void> showOnPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
}

void main() {
  testWidgets('Given Design pages in the light theme, '
      'when the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.light);

    final size = await captureWindow(tester, 'doors.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.dark);

    final size = await captureWindow(tester, 'doors.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, '
      'when its Decisions is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.light);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'doors-decisions.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when its Decisions is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.dark);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'doors-decisions.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, '
      'when P9 opens on its page, in the margin beside it, and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.light);
    await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
    await decodeStill(tester);

    final size = await captureWindow(tester, 'doors-question.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when P9 opens on its page, in the margin beside it, and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showDesignPages(tester, Brightness.dark);
    await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
    await decodeStill(tester);

    final size = await captureWindow(tester, 'doors-question.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages on the phone in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.light);

    final size = await captureWindow(tester, 'doors-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.dark);

    final size = await captureWindow(tester, 'doors-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the light theme, '
      'when its Decisions is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.light);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'doors-phone-decisions.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when its Decisions is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.dark);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'doors-phone-decisions.dark');

    expect(size, phoneDrawing);
  });
}
