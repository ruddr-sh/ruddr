import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/alerts.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'formatted_bubble_test.dart' show answer, searchWith;

// Captures of GitHub's five alerts in an answer (A714), for the coordinator to
// look at: on the desktop and the phone, light and dark.

final _alerts = answer('Before you go:\n\n$fiveAlerts');

void main() {
  testWidgets(
    "Given an answer holding GitHub's five alerts, open in Search's chat on the desktop, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_alerts]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a714/desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given an answer holding GitHub's five alerts, open in Search's chat on the desktop, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_alerts]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a714/desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given an answer holding GitHub's five alerts, open in Search's chat on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_alerts]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a714/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an answer holding GitHub's five alerts, open in Search's chat on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_alerts]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a714/phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
