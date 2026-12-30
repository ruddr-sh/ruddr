import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show NoWiFiPairing, ServerTooOld;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show inMenuToast;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';
import '../support/sign_in.dart';
import '../support/system.dart' show setReducedMotion;

// Pair a phone, in the R's menu (phone.md, *On your own Wi-Fi*; design page
// 84, #desk-menu, #desk-qr-side, #desk-qr-side-cant and #desk-paired;
// A308): its panel rises from the R with the QR at its side, which carries
// every way into this PC, the code, the key and the machine's name; the
// code counts down and comes fresh by itself; Can't scan? turns the QR's
// square over to its words; the name renames the machine; Esc or Cancel
// ends the code; and once a phone paired, the panel goes and a toast says
// so.

/// The time the server and the window tell, at the page's 14:30.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 13, 14, 30));

void main() {
  group("Given Ruddr signed in on Anywhere, this PC named Studio-PC on its Wi-Fi at 192.168.1.23, the interface Windows routes through, "
      "and on its tailnet at 100.101.102.103, with WSL's vEthernet at 172.29.160.1,", () {
    late Clock clock;
    late FakeBackend backend;
    late TableNetwork network;

    setUp(() {
      clock = halfPastTwo();
      backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
      );
      network = TableNetwork([
        (address: '127.0.0.1', interface: 1),
        (address: '192.168.1.23', interface: 12),
        (address: '172.29.160.1', interface: 41),
        (address: '100.101.102.103', interface: 9),
      ], routed: 12);
    });

    Future<void> start(WidgetTester tester) =>
        startPairing(tester, backend, clock: clock, network: network);

    testWidgets(
      'when the R is clicked, '
      'then its menu holds Pair a phone, "on this Wi-Fi" at its end, between its head and Sign out.',
      (tester) async {
        await start(tester);

        await clickAndSettle(tester, theR);

        final head = tester.getCenter(inAccountMenu(find.text('Anywhere')));
        final pair = tester.getRect(pairPhoneItem);
        final wifi = tester.getRect(inAccountMenu(find.text('on this Wi-Fi')));
        final out = tester.getCenter(inAccountMenu(find.text('Sign out')));
        expect(
          (
            inOrder: head.dy < pair.center.dy && pair.center.dy < out.dy,
            wifiAtItsEnd: wifi.left >= pair.right,
          ),
          (inOrder: true, wifiAtItsEnd: true),
        );
      },
    );

    testWidgets(
      'when Pair a phone is clicked in the R\'s menu, '
      'then the menu has gone, and its panel shows the QR, the lede, the machine name Studio-PC, the lock row and "Waiting for your phone · 5:00".',
      (tester) async {
        await start(tester);

        await openPairPhone(tester);

        expect(
          (
            menu: accountMenu.evaluate().length,
            qr: inPairPanel(pairingQrCode).evaluate().length,
            lede: inPairPanel(
              find.text(
                'With your phone connected on the same Wi-Fi as this PC, '
                'open Ruddr and scan the QR code.',
              ),
            ).evaluate().length,
            name: nameShown(tester),
            lock: inPairPanel(
              find.text(
                "The QR code also carries this PC's key, which the phone checks",
              ),
            ).evaluate().length,
            wait: inPairPanel(
              find.text('Waiting for your phone · 5:00'),
            ).evaluate().length,
          ),
          (menu: 0, qr: 1, lede: 1, name: 'Studio-PC', lock: 1, wait: 1),
        );
      },
    );

    testWidgets(
      'when Pair a phone is clicked in the R\'s menu, '
      "then its panel rises from behind the bar's top, more of it showing at each frame until all of it shows.",
      (tester) async {
        await start(tester);
        await clickAndSettle(tester, theR);

        await tester.tap(pairPhoneItem);
        await tester.pump();
        final shown = [
          drawnShareOf(tester, pairPanel),
          ...await eachFrame(
            tester,
            motionLimit,
            () => drawnShareOf(tester, pairPanel),
          ),
        ];

        expect(shown, stepsEachFrameTo(1));
      },
    );

    testWidgets('when Pair a phone is clicked in the R\'s menu, '
        "then its QR carries, read through its model, 192.168.1.23 then 100.101.102.103, port 8744, the code KTF4QX, the server's key and Studio-PC, "
        "and no vEthernet address.", (tester) async {
      await start(tester);

      await openPairPhone(tester);

      expect(
        qrShown(tester),
        const PairingQr(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          code: 'KTF4QX',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ),
      );
    });

    testWidgets(
      'when Pair a phone is clicked in the R\'s menu, '
      'then its QR draws the modules of the payload that carries those ways in, its code KTF4QX, its key and Studio-PC.',
      (tester) async {
        final payload = const PairingQr(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          code: 'KTF4QX',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ).payload;
        await start(tester);

        await openPairPhone(tester);
        final drawn = await qrDrawn(tester, count: qrModules(payload).length);

        expect(drawn, qrModules(payload));
      },
    );

    testWidgets('when Pair a phone is opened and 48 s pass, '
        'then the wait reads "Waiting for your phone · 4:12".', (tester) async {
      await start(tester);
      await openPairPhone(tester);

      await tester.pump(const Duration(seconds: 48));

      expect(
        inPairPanel(find.text('Waiting for your phone · 4:12')),
        findsOneWidget,
      );
    });

    testWidgets(
      'when Pair a phone is opened and its code\'s 5 minutes pass, with no click, '
      'then the QR draws the modules of the next code, M7TQ38, and the wait reads 5:00 again.',
      (tester) async {
        final payload = const PairingQr(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          code: 'M7TQ38',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ).payload;
        await start(tester);
        await openPairPhone(tester);

        await tester.pump(FakeBackend.phoneCodeLasts);
        await tester.pump();
        final drawn = await qrDrawn(tester, count: qrModules(payload).length);

        expect(
          (
            drawn: drawn.join('\n'),
            wait: inPairPanel(
              find.text('Waiting for your phone · 5:00'),
            ).evaluate().length,
          ),
          (drawn: qrModules(payload).join('\n'), wait: 1),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened, its code's 5 minutes pass, with no click, and Can't scan? clicked, "
      'then its square reads the next code, M7T Q38, and not KTF 4QX.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.pump(FakeBackend.phoneCodeLasts);
        await tester.pump();
        await clickInPairPanel(tester, find.text("Can't scan?"));

        expect(
          (
            next: inPairPanel(find.text('M7T Q38')).evaluate().length,
            ended: inPairPanel(find.text('KTF 4QX')).evaluate().length,
          ),
          (next: 1, ended: 0),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened and Can't scan? clicked, "
      'then its square reads the address 192.168.1.23:8744, the code KTF 4QX and the key 3F9A C21E, and Show the QR under it.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await clickInPairPanel(tester, find.text("Can't scan?"));

        expect(
          [
            for (final words in [
              '192.168.1.23:8744',
              'KTF 4QX',
              '3F9A C21E',
              'Show the QR',
            ])
              inPairPanel(find.text(words)).evaluate().length,
          ],
          [1, 1, 1, 1],
        );
      },
    );

    testWidgets("when Pair a phone is opened and Can't scan? clicked, "
        'then the panel keeps its height.', (tester) async {
      await start(tester);
      await openPairPhone(tester);
      final before = tester.getSize(pairPanel).height;

      await clickInPairPanel(tester, find.text("Can't scan?"));

      expect(tester.getSize(pairPanel).height, before);
    });

    testWidgets("when Pair a phone is opened and Can't scan? clicked, "
        'then its words fade in over the QR, partly shown halfway through.', (
      tester,
    ) async {
      await start(tester);
      await openPairPhone(tester);

      await tester.tap(inPairPanel(find.text("Can't scan?")));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        drawnOpacityOf(tester, inPairPanel(find.text('KTF 4QX'))),
        allOf(greaterThan(0), lessThan(1)),
      );
    });

    testWidgets(
      "when Pair a phone is opened, then Can't scan? and Show the QR clicked, "
      "then the QR shows again, and its words have gone.",
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await clickInPairPanel(tester, find.text("Can't scan?"));
        await clickInPairPanel(tester, find.text('Show the QR'));

        expect(
          (
            qr: inPairPanel(pairingQrCode).evaluate().length,
            words: inPairPanel(find.text('KTF 4QX')).evaluate().length,
          ),
          (qr: 1, words: 0),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened, Desk-PC typed in its name and Enter pressed, '
      'then the server is asked to rename this machine Desk-PC.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.enterText(pairNameField, 'Desk-PC');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(backend.machineRenames, ['Desk-PC']);
      },
    );

    testWidgets(
      'when Pair a phone is opened, Desk-PC typed in its name and Enter pressed, '
      'then the QR carries Desk-PC with the same code, KTF4QX.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.enterText(pairNameField, 'Desk-PC');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(
          (name: qrShown(tester)?.name, code: qrShown(tester)?.code),
          (name: 'Desk-PC', code: 'KTF4QX'),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened, "  Desk-PC  " typed in its name and its lede clicked, '
      'then the server is asked to rename this machine Desk-PC, trimmed (the coordinator on A308, 4).',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.enterText(pairNameField, '  Desk-PC  ');
        await tester.tap(
          inPairPanel(find.textContaining('With your phone connected')),
        );
        await tester.pump();

        expect(backend.machineRenames, ['Desk-PC']);
      },
    );

    testWidgets(
      'when Pair a phone is opened, its name emptied and Enter pressed, '
      'then its name reads Studio-PC again, and the server is asked to rename it to nothing, which gives it back its host\'s (S448).',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.enterText(pairNameField, '');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(
          (
            name: nameShown(tester),
            renames: backend.machineRenames.length,
            asked: backend.machineRenames.firstOrNull,
          ),
          (name: 'Studio-PC', renames: 1, asked: ''),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened, Desk-PC typed in its name and Escape pressed, '
      'then its name reads Studio-PC as it was, its panel stays, and the server is asked to rename nothing.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.enterText(pairNameField, 'Desk-PC');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            name: nameShown(tester),
            panel: pairPanel.evaluate().length,
            renames: backend.machineRenames.length,
          ),
          (name: 'Studio-PC', panel: 1, renames: 0),
        );
      },
    );

    group('and the machine\'s info not read yet,', () {
      setUp(() {
        backend.machine = const Machine();
      });

      testWidgets(
        'when Pair a phone is clicked in the R\'s menu, '
        'then its square holds no QR yet, as none goes without the name it calls this PC.',
        (tester) async {
          await start(tester);

          await openPairPhone(tester);

          expect(qrShown(tester), isNull);
        },
      );

      testWidgets(
        'when Pair a phone is clicked in the R\'s menu and the machine\'s info then names it Studio-PC, '
        'then its QR carries Studio-PC, with the code KTF4QX.',
        (tester) async {
          await start(tester);
          await openPairPhone(tester);

          backend.machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');
          await deliver(tester);

          expect(
            (name: qrShown(tester)?.name, code: qrShown(tester)?.code),
            (name: 'Studio-PC', code: 'KTF4QX'),
          );
        },
      );
    });

    group('and renamed Desk-PC before,', () {
      setUp(() {
        backend.machine = backend.machine.copyWith(name: 'Desk-PC');
      });

      testWidgets(
        'when Pair a phone is opened, its name emptied and Enter pressed, '
        "then its name reads Studio-PC, its host's, again, and the QR carries it (S448).",
        (tester) async {
          await start(tester);
          await openPairPhone(tester);

          await tester.enterText(pairNameField, '');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();

          expect(
            (name: nameShown(tester), qr: qrShown(tester)?.name),
            (name: 'Studio-PC', qr: 'Studio-PC'),
          );
        },
      );
    });

    testWidgets('when Pair a phone is opened and Escape pressed, '
        'then its panel has gone.', (tester) async {
      await start(tester);
      await openPairPhone(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(pairPanel, findsNothing);
    });

    testWidgets(
      'when Pair a phone is opened and Escape pressed, '
      'then the server ends its code, KTF4QX, on the first frame its panel sinks, at once (motion.md).',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();

        expect(
          (
            ended: backend.phoneCodesEnded.join(', '),
            panel: pairPanel.evaluate().length,
          ),
          (ended: 'KTF4QX', panel: 1),
        );
      },
    );

    testWidgets(
      'when Pair a phone is opened and Cancel clicked, '
      'then the server ends its code, KTF4QX, on the first frame its panel sinks, at once (motion.md).',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.tap(inPairPanel(find.text('Cancel')));
        await tester.pump();

        expect(
          (
            ended: backend.phoneCodesEnded.join(', '),
            panel: pairPanel.evaluate().length,
          ),
          (ended: 'KTF4QX', panel: 1),
        );
      },
    );

    testWidgets('when Pair a phone is opened and Cancel clicked, '
        'then its panel has gone.', (tester) async {
      await start(tester);
      await openPairPhone(tester);

      await clickInPairPanel(tester, find.text('Cancel'));

      expect(pairPanel, findsNothing);
    });

    testWidgets(
      'when Pair a phone is opened, Escape pressed, and Pair a phone opened again, '
      'then its QR carries a new code, M7TQ38.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);
        await openPairPhone(tester);

        expect(qrShown(tester)?.code, 'M7TQ38');
      },
    );

    testWidgets(
      'when Pair a phone is opened, Escape pressed, and Pair a phone clicked again in the R\'s menu while its panel still sinks, '
      'then its QR carries a new code, M7TQ38.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.tap(theR);
        await tester.pump();
        await tester.pump(midMotion);
        await tester.tap(pairPhoneItem);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(qrShown(tester)?.code, 'M7TQ38');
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

    testWidgets(
      'when Pair a phone is opened and a phone on Android pairs with its code, '
      'then its panel has gone, and no code was ended, as the phone took it.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        backend.phonePairs(system: 'Android');
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            panel: pairPanel.evaluate().length,
            ended: backend.phoneCodesEnded.length,
          ),
          (panel: 0, ended: 0),
        );
      },
    );

    testWidgets(
      "when Pair a phone is opened under reduced motion and Can't scan? clicked, "
      'then one frame shows its words whole.',
      (tester) async {
        setReducedMotion(tester);
        await start(tester);
        await openPairPhone(tester);

        await tester.tap(inPairPanel(find.text("Can't scan?")));
        await tester.pump();

        expect(drawnOpacityOf(tester, inPairPanel(find.text('KTF 4QX'))), 1);
      },
    );
  });

  testWidgets(
    'Given Ruddr on the desk with no account, this PC named Studio-PC on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR of 192.168.1.23, port 8744, the code KTF4QX, the server's key and Studio-PC (phone-net/p1 A).",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: clock,
          machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
        ),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      await openPairPhone(tester);

      expect(
        qrShown(tester),
        const PairingQr(
          addresses: ['192.168.1.23'],
          port: 8744,
          code: 'KTF4QX',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ),
      );
    },
  );

  testWidgets(
    'Given Ruddr on the desk signing in through your browser, this PC named Studio-PC on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR of 192.168.1.23, port 8744, the code KTF4QX, the server's key and Studio-PC (phone-net/p1 A).",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: SigningIn(
            link: FakeBackend.signInLink,
            endsAt: DateTime(2026, 12, 13, 14, 45),
          ),
          clock: clock,
          machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
        ),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      await openPairPhone(tester);

      expect(
        qrShown(tester),
        const PairingQr(
          addresses: ['192.168.1.23'],
          port: 8744,
          code: 'KTF4QX',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ),
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in with no plan, this PC named Studio-PC on its Wi-Fi at 192.168.1.23, '
    'when Pair a phone is clicked in the R\'s menu, '
    "then its panel shows the QR of 192.168.1.23, port 8744, the code KTF4QX, the server's key and Studio-PC (phone-net/p1 A).",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          account: const SignedIn(),
          clock: clock,
          machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
        ),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      await openPairPhone(tester);

      expect(
        qrShown(tester),
        const PairingQr(
          addresses: ['192.168.1.23'],
          port: 8744,
          code: 'KTF4QX',
          key: FakeBackend.phoneKey,
          name: 'Studio-PC',
        ),
      );
    },
  );

  testWidgets('Given Ruddr signed in where nothing reads this PC\'s network, '
      'when the R is clicked, '
      'then its menu holds no Pair a phone (the coordinator on A308, 3).', (
    tester,
  ) async {
    final clock = halfPastTwo();
    await startPairing(
      tester,
      FakeBackend(chats: [ChatState.search], clock: clock),
      clock: clock,
      network: null,
    );

    await clickAndSettle(tester, theR);

    expect(pairPhoneItem, findsNothing);
  });

  group(
    "Given Ruddr on Windows, this PC on no Wi-Fi, a work's VPN at 10.8.0.2 taking every route,",
    () {
      late TableNetwork network;

      setUp(() {
        network = TableNetwork(
          [(address: '10.8.0.2', interface: 30)],
          tells: {30: tunnelAdapter, 12: wifiCard},
          routed: 30,
        );
      });

      Future<void> start(WidgetTester tester) {
        final clock = halfPastTwo();
        return startPairing(
          tester,
          FakeBackend(
            chats: [ChatState.search],
            clock: clock,
            machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
          ),
          clock: clock,
          network: network,
        );
      }

      const why =
          "This PC isn't on a network your phone can reach. Connect it to your "
          'Wi-Fi.';

      testWidgets(
        'when Pair a phone is opened, '
        'then it says so in the code\'s place, with no code and no wait for a phone.',
        (tester) async {
          await start(tester);

          await openPairPhone(tester);
          await settle(tester);

          expect(
            (
              why: inPairPanel(find.text(why)).evaluate().length,
              code: pairingQrCode.evaluate().length,
              wait: inPairPanel(
                find.textContaining('Waiting for your phone'),
              ).evaluate().length,
            ),
            (why: 1, code: 0, wait: 0),
          );
        },
      );

      testWidgets('when Pair a phone is opened, '
          'then the machine\'s name, Studio-PC, stands in its field.', (
        tester,
      ) async {
        await start(tester);

        await openPairPhone(tester);

        expect(nameShown(tester), 'Studio-PC');
      });

      testWidgets(
        'when Pair a phone is opened and the PC joins its Wi-Fi at 192.168.1.23, '
        'then the code comes by itself, with that address.',
        (tester) async {
          await start(tester);

          await openPairPhone(tester);
          network.addresses.add((address: '192.168.1.23', interface: 12));
          await tester.pump(const Duration(seconds: 3));
          await settle(tester);

          expect(
            (
              addresses: qrShown(tester)?.addresses.join(', '),
              why: inPairPanel(find.text(why)).evaluate().length,
            ),
            (addresses: '192.168.1.23', why: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Pair a phone open on Windows, its code with the Wi-Fi\'s address, 192.168.1.23, '
    'when the PC moves to another Wi-Fi, at 10.0.0.7, '
    'then the code carries that address.',
    (tester) async {
      final clock = halfPastTwo();
      final network = TableNetwork([
        (address: '192.168.1.23', interface: 12),
      ], routed: 12);
      await startPairing(
        tester,
        FakeBackend(
          chats: [ChatState.search],
          clock: clock,
          machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
        ),
        clock: clock,
        network: network,
      );
      await openPairPhone(tester);
      final before = qrShown(tester)?.addresses;

      network.addresses[0] = (address: '10.0.0.7', interface: 12);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);

      expect(
        [before, qrShown(tester)?.addresses],
        [
          ['192.168.1.23'],
          ['10.0.0.7'],
        ],
      );
    },
  );

  testWidgets(
    "Given a server too old to pair a phone on the Wi-Fi, this PC on its Wi-Fi at 192.168.1.23, "
    'when Pair a phone is clicked in the R\'s menu, '
    'then a toast says "Update Ruddr on this PC to pair on your Wi-Fi", as its panel goes (the coordinator on A308, 1).',
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock)
          ..phonePairingRefusal = const ServerTooOld('pair on your Wi-Fi'),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      await openPairPhone(tester);

      expect(
        (
          toast: inMenuToast(
            find.text('Update Ruddr on this PC to pair on your Wi-Fi'),
          ).evaluate().length,
          panel: pairPanel.evaluate().length,
        ),
        (toast: 1, panel: 0),
      );
    },
  );

  testWidgets(
    "Given a server whose Wi-Fi listener didn't start, this PC on its Wi-Fi at 192.168.1.23, "
    "when Pair a phone is clicked in the R's menu, "
    "then a toast says this PC can't pair one now, and to restart it, as its panel goes (L706).",
    (tester) async {
      final clock = halfPastTwo();
      await startPairing(
        tester,
        FakeBackend(chats: [ChatState.search], clock: clock)
          ..phonePairingRefusal = const NoWiFiPairing(),
        clock: clock,
        network: TableNetwork([
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      await openPairPhone(tester);

      expect(
        (
          toast: inMenuToast(
            find.text(
              "This PC can't pair a phone over your Wi-Fi now. Restart it, then try again.",
            ),
          ).evaluate().length,
          panel: pairPanel.evaluate().length,
        ),
        (toast: 1, panel: 0),
      );
    },
  );
}
