import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/page_screen_test.dart' show firstRulePressed;
import '../shell/dropped_pages_test.dart' show at1422;
import '../shell/page_holder_test.dart' show at1358, ruleClicked;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';

// A page names the chat that holds it (navigation/p6 A), in A100's
// captures, each by its state and width: bar, the decisions page docked,
// its bar naming it once, Design pages in its title's tip (page-bar/p1 A);
// note, a new note in its margin, its field
// for Design pages' agent; sheet, the same on the phone; moved, Design
// pages' thread once Brief's agent opened the page, its line where its
// card stood.

/// The decisions page docked in Design pages' panel in [brightness], in a
/// desktop window as big as the design pages draw it.
Future<FakePageWeb> showBarState(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb();
  await startWithPage(tester, KestrelPages.backend(), web, frame: FakeFrame());
  await openPageIn(tester);
  return web;
}

/// The decisions page docked in [brightness], a click with Note on noting
/// its rule.
Future<void> showNoteState(WidgetTester tester, Brightness brightness) async {
  final web = await showBarState(tester, brightness);
  web.shown.tell(ruleClicked(web.shown.sizes.last));
  await letPageSettle(tester);
}

/// The decisions page full screen on the phone in [brightness], a long
/// press noting its first rule.
Future<void> showSheetState(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb();
  await startPhoneWithPage(tester, KestrelPages.backend(), web);
  await openPageIn(tester, id: PagesPage.id);
  web.shown.tell(firstRulePressed(web.shown.sizes.last));
  await letPageSettle(tester);
}

/// Design pages in [brightness] once Brief's agent opened the decisions
/// page at 14:22, which moved it to Brief.
Future<void> showMovedState(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = KestrelPages.backend();
  await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
  anotherAgentOpens(
    backend,
    KestrelPages.decisions,
    to: DecisionsPage.brief.id,
    at: at1422,
    held: at1358,
  );
  await deliver(tester);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given the decisions page docked in Design pages' panel in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showBarState(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'a100/bar.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked in Design pages' panel in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showBarState(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a100/bar.1280.dark'), desktopDrawing);
    },
  );

  testWidgets(
    'Given a new note on the decisions page in its margin in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showNoteState(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'a100/note.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given a new note on the decisions page in its margin in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showNoteState(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'a100/note.1280.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a new note on the decisions page in the phone's sheet in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showSheetState(tester, Brightness.light);

      expect(await captureWindow(tester, 'a100/sheet.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given a new note on the decisions page in the phone's sheet in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showSheetState(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a100/sheet.412.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages once Brief's agent opened the decisions page in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showMovedState(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'a100/moved.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Design pages once Brief's agent opened the decisions page in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showMovedState(tester, Brightness.dark);

      expect(
        await captureWindow(tester, 'a100/moved.1280.dark'),
        desktopDrawing,
      );
    },
  );
}
