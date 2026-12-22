import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart' show startChatProvider;
import 'package:ruddr_flutter/src/shell/pc_network.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pair_phone.dart';
import '../support/system.dart';

// Captures of Pair a phone (design page 84, #desk-qr-side and
// #desk-qr-side-cant), for the coordinator to hold to the page: its panel
// risen from the R at the owner's window, the QR at its side, and Can't
// scan?'s words in its square, 48 s after it opened, as the page's 4:12.

/// The shell page's chats at rest, at the page's 14:30, on a machine named
/// Studio-PC.
FakeBackend pairingBackend() => FakeBackend(
  chats: ChatState.atRest,
  clock: drawingClock(DateTime(2026, 12, 13, 14, 30)),
  machine: const Machine(name: 'Studio-PC'),
);

/// What the QR carries: this PC's ways in, the code the server gives
/// first, its key and its name.
final pairingPayload = const PairingQr(
  addresses: ['192.168.1.23', '100.101.102.103'],
  port: 8744,
  code: 'KTF4QX',
  key: FakeBackend.phoneKey,
  name: 'Studio-PC',
).payload;

/// This PC on its Wi-Fi at 192.168.1.23, the interface Windows routes
/// through, on its tailnet at 100.101.102.103, and WSL's vEthernet at
/// 172.29.160.1.
final pcOnWiFi = TableNetwork([
  (address: '127.0.0.1', interface: 1),
  (address: '192.168.1.23', interface: 12),
  (address: '172.29.160.1', interface: 41),
  (address: '100.101.102.103', interface: 9),
], routed: 12);

/// The same chats on a Mac named studio (S573), whose panel says this Mac.
FakeBackend macBackend() => FakeBackend(
  chats: ChatState.atRest,
  clock: drawingClock(DateTime(2026, 12, 13, 14, 30)),
  machine: const Machine(name: 'studio', os: 'macOS 27'),
);

/// It on its Wi-Fi, en0 at 192.168.1.23, and on its tailnet at
/// 100.101.102.103.
const macOnWifi = MacTable([
  (address: '127.0.0.1', name: 'lo0', interface: 1),
  (address: '192.168.1.23', name: 'en0', interface: 11),
  (address: '100.101.102.103', name: 'utun4', interface: 22),
], from: '192.168.1.23');

/// Opens Pair a phone at the owner's window on [backend], on [network],
/// this PC's Wi-Fi unless it's named, Search's chat open, and lets 48 s of
/// its code go by.
Future<void> showPairing(
  WidgetTester tester,
  FakeBackend backend, {
  PcNetwork? network,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(DateTime(2026, 12, 13, 14, 30)),
    overrides: [
      pcNetworkProvider.overrideWithValue(network ?? pcOnWiFi),
      // Search open, as on the page.
      startChatProvider.overrideWithValue(ChatState.search.id),
    ],
  );
  await deliver(tester);
  await openPairPhone(tester);
  await tester.pump(const Duration(seconds: 48));
}

void main() {
  testWidgets(
    'Given Pair a phone open for 48 s, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing, its QR drawn with its code's modules.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPairing(tester, pairingBackend());

      final size = await captureWindow(tester, 'pair-phone-qr.light');
      final drawn = await qrDrawn(
        tester,
        count: qrModules(pairingPayload).length,
      );

      expect(
        (size: size, modules: drawn.join('\n')),
        (size: desktopDrawing, modules: qrModules(pairingPayload).join('\n')),
      );
    },
  );

  testWidgets(
    'Given Pair a phone open for 48 s, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing, its QR drawn with its code's modules.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPairing(tester, pairingBackend());

      final size = await captureWindow(tester, 'pair-phone-qr.dark');
      final drawn = await qrDrawn(
        tester,
        count: qrModules(pairingPayload).length,
      );

      expect(
        (size: size, modules: drawn.join('\n')),
        (size: desktopDrawing, modules: qrModules(pairingPayload).join('\n')),
      );
    },
  );

  testWidgets(
    "Given Pair a phone open for 48 s, in the light theme, "
    "when Can't scan? is clicked and the window is captured, "
    "then the capture is the size of a desktop drawing, its square reading the code.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPairing(tester, pairingBackend());
      await clickInPairPanel(tester, find.text("Can't scan?"));

      final size = await captureWindow(tester, 'pair-phone-cant.light');

      expect(
        (size: size, code: inPairPanel(find.text('KTF 4QX')).evaluate().length),
        (size: desktopDrawing, code: 1),
      );
    },
  );

  testWidgets(
    "Given Pair a phone open for 48 s, in the dark theme, "
    "when Can't scan? is clicked and the window is captured, "
    "then the capture is the size of a desktop drawing, its square reading the code.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPairing(tester, pairingBackend());
      await clickInPairPanel(tester, find.text("Can't scan?"));

      final size = await captureWindow(tester, 'pair-phone-cant.dark');

      expect(
        (size: size, code: inPairPanel(find.text('KTF 4QX')).evaluate().length),
        (size: desktopDrawing, code: 1),
      );
    },
  );

  testWidgets(
    'Given Pair a phone open for 48 s on a Mac, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing, its lede saying this Mac.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPairing(tester, macBackend(), network: macOnWifi);

      final size = await captureWindow(tester, 'pair-phone-mac.light');

      expect(
        (
          size: size,
          lede: inPairPanel(
            find.textContaining('the same Wi-Fi as this Mac'),
          ).evaluate().length,
        ),
        (size: desktopDrawing, lede: 1),
      );
    },
  );

  testWidgets(
    'Given Pair a phone open for 48 s on a Mac, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing, its lede saying this Mac.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPairing(tester, macBackend(), network: macOnWifi);

      final size = await captureWindow(tester, 'pair-phone-mac.dark');

      expect(
        (
          size: size,
          lede: inPairPanel(
            find.textContaining('the same Wi-Fi as this Mac'),
          ).evaluate().length,
        ),
        (size: desktopDrawing, lede: 1),
      );
    },
  );
}
