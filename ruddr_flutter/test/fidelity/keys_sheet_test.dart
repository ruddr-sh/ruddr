import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'sign_in_test.dart' show drawIn;

// Keys as design page 97 v4 draws it (A394; small-r2/p2 A, p4 B), at its
// window's size, Search open: the sheet over the window, as Ctrl+/ opens
// it (state a), and the R's menu with its Keys row (state ra). Made-up
// chats, each a still.

/// Draws the window in [brightness], Search open, Keys' sheet come down
/// over it as Ctrl+/ opens it.
Future<void> drawKeys(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
  await settle(tester);
}

void main() {
  testWidgets("Given Keys' sheet open over Search, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawKeys(tester, Brightness.light);

    expect(await captureWindow(tester, 'a394/keys.light'), desktopDrawing);
  });

  testWidgets("Given Keys' sheet open over Search, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawKeys(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a394/keys.dark'), desktopDrawing);
  });

  testWidgets(
    "Given Ruddr signed in, the R's menu risen with its Keys row, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawIn(tester, Brightness.light);

      expect(await captureWindow(tester, 'a394/r-menu.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in, the R's menu risen with its Keys row, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawIn(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a394/r-menu.dark'), desktopDrawing);
    },
  );
}
