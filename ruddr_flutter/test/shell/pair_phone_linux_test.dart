import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/pair_phone.dart';

// Pair a phone on a Linux PC (S573; phone.md, *On your own Wi-Fi*), whose
// server answers your network itself, as a Mac's does: it's in the R's menu,
// signed in or not, with nothing to allow before its QR, which carries the
// PC's ways in, and it says this PC.

/// The time the server and the window tell.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 21, 14, 30));

/// A Linux PC named studio, as its info tells it.
const linux = Machine(host: 'studio', name: 'studio', os: 'Ubuntu 24.04');

/// It on its Wi-Fi, wlp2s0 at 192.168.1.23, which it calls the internet
/// from, and on its tailnet at 100.101.102.103, with Docker's bridge.
const onWifiAndTailnet = LinuxTable(
  [
    (address: '127.0.0.1', name: 'lo', interface: 1),
    (address: '172.17.0.1', name: 'docker0', interface: 4),
    (address: '100.101.102.103', name: 'tailscale0', interface: 7),
    (address: '192.168.1.23', name: 'wlp2s0', interface: 3),
  ],
  from: '192.168.1.23',
  hardware: {'wlp2s0'},
  tunnels: {'tailscale0'},
);

/// What its QR carries: its Wi-Fi's address, then its tailnet's, the code
/// the server gives first, its key and the PC's name.
const itsQr = PairingQr(
  addresses: ['192.168.1.23', '100.101.102.103'],
  port: 8744,
  code: 'KTF4QX',
  key: FakeBackend.phoneKey,
  name: 'studio',
);

void main() {
  testWidgets(
    'Given Ruddr signed in on a Linux PC named studio, on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, with Docker\'s bridge at 172.17.0.1, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address, then the tailnet's.",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock, machine: linux),
        clock: clock,
        network: onWifiAndTailnet,
      );

      await openPairPhone(tester);

      expect(qrShown(tester), itsQr);
    },
  );

  testWidgets(
    'Given Ruddr signing in through your browser on a Linux PC named studio, on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address, then the tailnet's.",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: SigningIn(
            link: FakeBackend.signInLink,
            endsAt: DateTime(2026, 12, 21, 14, 45),
          ),
          clock: clock,
          machine: linux,
        ),
        clock: clock,
        network: onWifiAndTailnet,
      );

      await openPairPhone(tester);

      expect(qrShown(tester), itsQr);
    },
  );

  testWidgets(
    'Given Ruddr signed out on a Linux PC named studio, on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address, then the tailnet's.",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: clock,
          machine: linux,
        ),
        clock: clock,
        network: onWifiAndTailnet,
      );

      await openPairPhone(tester);

      expect(qrShown(tester), itsQr);
    },
  );

  testWidgets(
    'Given Ruddr on a Linux PC named studio, on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    'then its lede and its lock row say this PC, and nothing in its panel says Mac.',
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock, machine: linux),
        clock: clock,
        network: onWifiAndTailnet,
      );

      await openPairPhone(tester);

      expect(
        (
          lede: inPairPanel(
            find.text(
              'With your phone connected on the same Wi-Fi as this PC, '
              'open Ruddr and scan the QR code.',
            ),
          ).evaluate().length,
          lock: inPairPanel(
            find.text(
              "The QR code also carries this PC's key, which the phone checks",
            ),
          ).evaluate().length,
          mac: inPairPanel(
            find.textContaining(RegExp(r'\bMac\b')),
          ).evaluate().length,
        ),
        (lede: 1, lock: 1, mac: 0),
      );
    },
  );
}
