import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/wifi_firewall.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pair_phone.dart';
import '../support/system.dart';
import '../support/wifi_forward.dart';

// Captures of Pair a phone before Windows lets your phone reach Ruddr
// (design page 84, #desk-allow and #desk-blocked; A310), for the
// coordinator to hold to the page: Ruddr's ask before Windows', and
// Windows' no on a Wi-Fi marked Public, its panel risen from the R at the
// owner's window.

/// Opens Pair a phone at the owner's window, this PC on its Wi-Fi at
/// 192.168.1.23 and its tailnet at 100.101.102.103, the forwarding standing
/// as [kept] keeps it and Windows' rules doing [now].
Future<void> showForwarding(
  WidgetTester tester, {
  required KeptHere kept,
  required WifiFirewallRead now,
}) async {
  setDesktopDrawingSize(tester);
  final clock = drawingClock(DateTime(2026, 12, 13, 14, 30));
  await startForwarding(
    tester,
    FakeBackend(chats: ChatState.atRest, clock: clock),
    clock: clock,
    network: TableNetwork([
      (address: '192.168.1.23', interface: 12),
      (address: '100.101.102.103', interface: 9),
    ], routed: 12),
    firewall: AnsweringFirewall(now),
    relay: ListenLog(),
    kept: kept,
    packaged: false,
  );
  await openPairPhone(tester);
}

void main() {
  testWidgets(
    "Given Pair a phone opened for the first time, Windows with no rule for the app, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showForwarding(tester, kept: KeptHere(), now: unasked);

      final size = await captureWindow(tester, 'wifi-allow.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Pair a phone opened for the first time, Windows with no rule for the app, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showForwarding(tester, kept: KeptHere(), now: unasked);

      final size = await captureWindow(tester, 'wifi-allow.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Pair a phone opened after Windows told no on a Wi-Fi marked Public, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showForwarding(
        tester,
        kept: KeptHere((allowed: true, last: blockedOnPublic)),
        now: blockedOnPublic,
      );

      final size = await captureWindow(tester, 'wifi-blocked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Pair a phone opened after Windows told no on a Wi-Fi marked Public, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showForwarding(
        tester,
        kept: KeptHere((allowed: true, last: blockedOnPublic)),
        now: blockedOnPublic,
      );

      final size = await captureWindow(tester, 'wifi-blocked.dark');

      expect(size, desktopDrawing);
    },
  );
}
