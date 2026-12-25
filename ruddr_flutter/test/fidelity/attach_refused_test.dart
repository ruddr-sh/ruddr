import 'package:dbus/dbus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';
import '../shell/notes_test.dart' show reportedWhile;
import 'phone_chat_test.dart' show rowOf;

/// A picker that a Mac refuses, as it did an app with no entitlement (A538).
GivenImages refusedByTheMac() => GivenImages(
  refusal: PlatformException(
    code: 'ENTITLEMENT_NOT_FOUND',
    message:
        'Either the Read-Only or Read-Write entitlement is required for this '
        'action.',
  ),
);

/// A file dialog that Linux refuses, as its portal does an app whose folder in
/// /proc it can't open (L634).
GivenImages refusedByLinux() => GivenImages(
  refusal: DBusAccessDeniedException(
    DBusMethodErrorResponse.accessDenied(
      'Portal operation not allowed: Unable to open /proc/1421/root',
    ),
  ),
);

/// Presses the open chat's clip, whose refusal the app reports too, and
/// waits out what that moves.
Future<void> pressClip(WidgetTester tester) async {
  await reportedWhile(() async {
    await tester.tap(findGlyph(Glyphs.clip));
    await tester.pump();
  });
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Search open in the light theme, the system's file picker refusing, "
    'when you click Attach an image and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [refusedByTheMac().override],
      );
      await showChat(tester, ChatState.search.id);

      await pressClip(tester);
      final size = await captureWindow(tester, 'attach-refused.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open in the dark theme, the system's file picker refusing, "
    'when you click Attach an image and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [refusedByTheMac().override],
      );
      await showChat(tester, ChatState.search.id);

      await pressClip(tester);
      final size = await captureWindow(tester, 'attach-refused.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open in the light theme, Linux's file dialog refused, "
    'when you click Attach an image and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [refusedByLinux().override],
      );
      await showChat(tester, ChatState.search.id);

      await pressClip(tester);
      final size = await captureWindow(tester, 'attach-refused-linux.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open in the dark theme, Linux's file dialog refused, "
    'when you click Attach an image and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [refusedByLinux().override],
      );
      await showChat(tester, ChatState.search.id);

      await pressClip(tester);
      final size = await captureWindow(tester, 'attach-refused-linux.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat on the phone in the light theme, the system's file picker refusing, "
    'when you tap Attach an image and the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        overrides: [refusedByTheMac().override],
      );
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      await pressClip(tester);
      final size = await captureWindow(tester, 'phone-attach-refused.light');

      expect(size, phoneScreen);
    },
  );
}
