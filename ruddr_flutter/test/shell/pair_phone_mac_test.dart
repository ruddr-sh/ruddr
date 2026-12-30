import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show inMenuToast;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';

// Pair a phone on a Mac (S573; phone.md, *On your own Wi-Fi*), whose server
// answers your network itself: it's in the R's menu, signed in or not, with
// nothing to allow before its QR, which carries the Mac's ways in, and it
// says this Mac.

/// The time the server and the window tell.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 21, 14, 30));

/// A Mac named studio, as its info tells it.
const mac = Machine(host: 'studio', name: 'studio', os: 'macOS 27');

/// It on its Wi-Fi, en0 at 192.168.1.23, which it calls the internet from,
/// and on no tailnet.
const onWifiAlone = MacTable([
  (address: '127.0.0.1', name: 'lo0', interface: 1),
  (address: '192.168.1.23', name: 'en0', interface: 11),
], from: '192.168.1.23');

/// What a QR of [addresses] carries besides: the code the server gives
/// first, its key and the Mac's name.
PairingQr qrOf(List<String> addresses) => PairingQr(
  addresses: addresses,
  port: 8744,
  code: 'KTF4QX',
  key: FakeBackend.phoneKey,
  name: 'studio',
);

void main() {
  testWidgets(
    'Given Ruddr signed in on a Mac named studio, on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address, then the tailnet's.",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock, machine: mac),
        clock: clock,
        network: const MacTable([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
          (address: '100.101.102.103', name: 'utun4', interface: 22),
          (address: '192.168.1.23', name: 'en0', interface: 11),
        ], from: '192.168.1.23'),
      );

      await openPairPhone(tester);

      expect(qrShown(tester), qrOf(['192.168.1.23', '100.101.102.103']));
    },
  );

  testWidgets(
    'Given Ruddr signing in through your browser on a Mac named studio, on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address.",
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
          machine: mac,
        ),
        clock: clock,
        network: onWifiAlone,
      );

      await openPairPhone(tester);

      expect(qrShown(tester), qrOf(['192.168.1.23']));
    },
  );

  testWidgets(
    'Given Ruddr signed out on a Mac named studio, on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR at once, of the Wi-Fi's address.",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: clock,
          machine: mac,
        ),
        clock: clock,
        network: onWifiAlone,
      );

      await openPairPhone(tester);

      expect(qrShown(tester), qrOf(['192.168.1.23']));
    },
  );

  testWidgets(
    'Given Ruddr on a Mac named studio, on no network, '
    'when Pair a phone is clicked in the R\'s menu, '
    'then its panel says in the code\'s place that this Mac isn\'t on a network your phone can reach.',
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock, machine: mac),
        clock: clock,
        network: const MacTable([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
        ], from: null),
      );

      await openPairPhone(tester);
      await settle(tester);

      expect(
        (
          why: inPairPanel(
            find.text(
              "This Mac isn't on a network your phone can reach. Connect it to "
              'your Wi-Fi.',
            ),
          ).evaluate().length,
          code: pairingQrCode.evaluate().length,
        ),
        (why: 1, code: 0),
      );
    },
  );

  group('Given Ruddr on a Mac named studio, on its Wi-Fi at 192.168.1.23,', () {
    late Clock clock;
    late FakeBackend backend;

    setUp(() {
      clock = halfPastTwo();
      backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        machine: mac,
      );
    });

    Future<void> start(WidgetTester tester) =>
        startPairing(tester, backend, clock: clock, network: onWifiAlone);

    testWidgets(
      'when Pair a phone is clicked in the R\'s menu, '
      'then its lede and its lock row say this Mac, and nothing in its panel says PC.',
      (tester) async {
        await start(tester);

        await openPairPhone(tester);

        expect(
          (
            lede: inPairPanel(
              find.text(
                'With your phone connected on the same Wi-Fi as this Mac, '
                'open Ruddr and scan the QR code.',
              ),
            ).evaluate().length,
            lock: inPairPanel(
              find.text(
                "The QR code also carries this Mac's key, which the phone checks",
              ),
            ).evaluate().length,
            pc: inPairPanel(find.textContaining('PC')).evaluate().length,
          ),
          (lede: 1, lock: 1, pc: 0),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened and Can't scan? clicked, "
      'then its square reads the address 192.168.1.23:8744 and the code KTF 4QX, and nothing in its panel says PC.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await clickInPairPanel(tester, find.text("Can't scan?"));

        expect(
          (
            address: inPairPanel(
              find.text('192.168.1.23:8744'),
            ).evaluate().length,
            code: inPairPanel(find.text('KTF 4QX')).evaluate().length,
            pc: inPairPanel(find.textContaining('PC')).evaluate().length,
          ),
          (address: 1, code: 1, pc: 0),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened and a phone on Android pairs with its code, '
      'then a toast says "Your Android phone is paired", over "It reaches Ruddr on this Wi-Fi."',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        backend.phonePairs(system: 'Android');
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            head: inMenuToast(
              find.text('Your Android phone is paired'),
            ).evaluate().length,
            line: inMenuToast(
              find.text('It reaches Ruddr on this Wi-Fi.'),
            ).evaluate().length,
          ),
          (head: 1, line: 1),
        );
      },
    );
  });

  testWidgets(
    'Given Ruddr on Windows, its server in WSL, on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    'then its lede and its lock row say this PC, and nothing in its panel says Mac.',
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          clock: clock,
          machine: const Machine(
            host: 'studio',
            name: 'studio',
            os: 'Windows 11',
            vm: 'WSL',
          ),
        ),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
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
