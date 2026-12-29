import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_decision.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/system.dart';
import '../support/begun.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/app.dart' show showChat;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'begun_on_devices_test.dart' show phoneWritesInP8;
import 'begun_stays_test.dart' show ruleStands;
import 'not_sent_in_every_box_test.dart' show replyFields;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'reply_card_test.dart' show replyInThreadFrom;

// Captures of what you've begun writing where it comes back (A533), for the
// coordinator: a decision's box with your phone's picture and file in it, a
// new thread's card under New after a quit, and a page's new note open again
// where it was.

/// Begins a note on the rule of Design pages' page with [start], quits, and
/// opens the page again with it.
Future<void> _noteAgain(
  WidgetTester tester,
  Future<void> Function(FakePageWeb web) start,
) async {
  final web = FakePageWeb();
  await start(web);
  await openPageIn(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
  await type(tester, pageWords, 'Too hard for real projects?');
  await closeRuddr(tester);

  final again = FakePageWeb();
  await start(again);
  await openPageIn(tester);
  ruleStands(again);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given your phone's words, picture and file in P8's box on the desktop, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await phoneWritesInP8(backend);
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await decodePictures(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'a533/decision.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your words, picture and file in P8's box on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = DecisionsPage.backend();
      await phoneWritesInP8(backend);
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      await decodePictures(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'a533/decision.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a new thread begun from your ask, Ruddr quit and opened on its Threads, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await replyInThreadFrom(tester, Threaded.askThreads.text);
      await type(tester, replyFields.last, 'Which come first?');
      await closeRuddr(tester);
      await showThreads(tester, backend);

      final size = await captureWindow(tester, 'a533/thread.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the rule of Design pages' page, Ruddr quit and the page opened again, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = PagesPage.backend();
      await _noteAgain(tester, (web) => startWithPage(tester, backend, web));

      final size = await captureWindow(tester, 'a533/page.desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the rule of Design pages' page on the phone, Ruddr quit and the page opened again, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = PagesPage.backend();
      await _noteAgain(tester, (web) async {
        await startPhoneWithPage(tester, backend, web);
        await showChat(tester, PagesPage.chat.id);
      });

      final size = await captureWindow(tester, 'a533/page.phone.light');

      expect(size, phoneDrawing);
    },
  );
}
