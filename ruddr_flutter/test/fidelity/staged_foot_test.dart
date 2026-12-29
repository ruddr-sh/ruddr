import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/on_its_way_test.dart' show send;
import '../shell/staged_test.dart' show efforts;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing, setPhoneDrawingSize;
import '../support/system.dart';

// A message on its way under Cancel, over the tab of what's staged (A555;
// design page 22): the thread ends above the tab.

/// Search in [brightness], [efforts] staged, and B it is. sent with the
/// server out of reach.
Future<void> showOnItsWayOverTheTab(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = CutOff(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: ChatState.searchThread},
    clock: drawingClock(),
  )..stageElsewhere(ChatState.search.id, efforts);
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await showChat(tester, ChatState.search.id);
  backend.goAway();
  await send(tester, 'B it is.');
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Search open on the desktop in the light theme, On the picker's card, keep the efforts on one row. staged, "
    'when B it is. is sent with the server out of reach and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showOnItsWayOverTheTab(tester, Brightness.light);

      final size = await captureWindow(tester, 'staged-foot.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open on the desktop in the dark theme, On the picker's card, keep the efforts on one row. staged, "
    'when B it is. is sent with the server out of reach and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showOnItsWayOverTheTab(tester, Brightness.dark);

      final size = await captureWindow(tester, 'staged-foot.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open on the phone in the light theme, On the picker's card, keep the efforts on one row. staged, "
    'when B it is. is sent with the computer out of reach and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showOnItsWayOverTheTab(tester, Brightness.light);

      final size = await captureWindow(tester, 'staged-foot-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search open on the phone in the dark theme, On the picker's card, keep the efforts on one row. staged, "
    'when B it is. is sent with the computer out of reach and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showOnItsWayOverTheTab(tester, Brightness.dark);

      final size = await captureWindow(tester, 'staged-foot-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
