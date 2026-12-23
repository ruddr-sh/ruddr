import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'unpair_test.dart' show tapOnPhone, unpairLink;

// Captures of Unpair… on the phone (S574; design page 102, its phone's In
// Machine and Unpair?), each in the light theme and the dark, at the
// drawing's size, for the coordinator to hold to the page: Machine's head,
// and its question at the centre of the dimmed screen.

/// The phone paired with Studio-PC, the machine page's PC, its Machine sheet
/// open over the shell page's chats at rest, in [brightness].
Future<void> showMachine(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    chats: ChatState.atRest,
    machine: MachineDrawn.pc.copyWith(name: 'Studio-PC'),
  )..pairedPc.value = studioKept;
  await showPairingPhone(tester, backend, scanner: StillScanner());
  await openMachineSheet(tester);
}

void main() {
  testWidgets(
    "Given the phone paired with Studio-PC, Machine's sheet open, in the light theme, "
    'when its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showMachine(tester, Brightness.light);

      final size = await captureWindow(tester, 'unpair-machine.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone paired with Studio-PC, Machine's sheet open, in the dark theme, "
    'when its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showMachine(tester, Brightness.dark);

      final size = await captureWindow(tester, 'unpair-machine.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone paired with Studio-PC, Machine's sheet open, in the light theme, "
    'when Unpair… is tapped and its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showMachine(tester, Brightness.light);
      await tapOnPhone(tester, unpairLink);

      final size = await captureWindow(tester, 'unpair-phone-ask.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone paired with Studio-PC, Machine's sheet open, in the dark theme, "
    'when Unpair… is tapped and its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showMachine(tester, Brightness.dark);
      await tapOnPhone(tester, unpairLink);

      final size = await captureWindow(tester, 'unpair-phone-ask.dark');

      expect(size, phoneDrawing);
    },
  );
}
