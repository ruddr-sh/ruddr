import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/widgets/head_link.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;
import 'pages_test.dart' show decodeStill;

// A thing's head carries its links (A81), against design page 14 v10's
// step 5: P8's head beside Design pages, the pointer on its code and topic
// (`dec`); back at its card, ringed (`asked`); Search's built P2, Built in
// in its head; the decisions page's title back at its card; and the phone's
// way back to P8's card.

/// The card state's backend, Search's built P2 among its decisions, and
/// Design pages' thread as the card state draws it.
FakeBackend _backend() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
  threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread},
);

/// Starts the app as a desktop drawing in [brightness], shows [chat], and
/// opens decision [decision] beside it.
Future<void> _beside(
  WidgetTester tester,
  Brightness brightness,
  ChatId chat,
  DecisionId decision,
) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: _backend(), frame: FakeFrame());
  await readDecisions(tester);
  await showChat(tester, chat);
  openDecision(tester, decision);
  await settle(tester);
  await decodeCaptures(tester);
}

/// Rests the pointer on [finder].
Future<void> _restOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(finder));
  addTearDown(mouse.removePointer);
  await tester.pump();
  await settle(tester);
}

/// Clicks or taps [link], and lets the thread land.
Future<void> _follow(WidgetTester tester, Finder link) async {
  await tester.tap(link);
  await deliver(tester);
  await settle(tester);
}

/// P8's code in its head.
final _p8Code = find.descendant(
  of: find.byType(DecisionHeader),
  matching: find.text('P8'),
);

/// The decisions page beside Design pages, in [brightness], its still
/// drawn, as its card opens it.
Future<void> _pageBeside(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  await startWithPage(tester, PagesPage.backend(), web, frame: FakeFrame());
  await openPageIn(tester);
  await decodeStill(tester);
}

/// The page's title in its bar.
final _pageTitle = find.descendant(
  of: find.byType(PagePane),
  matching: find.byType(HeadLink),
);

/// P8 on its own screen on the phone, over Home, in [brightness].
Future<void> _p8OnPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(tester, _backend(), DecisionsPage.p8.id);
}

/// P8's code and topic on its phone screen.
final _p8OnScreen = find.descendant(
  of: find.byType(DecisionScreen),
  matching: find.byType(HeadLink),
);

void main() {
  testWidgets('Given P8 beside Design pages, in the light theme, '
      'when the pointer rests on its code and topic and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.light,
      DecisionsPage.designPages.id,
      DecisionsPage.p8.id,
    );
    await _restOn(tester, _p8Code);

    final size = await captureWindow(tester, 'head-links-dec.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 beside Design pages, in the dark theme, '
      'when the pointer rests on its code and topic and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.dark,
      DecisionsPage.designPages.id,
      DecisionsPage.p8.id,
    );
    await _restOn(tester, _p8Code);

    final size = await captureWindow(tester, 'head-links-dec.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 beside Design pages, in the light theme, '
      'when its code is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.light,
      DecisionsPage.designPages.id,
      DecisionsPage.p8.id,
    );
    await _follow(tester, _p8Code);

    final size = await captureWindow(tester, 'head-links-asked.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 beside Design pages, in the dark theme, '
      'when its code is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.dark,
      DecisionsPage.designPages.id,
      DecisionsPage.p8.id,
    );
    await _follow(tester, _p8Code);

    final size = await captureWindow(tester, 'head-links-asked.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s built P2 beside Search, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.light,
      ChatState.search.id,
      DecisionsPage.rows.id,
    );

    final size = await captureWindow(tester, 'head-links-built.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s built P2 beside Search, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _beside(
      tester,
      Brightness.dark,
      ChatState.search.id,
      DecisionsPage.rows.id,
    );

    final size = await captureWindow(tester, 'head-links-built.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the decisions page beside Design pages, in the light theme, '
    'when its title is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _pageBeside(tester, Brightness.light);
      await _follow(tester, _pageTitle);
      await decodeStill(tester);

      final size = await captureWindow(tester, 'head-links-page.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages, in the dark theme, '
    'when its title is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _pageBeside(tester, Brightness.dark);
      await _follow(tester, _pageTitle);
      await decodeStill(tester);

      final size = await captureWindow(tester, 'head-links-page.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given P8 on its own screen on the phone, in the light theme, '
      'when its code and topic are tapped and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await _p8OnPhone(tester, Brightness.light);
    await _follow(tester, _p8OnScreen);

    final size = await captureWindow(tester, 'head-links-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given P8 on its own screen on the phone, in the dark theme, '
      'when its code and topic are tapped and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await _p8OnPhone(tester, Brightness.dark);
    await _follow(tester, _p8OnScreen);

    final size = await captureWindow(tester, 'head-links-phone.dark');

    expect(size, phoneDrawing);
  });
}
