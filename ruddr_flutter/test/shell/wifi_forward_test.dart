import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/wifi_forward.dart';

// Ruddr's Windows app forwards your Wi-Fi to the server, after one Allow
// (A310; phone.md, *On your own Wi-Fi*; design page 84, #desk-allow and
// #desk-blocked; phone-net/p2 A): the first time, Ruddr asks before Windows
// does, and Allow listens on the QR's addresses, which brings Windows' own
// ask; told no, the panel says how to undo it, and Try again asks again;
// from then on it listens as the app starts, opens Pair a phone on what
// Windows last said, and follows the addresses as they move (the
// coordinator on A310, 1 to 3).

/// The page's 14:30.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 13, 14, 30));

void main() {
  late Clock clock;
  late FakeBackend backend;
  late TableNetwork network;
  late ListenLog relay;

  setUp(() {
    clock = halfPastTwo();
    backend = FakeBackend(
      chats: [ChatState.search],
      clock: clock,
      machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
    );
    relay = ListenLog();
  });

  group('Given Ruddr on Windows, this PC on its Wi-Fi at 192.168.1.23, the interface Windows routes through, and on its tailnet at 100.101.102.103, '
      "and Pair a phone's Allow never clicked, Windows with no rule for the app,", () {
    late AnsweringFirewall firewall;
    late KeptHere kept;

    setUp(() {
      network = TableNetwork([
        (address: '127.0.0.1', interface: 1),
        (address: '192.168.1.23', interface: 12),
        (address: '100.101.102.103', interface: 9),
      ], routed: 12);
      firewall = AnsweringFirewall(unasked);
      kept = KeptHere();
    });

    Future<void> start(WidgetTester tester) => startForwarding(
      tester,
      backend,
      clock: clock,
      network: network,
      firewall: firewall,
      relay: relay,
      kept: kept,
    );

    testWidgets(
      'when Pair a phone is opened, '
      'then its panel asks to let your phone reach Ruddr, with no code, and nothing listens on the Wi-Fi.',
      (tester) async {
        await start(tester);

        await openPairPhone(tester);

        expect(
          (
            ask: tester.any(wifiAsk),
            code: tester.any(pairingQrCode),
            told: relay.told.join(' / '),
          ),
          (ask: true, code: false, told: ''),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened and Allow clicked, '
      "then the app listens on 192.168.1.23 and 100.101.102.103, and the ask stays while Windows asks.",
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await clickInPairPanel(tester, find.text('Allow'));

        expect(
          (
            told: relay.told.join(' / '),
            ask: tester.any(wifiAsk),
            code: tester.any(pairingQrCode),
          ),
          (told: '192.168.1.23, 100.101.102.103', ask: true, code: false),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened, Allow clicked twice while Windows asks, '
      'then the app listens once (the coordinator on A310, 3).',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await clickInPairPanel(tester, find.text('Allow'));
        await clickInPairPanel(tester, find.text('Allow'));

        expect(
          (told: relay.told.length, closes: relay.closes),
          (told: 1, closes: 1),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Allow clicked, and Windows' ask let the app answer, "
      'then the panel turns to its code, and the app keeps that Allow was clicked and Windows let it.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);
        await clickInPairPanel(tester, find.text('Allow'));

        firewall.now = allowedThere;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(motionLimit);

        expect(
          (
            ask: tester.any(wifiAsk),
            code: tester.any(pairingQrCode),
            kept: kept.written.last,
          ),
          (
            ask: false,
            code: true,
            kept: (allowed: true, last: allowedThere, waiting: false),
          ),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Allow clicked while the PC routes through no network, then the Wi-Fi routed again and Windows' ask letting the app answer, "
      'then the panel turns to its code.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);
        network.routed = null;
        await clickInPairPanel(tester, find.text('Allow'));

        await tester.pump(const Duration(seconds: 2));
        network.routed = 12;
        firewall.now = allowedThere;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(motionLimit);

        expect(
          (ask: tester.any(wifiAsk), code: tester.any(pairingQrCode)),
          (ask: false, code: true),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Allow clicked, and Windows' ask told no on the Wi-Fi marked Private, "
      "then the panel says Windows blocked Ruddr, with its two steps, Close and Try again, and no line for a Public Wi-Fi.",
      (tester) async {
        await start(tester);
        await openPairPhone(tester);
        await clickInPairPanel(tester, find.text('Allow'));

        firewall.now = blockedThere;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(motionLimit);

        expect(
          (
            blocked: tester.any(wifiBlocked),
            steps: [
              for (final step in [
                'In Windows Security, open Firewall & network protection, then Allow an app through firewall.',
                'Find Ruddr and tick Private.',
                'Close',
                'Try again',
              ])
                tester.any(inPairPanel(find.text(step, findRichText: true))),
            ].join(', '),
            public: tester.any(publicLine),
          ),
          (blocked: true, steps: 'true, true, true, true', public: false),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Allow clicked, and Windows' ask told no on a Wi-Fi marked Public, "
      "then the blocked steps end on the line that says it's marked Public.",
      (tester) async {
        await start(tester);
        await openPairPhone(tester);
        await clickInPairPanel(tester, find.text('Allow'));

        firewall.now = blockedOnPublic;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(motionLimit);

        expect(
          (blocked: tester.any(wifiBlocked), public: tester.any(publicLine)),
          (blocked: true, public: true),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Allow clicked, and Windows' ask told no, "
      'then the blocked steps fade in over the ask, midway at part of their opacity, and rest within motion.md\'s limit.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);
        await clickInPairPanel(tester, find.text('Allow'));

        firewall.now = blockedThere;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(midMotion);
        final midway = drawnOpacityOf(tester, wifiBlocked);
        final took = await settle(tester);

        expect(
          (between: midway > 0 && midway < 1, inTime: took <= motionLimit),
          (between: true, inTime: true),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened under reduced motion, Allow clicked, and Windows' ask told no, "
      'then one frame shows the blocked steps whole, and nothing moves.',
      (tester) async {
        setReducedMotion(tester);
        await start(tester);
        await openPairPhone(tester);
        await clickInPairPanel(tester, find.text('Allow'));

        firewall.now = blockedThere;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();

        expect(
          (
            opacity: drawnOpacityOf(tester, wifiBlocked),
            moving: moving(tester),
          ),
          (opacity: 1.0, moving: false),
        );
      },
    );

    testWidgets('when Pair a phone is opened and Not now clicked, '
        'then its panel closes, nothing listens, and nothing is kept.', (
      tester,
    ) async {
      await start(tester);
      await openPairPhone(tester);

      await clickInPairPanel(tester, find.text('Not now'));

      expect(
        (
          panel: tester.any(pairPanel),
          told: relay.told.join(' / '),
          kept: kept.written.length,
        ),
        (panel: false, told: '', kept: 0),
      );
    });
  });

  group('Given Ruddr on Windows, this PC on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, with a virtual adapter at 100.96.0.1, in Tailscale\'s range too, '
      "and Pair a phone's Allow clicked before,", () {
    setUp(() {
      network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
        (address: '100.101.102.103', interface: 9),
        (address: '100.96.0.1', interface: 20),
      ], routed: 12);
    });

    Future<void> start(WidgetTester tester) => startForwarding(
      tester,
      backend,
      clock: clock,
      network: network,
      firewall: AnsweringFirewall(allowedThere),
      relay: relay,
      kept: KeptHere((allowed: true, last: allowedThere)),
    );

    testWidgets(
      'when the app starts, '
      'then it listens on 192.168.1.23 and 100.101.102.103, never on the virtual adapter.',
      (tester) async {
        await start(tester);

        expect(relay.told.join(' / '), '192.168.1.23, 100.101.102.103');
      },
    );

    testWidgets(
      'when Pair a phone is opened, '
      "then its QR carries 192.168.1.23 and 100.101.102.103, never the virtual adapter's address.",
      (tester) async {
        await start(tester);

        await openPairPhone(tester);

        expect(qrShown(tester)?.addresses, ['192.168.1.23', '100.101.102.103']);
      },
    );
  });

  group('Given Ruddr on Windows, this PC on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, '
      "and Pair a phone's Allow clicked before, Windows' rules last read blocking the app on the Wi-Fi marked Private, and blocking it still,", () {
    late AnsweringFirewall firewall;

    setUp(() {
      network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
        (address: '100.101.102.103', interface: 9),
      ], routed: 12);
      firewall = AnsweringFirewall(blockedThere);
    });

    Future<void> start(WidgetTester tester) => startForwarding(
      tester,
      backend,
      clock: clock,
      network: network,
      firewall: firewall,
      relay: relay,
      kept: KeptHere((allowed: true, last: blockedThere)),
    );

    testWidgets('when the app starts, '
        'then it listens on 192.168.1.23 and 100.101.102.103 at once.', (
      tester,
    ) async {
      await start(tester);

      expect(relay.told.join(' / '), '192.168.1.23, 100.101.102.103');
    });

    testWidgets(
      "when Pair a phone is opened while Windows' rules are read again, "
      'then its panel shows the blocked steps from the start, not a code (the coordinator on A310, 2).',
      (tester) async {
        await start(tester);
        firewall.held = Completer();

        await openPairPhone(tester);

        expect(
          (blocked: tester.any(wifiBlocked), code: tester.any(pairingQrCode)),
          (blocked: true, code: false),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened, Ruddr ticked Private in Windows Security, and Try again clicked, '
      'then the panel turns to its code.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        firewall.now = allowedThere;
        await clickInPairPanel(tester, find.text('Try again'));

        expect(
          (blocked: tester.any(wifiBlocked), code: tester.any(pairingQrCode)),
          (blocked: false, code: true),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Windows' rules for the app removed, and Try again clicked, "
      'then the app listens anew, which asks Windows again, and the ask shows while Windows asks.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        firewall.now = unasked;
        await clickInPairPanel(tester, find.text('Try again'));

        expect(
          (
            closes: relay.closes,
            told: relay.told.join(' / '),
            ask: tester.any(wifiAsk),
          ),
          (
            closes: 1,
            told:
                '192.168.1.23, 100.101.102.103 / '
                '192.168.1.23, 100.101.102.103',
            ask: true,
          ),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, Windows' rules for the app removed while they're read again, and Try again clicked before that read ends, "
      'then the app listens anew, which asks Windows again, and the ask shows while Windows asks.',
      (tester) async {
        await start(tester);
        firewall.held = Completer();
        await openPairPhone(tester);
        firewall.now = unasked;

        await tester.tap(inPairPanel(find.text('Try again')));
        await tester.pump();
        firewall.held!.complete();
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            closes: relay.closes,
            told: relay.told.join(' / '),
            ask: tester.any(wifiAsk),
          ),
          (
            closes: 1,
            told:
                '192.168.1.23, 100.101.102.103 / '
                '192.168.1.23, 100.101.102.103',
            ask: true,
          ),
        );
      },
    );

    testWidgets('when Pair a phone is opened and Close clicked, '
        'then its panel closes.', (tester) async {
      await start(tester);
      await openPairPhone(tester);

      await clickInPairPanel(tester, find.text('Close'));

      expect(tester.any(pairPanel), isFalse);
    });
  });

  testWidgets(
    "Given Ruddr on Windows, Pair a phone's Allow clicked before, Windows' rules letting the app answer as it starts, and blocking it once it has started, "
    "when Pair a phone is opened and Windows' rules are read again, "
    'then its panel turns from its code to the blocked steps.',
    (tester) async {
      network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
      ], routed: 12);
      final firewall = AnsweringFirewall(allowedThere);
      await startForwarding(
        tester,
        backend,
        clock: clock,
        network: network,
        firewall: firewall,
        relay: relay,
        kept: KeptHere((allowed: true, last: allowedThere)),
      );
      firewall
        ..now = blockedThere
        ..held = Completer();
      await openPairPhone(tester);
      final codeFirst = tester.any(pairingQrCode);

      firewall.held!.complete();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          codeFirst: codeFirst,
          blocked: tester.any(wifiBlocked),
          code: tester.any(pairingQrCode),
        ),
        (codeFirst: true, blocked: true, code: false),
      );
    },
  );

  testWidgets(
    "Given Ruddr on Windows, Pair a phone's Allow clicked before, Windows' rules last read blocking the app on the Wi-Fi marked Private, and blocking it now by the Wi-Fi's Public mark alone, "
    "when Pair a phone is opened and Windows' rules are read again, "
    "then midway the line that says it's marked Public is opening in, the panel between its height without it and its height with it (motion.md: what arrives opens in place).",
    (tester) async {
      network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
      ], routed: 12);
      final firewall = AnsweringFirewall(blockedThere);
      await startForwarding(
        tester,
        backend,
        clock: clock,
        network: network,
        firewall: firewall,
        relay: relay,
        kept: KeptHere((allowed: true, last: blockedThere)),
      );
      firewall
        ..now = blockedOnPublic
        ..held = Completer();
      await openPairPhone(tester);
      final without = tester.getSize(pairPanel).height;

      firewall.held!.complete();
      // The fresh read comes in, then the frame it brings.
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getSize(pairPanel).height;
      await settle(tester);
      final withIt = tester.getSize(pairPanel).height;

      expect(midway, inExclusiveRange(without, withIt));
    },
  );

  testWidgets(
    "Given Ruddr on Windows, this PC on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, Pair a phone's Allow clicked before, Windows' rules letting the app answer, "
    'and the app before a Reopen holding 8744 at 192.168.1.23 as this one starts, '
    'when that app ends and Pair a phone is opened, '
    'then the app listens on 192.168.1.23 too.',
    (tester) async {
      network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
        (address: '100.101.102.103', interface: 9),
      ], routed: 12);
      final held = ListenLog(held: {'192.168.1.23'});
      await startForwarding(
        tester,
        backend,
        clock: clock,
        network: network,
        firewall: AnsweringFirewall(allowedThere),
        relay: held,
        kept: KeptHere((allowed: true, last: allowedThere)),
      );

      held.held.clear();
      await openPairPhone(tester);

      expect(
        [for (final address in held.listening) address.address].join(', '),
        '192.168.1.23, 100.101.102.103',
      );
    },
  );

  group(
    'Given Ruddr on Windows, this PC on its Wi-Fi at 192.168.1.23 and its tailnet at 100.101.102.103, '
    "and Pair a phone's Allow clicked before, Windows' rules letting the app answer, the app started,",
    () {
      setUp(() {
        network = TableNetwork([
          (address: '192.168.1.23', interface: 12),
          (address: '100.101.102.103', interface: 9),
        ], routed: 12);
      });

      Future<void> start(WidgetTester tester) => startForwarding(
        tester,
        backend,
        clock: clock,
        network: network,
        firewall: AnsweringFirewall(allowedThere),
        relay: relay,
        kept: KeptHere((allowed: true, last: allowedThere)),
      );

      testWidgets(
        "when the Wi-Fi's address moves to 192.168.1.40 and 30 s pass, "
        'then the app listens on 192.168.1.40 and 100.101.102.103 (the coordinator on A310, 1).',
        (tester) async {
          await start(tester);

          network.addresses[0] = (address: '192.168.1.40', interface: 12);
          await tester.pump(const Duration(seconds: 30));

          expect(
            relay.told.join(' / '),
            '192.168.1.23, 100.101.102.103 / 192.168.1.40, 100.101.102.103',
          );
        },
      );

      testWidgets(
        'when 30 s pass with the addresses where they were, '
        'then the app is told to listen nowhere new (the coordinator on A310, 1).',
        (tester) async {
          await start(tester);

          await tester.pump(const Duration(seconds: 30));

          expect(relay.told.join(' / '), '192.168.1.23, 100.101.102.103');
        },
      );
    },
  );
}
