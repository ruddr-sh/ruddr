import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;

import '../support/captures.dart';
import '../support/first_minutes.dart';
import '../support/system.dart';

// The window while a Linux keyring asks for its password, captured (A542):
// Ruddr's stop on a first start, light and dark, and the chat's place on a
// later one, light and dark, and as narrow as the phone's frame.

final linux = TargetPlatformVariant.only(TargetPlatform.linux);

/// What opens the demo, as the app's window has it.
final triesDemo = tryDemoProvider.overrideWithValue(() {});

void main() {
  testWidgets(
    "Given Linux's first start, the keyring asking for its password, and the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
      await startFirst(tester, backend, overrides: [triesDemo]);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-locked.linux');

      expect(size, desktopDrawing);
    },
    variant: linux,
  );

  testWidgets(
    "Given Linux's first start, the keyring asking for its password, and the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
      await startFirst(tester, backend, overrides: [triesDemo]);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-locked.linux.dark');

      expect(size, desktopDrawing);
    },
    variant: linux,
  );

  testWidgets(
    'Given the window past its first start on Linux, the keyring asking for its password, and the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
      await startFirst(tester, backend, later: true);
      await letItMove(tester);

      final size = await captureWindow(tester, 'keyring-locked');

      expect(size, desktopDrawing);
    },
    variant: linux,
  );

  testWidgets(
    'Given the window past its first start on Linux, the keyring asking for its password, and the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
      await startFirst(tester, backend, later: true);
      await letItMove(tester);

      final size = await captureWindow(tester, 'keyring-locked.dark');

      expect(size, desktopDrawing);
    },
    variant: linux,
  );

  testWidgets(
    "Given the window past its first start on Linux, as narrow as the phone's frame, the keyring asking for its password, and the light theme, "
    'when the window is captured, '
    'then the capture is 500 by 700.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
      await startFirst(
        tester,
        backend,
        later: true,
        window: const Size(500, 700),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'keyring-locked.narrow');

      expect(size, const Size(500, 700));
    },
    variant: linux,
  );
}
