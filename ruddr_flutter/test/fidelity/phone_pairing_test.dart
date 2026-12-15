import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';

import '../shell/pairing_test.dart' show onPhoneFoot;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of the phone's Home while it pairs (L401), for the coordinator
// to hold to design page 84's phone (design/phone/network.html): its foot
// saying it is pairing with This PC, beside Ruddr's working face, once the
// code its server pushes has been on its way as long as a wait holds
// before it shows. The shell page's chats at rest.

/// Starts the app at the phone drawing's size, in [brightness], on the
/// shell page's chats at rest and the PC, waiting for the code its server
/// pushes it, and lets the wait show and its line come in.
Future<void> showPhonePairing(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(machine: MachineDrawn.pc, chats: ChatState.atRest)
    ..pairing.value = AppPairing.waiting;
  await showPhone(tester, backend);
  await tester.pump(onItsWayAfter);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given Home on the phone waiting for the code its server pushes it, in the light theme, '
    'when the window is captured, '
    'then the capture shows its foot pairing with This PC, at the size of a phone drawing.',
    (tester) async {
      await showPhonePairing(tester, Brightness.light);

      final size = await captureWindow(tester, 'l401/phone-pairing.light');

      expect(
        (size, onPhoneFoot('Pairing with This PC…').evaluate().length),
        (phoneDrawing, 1),
      );
    },
  );

  testWidgets(
    'Given Home on the phone waiting for the code its server pushes it, in the dark theme, '
    'when the window is captured, '
    'then the capture shows its foot pairing with This PC, at the size of a phone drawing.',
    (tester) async {
      await showPhonePairing(tester, Brightness.dark);

      final size = await captureWindow(tester, 'l401/phone-pairing.dark');

      expect(
        (size, onPhoneFoot('Pairing with This PC…').evaluate().length),
        (phoneDrawing, 1),
      );
    },
  );
}
