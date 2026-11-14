import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'doors_test.dart' show navigationDrawing;
import 'pages_test.dart' show decodeStill;

// ‹ going up one level (A79), beside design page 14's v9: step 5, a
// decision opened from its card in the chat, and one opened from Needs you,
// each with its ‹ back to the chat's decisions; and step 3's Up to the page,
// the decisions page once Escape took its question and then its margin
// away, its bar's ‹ back to the chat's pages.

/// [backend] in [brightness], in a desktop window as wide as page 14 draws
/// it, Design pages open, the decisions page drawn where it opens.
Future<void> showOn(
  WidgetTester tester,
  FakeBackend backend,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    backend,
    FakePageWeb()..still = pageStill(2, width: 472),
    frame: FakeFrame(),
    size: navigationDrawing,
  );
}

/// Clicks Open decision on P8's card, and waits out what it moves.
Future<void> openP8FromItsCard(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DecisionCardView),
      matching: find.text('Open decision'),
    ),
  );
  await letPageSettle(tester);
}

/// Shows Triage, clicks Design pages' row in Needs you, and waits out what
/// it moves.
Future<void> openFromNeedsYou(WidgetTester tester) async {
  await showChat(tester, ChatState.triage.id);
  await tester.tap(
    find.ancestor(
      of: find.text('Design pages · herdr'),
      matching: find.byType(NeedRow),
    ),
  );
  await letPageSettle(tester);
}

/// Opens P9 on its page from Decisions, and presses Escape twice, up to
/// the margin's cards and then to the page, waiting out what each moves.
Future<void> upToThePage(WidgetTester tester) async {
  await goThrough(tester, PanelKind.decisions);
  await tester.tap(
    find.descendant(of: find.byType(SidePanelView), matching: find.text('P9')),
  );
  await letPageSettle(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
  await decodeStill(tester);
}

/// Design pages with P8's card under the decisions page's.
FakeBackend cardBackend() => HerdrPages.backend(lines: [DecisionsPage.p8Card]);

/// P8 the one decision waiting on you, in Design pages.
FakeBackend needsBackend() => DecisionsPage.backend(
  decisions: [DecisionsPage.p8],
  threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread},
);

void main() {
  testWidgets('Given Design pages with P8\'s card in the light theme, '
      'when its Open decision is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, cardBackend(), Brightness.light);
    await openP8FromItsCard(tester);

    final size = await captureWindow(tester, 'up-card.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages with P8\'s card in the dark theme, '
      'when its Open decision is clicked and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, cardBackend(), Brightness.dark);
    await openP8FromItsCard(tester);

    final size = await captureWindow(tester, 'up-card.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given P8 waiting on you in Design pages, in the light theme, '
      "when Design pages' row in Needs you is clicked from Triage and the window is captured, "
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, needsBackend(), Brightness.light);
    await openFromNeedsYou(tester);

    final size = await captureWindow(tester, 'up-needs.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given P8 waiting on you in Design pages, in the dark theme, '
      "when Design pages' row in Needs you is clicked from Triage and the window is captured, "
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, needsBackend(), Brightness.dark);
    await openFromNeedsYou(tester);

    final size = await captureWindow(tester, 'up-needs.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, '
      'when P9 opens on its page from Decisions, Escape goes up to the page and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, HerdrPages.backend(), Brightness.light);
    await upToThePage(tester);

    final size = await captureWindow(tester, 'up-page.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when P9 opens on its page from Decisions, Escape goes up to the page and the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await showOn(tester, HerdrPages.backend(), Brightness.dark);
    await upToThePage(tester);

    final size = await captureWindow(tester, 'up-page.dark');

    expect(size, navigationDrawing);
  });
}
