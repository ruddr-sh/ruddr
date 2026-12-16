import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../shell/panel_per_chat_test.dart' show decisionThenPage;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'pages_test.dart' show decodeStill;

// Each chat's own side panel (A60), against the shell page's chat state:
// Search's decision beside Search, after the decisions page was opened
// beside Design pages, and the page beside Design pages again.

/// Search's decision beside Search and the decisions page beside Design
/// pages, in [brightness], in a desktop window: Design pages open, its
/// page drawn docked.
Future<void> bothPanels(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  await decisionThenPage(
    tester,
    KestrelPages.backend(),
    web,
    frame: FakeFrame(),
  );
  await decodeStill(tester);
}

/// Opens [chat], lets its panel come, and draws what it shows.
Future<void> goTo(WidgetTester tester, ChatId chat) async {
  await showChat(tester, chat);
  await letPageSettle(tester);
  await decodeStill(tester);
}

void main() {
  testWidgets(
    'Given the decisions page beside Design pages and Search\'s decision beside Search, in the light theme, '
    'when Search opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await bothPanels(tester, Brightness.light);
      await goTo(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'panel-own.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages and Search\'s decision beside Search, in the dark theme, '
    'when Search opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await bothPanels(tester, Brightness.dark);
      await goTo(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'panel-own.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages and Search\'s decision beside Search, in the light theme, '
    'when Search opens, then Design pages again, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await bothPanels(tester, Brightness.light);
      await goTo(tester, ChatState.search.id);
      await goTo(tester, PagesPage.chat.id);

      final size = await captureWindow(tester, 'panel-back.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages and Search\'s decision beside Search, in the dark theme, '
    'when Search opens, then Design pages again, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await bothPanels(tester, Brightness.dark);
      await goTo(tester, ChatState.search.id);
      await goTo(tester, PagesPage.chat.id);

      final size = await captureWindow(tester, 'panel-back.dark');

      expect(size, desktopDrawing);
    },
  );
}
