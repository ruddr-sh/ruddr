import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/list_groups_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'doors_test.dart' show navigationDrawing;

// Every list in three groups (A77), beside design page 14's v9: Design
// pages' decisions in the panel, Waiting on you with the decisions page's
// questions under it, Answered and Settled by topic; its pages, Waiting on
// you, Answered and Settled, kestrel's other pages folded; and the same two
// lists on the phone.

/// Design pages open in [brightness] on [ListedState]'s lists, in a
/// desktop window as wide as page 14 draws it.
Future<void> showListed(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    ListedState.backend(),
    FakePageWeb(),
    frame: FakeFrame(),
    size: navigationDrawing,
  );
}

/// Design pages open on the phone in [brightness], on [ListedState]'s
/// lists.
Future<void> showListedOnPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, ListedState.backend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
}

void main() {
  testWidgets('Given Design pages in the light theme, '
      'when its Decisions is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showListed(tester, Brightness.light);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'lists-decisions.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when its Decisions is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showListed(tester, Brightness.dark);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'lists-decisions.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, '
      'when its Pages is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showListed(tester, Brightness.light);
    await goThrough(tester, PanelKind.pages);

    final size = await captureWindow(tester, 'lists-pages.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when its Pages is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showListed(tester, Brightness.dark);
    await goThrough(tester, PanelKind.pages);

    final size = await captureWindow(tester, 'lists-pages.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages on the phone in the light theme, '
      'when its Decisions is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showListedOnPhone(tester, Brightness.light);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'lists-phone-decisions.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when its Decisions is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showListedOnPhone(tester, Brightness.dark);
    await goThrough(tester, PanelKind.decisions);

    final size = await captureWindow(tester, 'lists-phone-decisions.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the light theme, '
      'when its Pages is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showListedOnPhone(tester, Brightness.light);
    await goThrough(tester, PanelKind.pages);

    final size = await captureWindow(tester, 'lists-phone-pages.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when its Pages is tapped and the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showListedOnPhone(tester, Brightness.dark);
    await goThrough(tester, PanelKind.pages);

    final size = await captureWindow(tester, 'lists-phone-pages.dark');

    expect(size, phoneDrawing);
  });
}
