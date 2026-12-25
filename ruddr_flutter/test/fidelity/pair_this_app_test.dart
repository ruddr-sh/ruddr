import 'dart:async';
import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;

import '../support/captures.dart';
import '../support/first_minutes.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/system.dart';

// Pair this app captured (A537), light and dark: Ruddr's stop on a first
// start whose computer another app holds the pairing of, with Try a demo
// beside it, as it offers and as it pairs, and in a window 500 by 700, the
// phone's frame; and the foot of a window past its first start.

final windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// What opens the demo, as the app's window has it.
final triesDemo = tryDemoProvider.overrideWithValue(() {});

void main() {
  testWidgets(
    'Given Ruddr put in again on a Windows PC whose server holds the pairing of the app before it, and the light theme, '
    'when its stop shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet()..pairing.value = AppPairing.heldHere;
      await startFirst(tester, backend, overrides: [triesDemo]);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-pair.windows');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    'Given Ruddr put in again on a Windows PC whose server holds the pairing of the app before it, and the dark theme, '
    'when its stop shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet()..pairing.value = AppPairing.heldHere;
      await startFirst(tester, backend, overrides: [triesDemo]);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-pair.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    'Given Ruddr put in again on a Windows PC whose server holds the pairing of the app before it, and the light theme, '
    'when Pair this app is pressed, the server yet to answer, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final answer = Completer<void>();
      addTearDown(answer.complete);
      final backend = notAnsweringYet()
        ..pairing.value = AppPairing.heldHere
        ..claiming = answer.future;
      await startFirst(tester, backend, overrides: [triesDemo]);
      await letItMove(tester);
      await tester.tap(firstButton('Pair this app'));
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-pairing.windows');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    "Given Ruddr put in again on a Windows PC whose server holds the pairing of the app before it, in a window 500 by 700, the phone's frame, and the light theme, "
    'when its stop shows and the window is captured, '
    'then the capture is 500 by 700.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet()..pairing.value = AppPairing.heldHere;
      await startFirst(
        tester,
        backend,
        window: const Size(500, 700),
        overrides: [triesDemo],
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-pair.narrow');

      expect(size, const Size(500, 700));
    },
    variant: windows,
  );

  testWidgets(
    "Given the window on its server's own computer, past its first start, another app holding the pairing, and the light theme, "
    'when it shows and is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(machine: MachineDrawn.pc)
        ..pairing.value = AppPairing.heldHere;
      await showDesktop(tester, backend);

      final size = await captureWindow(tester, 'foot-pair');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );

  testWidgets(
    "Given the window on its server's own computer, past its first start, another app holding the pairing, and the dark theme, "
    'when it shows and is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = FakeBackend(machine: MachineDrawn.pc)
        ..pairing.value = AppPairing.heldHere;
      await showDesktop(tester, backend);

      final size = await captureWindow(tester, 'foot-pair.dark');

      expect(size, desktopDrawing);
    },
    variant: windows,
  );
}
