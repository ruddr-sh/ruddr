import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/keys.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/system.dart';
import 'phone_keys_test.dart' show openOver;
import 'tablet_test.dart' show tablet;

// Keys on the phone and a tablet with a keyboard attached (A660), as Ctrl+/
// opens it over a chat: the phone's sheet, one column on a phone and two on a
// tablet, with only the keys that work there. For the coordinator to see.

/// Draws Keys over Design pages on a screen [size] large, in [brightness].
Future<void> drawKeys(
  WidgetTester tester,
  Size size,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await openOver(tester, size);
  await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    'Given Keys open over Design pages on a phone, in the light theme, '
    'when the window is captured, '
    'then the capture is as large as its screen.',
    (tester) async {
      await drawKeys(tester, phoneDrawing, Brightness.light);

      expect(
        await captureWindow(tester, 'a660/keys-phone.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    'Given Keys open over Design pages on a phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is as large as its screen.',
    (tester) async {
      await drawKeys(tester, phoneDrawing, Brightness.dark);

      expect(await captureWindow(tester, 'a660/keys-phone.dark'), phoneDrawing);
    },
  );

  testWidgets(
    'Given Keys open over Design pages on a tablet, in the light theme, '
    'when the window is captured, '
    'then the capture is as large as its screen.',
    (tester) async {
      await drawKeys(tester, tablet, Brightness.light);

      expect(await captureWindow(tester, 'a660/keys-tablet.light'), tablet);
    },
  );

  testWidgets(
    'Given Keys open over Design pages on a tablet, in the dark theme, '
    'when the window is captured, '
    'then the capture is as large as its screen.',
    (tester) async {
      await drawKeys(tester, tablet, Brightness.dark);

      expect(await captureWindow(tester, 'a660/keys-tablet.dark'), tablet);
    },
  );
}
