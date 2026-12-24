import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/menu_toast.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/pair_phone.dart' show keyWords;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart' show deliver, openChat;
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/semantics.dart';

/// [text] on the toast of words alone.
Finder onToast(String text) =>
    find.descendant(of: find.byType(MenuToastLayer), matching: find.text(text));

/// [text] on Home's foot.
Finder onFoot(String text) =>
    find.descendant(of: find.byType(MachineFoot), matching: find.text(text));

/// [text] on Scan.
Finder onScan(String text) =>
    find.descendant(of: find.byType(ScanScreen), matching: find.text(text));

/// [text] on Type it.
Finder onTypeIt(String text) => find.descendant(
  of: find.byType(TypeItScreen),
  matching: find.textContaining(text),
);

/// Type it's Pair.
Button pairButton(WidgetTester tester) => tester.widget<Button>(
  find.descendant(
    of: find.byType(TypeItScreen),
    matching: find.widgetWithText(Button, 'Pair'),
  ),
);

/// A phone that keeps nothing, on the machine page's PC, whose info names
/// none: Machine's head calls it This PC.
FakeBackend phoneKeepingNothing() => FakeBackend(machine: MachineDrawn.pc)
  ..pairing.value = AppPairing.unpaired
  ..pairedToken = null;

/// The camera reads [words], and the phone lets what it does come: its
/// pairing, Scan sliding out, then Home's toast.
Future<void> cameraReads(
  WidgetTester tester,
  StillScanner scanner,
  String words,
) async {
  scanner.shows(words);
  await tester.pump();
  await tester.pump(motionLimit);
  await deliver(tester);
}

/// The phone's Pair with your PC (phone.md, *On your own Wi-Fi*; design
/// page 84, its phone; A315): what a phone that keeps nothing opens on,
/// Scan and Type it, Paired, and Scan again once its PC moved, with the
/// coordinator's answers on A315 for what the page doesn't draw.
void main() {
  readsSemantics();

  testWidgets('Given a phone that keeps nothing, '
      'when it starts, '
      'then it opens on Pair with your PC, with no Home under it.', (
    tester,
  ) async {
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
    );

    expect(
      (
        pair: find.byType(PairWithPcScreen).evaluate().length,
        home: find.byType(Home).evaluate().length,
      ),
      (pair: 1, home: 0),
    );
  });

  testWidgets(
    'Given a phone paired at its build\'s address, keeping its token, '
    'when it starts, '
    'then it opens on Home, with no Pair with your PC.',
    (tester) async {
      await showPairingPhone(
        tester,
        FakeBackend(machine: MachineDrawn.pc),
        scanner: StillScanner(),
      );

      expect(
        (
          pair: find.byType(PairWithPcScreen).evaluate().length,
          home: find.byType(Home).evaluate().length,
        ),
        (pair: 0, home: 1),
      );
    },
  );

  testWidgets('Given a phone that keeps nothing, '
      'when Scan the code is tapped, '
      'then the camera shows, pointing at the code in Pair a phone.', (
    tester,
  ) async {
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
    );

    await tapAndSlide(tester, find.text('Scan the code'));

    expect(onScan('Point at the code in Pair a phone'), findsOneWidget);
  });

  testWidgets('Given a phone that keeps nothing, '
      'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
      'then Home opens, its toast saying Paired with Studio-PC.', (
    tester,
  ) async {
    final scanner = StillScanner();
    await showPairingPhone(tester, phoneKeepingNothing(), scanner: scanner);

    await tapAndSlide(tester, find.text('Scan the code'));
    await cameraReads(tester, scanner, studioQr().payload);

    expect(
      (
        home: find.byType(Home).evaluate().length,
        toast: onToast('Paired with Studio-PC').evaluate().length,
      ),
      (home: 1, toast: 1),
    );
  });

  testWidgets('Given a phone that keeps nothing, '
      'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
      'then it pairs by that QR, after asking to reach the Wi-Fi.', (
    tester,
  ) async {
    final backend = phoneKeepingNothing();
    final scanner = StillScanner();
    final network = AskedNetwork();
    await showPairingPhone(tester, backend, scanner: scanner, network: network);

    await tapAndSlide(tester, find.text('Scan the code'));
    await cameraReads(tester, scanner, studioQr().payload);

    expect(
      (paired: backend.pairedOnWiFi.join('\n'), asks: network.asks),
      (paired: '${studioQr()}', asks: 1),
    );
  });

  testWidgets('Given a phone that keeps nothing, '
      'when Scan the code is tapped, and Back, '
      'then Pair with your PC shows again.', (tester) async {
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
    );

    await tapAndSlide(tester, find.text('Scan the code'));
    await tapAndSlide(tester, find.bySemanticsLabel('Back'));

    expect(
      (
        pair: find.byType(PairWithPcScreen).hitTestable().evaluate().length,
        scan: find.byType(ScanScreen).evaluate().length,
      ),
      (pair: 1, scan: 0),
    );
  });

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC holding its claim, '
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
    'then the line under the square says Pairing with Studio-PC… (A315, 2).',
    (tester) async {
      final claim = Completer<void>();
      addTearDown(claim.complete);
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        phoneKeepingNothing()..claiming = claim.future,
        scanner: scanner,
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);

      expect(onScan('Pairing with Studio-PC…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and none of Studio-PC\'s ways in answering, '
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
    "then the line under the square says Studio-PC isn't at 192.168.1.23 (A315, 1).",
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        phoneKeepingNothing()..keyOffered = null,
        scanner: scanner,
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);

      expect(onScan("Studio-PC isn't at 192.168.1.23"), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC answering with another key than its QR\'s, '
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
    'then the line under the square says its key changed (A315, 1).',
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        phoneKeepingNothing()..keyOffered = otherKey,
        scanner: scanner,
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);

      expect(onScan(keyChangedWords), findsOneWidget);
    },
  );

  testWidgets(
    "Given a phone that keeps nothing, and Studio-PC's claim answering with another EndpointId, _FHNjmIY…, than its QR's, 11qYAYKx…, "
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
    "then the line under the square says the code didn't come from this PC (A331).",
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        phoneKeepingNothing()
          ..endpointIdAnswered = '_FHNjmIYoaONpH7QAjDwWAgW7RO6MwOsXeuRFUiQgCU',
        scanner: scanner,
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(
        tester,
        scanner,
        studioQr(
          endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        ).payload,
      );

      expect(onScan("This code didn't come from this PC."), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC refusing its code as ended, '
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, '
    "then the line under the square gives the PC's words (A315, 1).",
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        phoneKeepingNothing()
          ..codeRefusal = 'That code ended: scan the new one',
        scanner: scanner,
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);

      expect(onScan('That code ended: scan the new one'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and none of Studio-PC\'s ways in answering, '
    'when the camera reads Studio-PC\'s QR twice, '
    'then it tried to pair by it once (A315, 1).',
    (tester) async {
      final backend = phoneKeepingNothing()..keyOffered = null;
      final scanner = StillScanner();
      await showPairingPhone(tester, backend, scanner: scanner);

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);
      await cameraReads(tester, scanner, studioQr().payload);

      expect(backend.pairedOnWiFi, [studioQr()]);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and none of Studio-PC\'s ways in answering at first, '
    'when the camera reads its QR, and Studio-PC\'s next code\'s QR once they answer, '
    'then Home opens, its toast saying Paired with Studio-PC.',
    (tester) async {
      final backend = phoneKeepingNothing()..keyOffered = null;
      final scanner = StillScanner();
      await showPairingPhone(tester, backend, scanner: scanner);

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);
      backend.keyOffered = FakeBackend.phoneKey;
      await cameraReads(tester, scanner, studioQr(code: 'M7TQ38').payload);

      expect(onToast('Paired with Studio-PC'), findsOneWidget);
    },
  );

  testWidgets('Given a phone that keeps nothing, '
      'when Type it instead is tapped, '
      'then Type it shows its Address and its Code.', (tester) async {
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
    );

    await tapAndSlide(tester, find.text('Type it instead'));

    expect(
      (
        address: typedField('Address').evaluate().length,
        code: typedField('Code').evaluate().length,
      ),
      (address: 1, code: 1),
    );
  });

  testWidgets(
    'Given a phone that keeps nothing, its pairing\'s start held, '
    'when Scan the code is tapped and the camera reads Studio-PC\'s QR, and the start then ends, '
    'then it claims by that QR only once its pairing started (A387).',
    (tester) async {
      final backend = phoneKeepingNothing();
      final scanner = StillScanner();
      final starting = Completer<void>();
      await showPairingPhone(
        tester,
        backend,
        scanner: scanner,
        overrides: [
          pairingStartsProvider.overrideWithValue(() => starting.future),
        ],
      );

      await tapAndSlide(tester, find.text('Scan the code'));
      scanner.shows(studioQr().payload);
      await tester.pump();
      final whileStarting = backend.pairedOnWiFi.length;
      starting.complete();
      await tester.pump();

      expect((whileStarting, backend.pairedOnWiFi.length), (0, 1));
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, its pairing\'s start held, '
    'when Type it instead is tapped and 192.168.1.23:8744 typed, and the start then ends, '
    'then it reads the key there only once its pairing started (A387).',
    (tester) async {
      final backend = phoneKeepingNothing();
      final starting = Completer<void>();
      await showPairingPhone(
        tester,
        backend,
        scanner: StillScanner(),
        overrides: [
          pairingStartsProvider.overrideWithValue(() => starting.future),
        ],
      );

      await tapAndSlide(tester, find.text('Type it instead'));
      await typeIn(tester, 'Address', '192.168.1.23:8744');
      final whileStarting = backend.keysRead.length;
      starting.complete();
      await tester.pump();

      expect(
        (whileStarting, backend.keysRead.join()),
        (0, '192.168.1.23:8744'),
      );
    },
  );

  group('Given a phone that keeps nothing, on Type it,', () {
    testWidgets('when 192.168.1.23:8744 and KTF 4QX are typed, '
        'then the key it found there reads 3F9A C21E.', (tester) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing(),
        scanner: StillScanner(),
      );
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23:8744');
      await typeIn(tester, 'Code', 'KTF 4QX');

      expect(onTypeIt('3F9A C21E'), findsOneWidget);
    });

    testWidgets(
      'when 192.168.1.23:8744 is typed, '
      'then it read the key at 192.168.1.23:8744, after asking to reach the Wi-Fi.',
      (tester) async {
        final backend = phoneKeepingNothing();
        final network = AskedNetwork();
        await showPairingPhone(
          tester,
          backend,
          scanner: StillScanner(),
          network: network,
        );
        await tapAndSlide(tester, find.text('Type it instead'));

        await typeIn(tester, 'Address', '192.168.1.23:8744');

        expect(
          (read: backend.keysRead.join('\n'), asks: network.asks),
          (read: '192.168.1.23:8744', asks: 1),
        );
      },
    );

    testWidgets('when 192.168.1.23 is typed, with no port, '
        'then it reads no key (A315, 3).', (tester) async {
      final backend = phoneKeepingNothing();
      await showPairingPhone(tester, backend, scanner: StillScanner());
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23');

      expect(backend.keysRead, isEmpty);
    });

    testWidgets('when 192.168.1.23:8744 and KTF 4QX are typed, '
        'then Pair is on.', (tester) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing(),
        scanner: StillScanner(),
      );
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23:8744');
      await typeIn(tester, 'Code', 'KTF 4QX');

      expect(pairButton(tester).onPressed, isNotNull);
    });

    testWidgets('when 192.168.1.23:8744 and KTF 4Q, five letters, are typed, '
        'then Pair is off (A315, 3).', (tester) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing(),
        scanner: StillScanner(),
      );
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23:8744');
      await typeIn(tester, 'Code', 'KTF 4Q');

      expect(pairButton(tester).onPressed, isNull);
    });

    testWidgets(
      'when 192.168.1.23:8744 and KTF 4QX are typed and Pair is tapped, '
      'then it pairs at 192.168.1.23:8744 with KTF4QX and the key it found there.',
      (tester) async {
        final backend = phoneKeepingNothing();
        await showPairingPhone(tester, backend, scanner: StillScanner());
        await tapAndSlide(tester, find.text('Type it instead'));

        await typeIn(tester, 'Address', '192.168.1.23:8744');
        await typeIn(tester, 'Code', 'KTF 4QX');
        await tapAndSlide(tester, find.text('Pair'));

        expect(backend.pairedOnWiFi, [
          const PairingQr(
            addresses: ['192.168.1.23'],
            port: 8744,
            code: 'KTF4QX',
            key: FakeBackend.phoneKey,
            name: '',
          ),
        ]);
      },
    );

    testWidgets(
      'when 192.168.1.23:8744 and KTF 4QX are typed, the PC\'s key changes, and Pair is tapped, '
      'then the key\'s box says its key changed.',
      (tester) async {
        final backend = phoneKeepingNothing();
        await showPairingPhone(tester, backend, scanner: StillScanner());
        await tapAndSlide(tester, find.text('Type it instead'));

        await typeIn(tester, 'Address', '192.168.1.23:8744');
        await typeIn(tester, 'Code', 'KTF 4QX');
        backend.keyOffered = otherKey;
        await tapAndSlide(tester, find.text('Pair'));

        expect(onTypeIt(keyChangedWords), findsOneWidget);
      },
    );

    testWidgets(
      'when 192.168.1.23:8744 is typed, its key read held, then 192.168.1.2, then 192.168.1.23:8744 again as the PC offers another key, and the first read ends last, '
      "then the key's box shows the other key, the newest read's.",
      (tester) async {
        final firstRead = Completer<void>();
        final backend = phoneKeepingNothing()..readingKey = firstRead.future;
        await showPairingPhone(tester, backend, scanner: StillScanner());
        await tapAndSlide(tester, find.text('Type it instead'));

        await typeIn(tester, 'Address', '192.168.1.23:8744');
        backend
          ..readingKey = null
          ..keyOffered = otherKey;
        await typeIn(tester, 'Address', '192.168.1.2');
        await typeIn(tester, 'Address', '192.168.1.23:8744');
        firstRead.complete();
        await deliver(tester);

        expect(onTypeIt(keyWords(otherKey)), findsOneWidget);
      },
    );

    testWidgets(
      'when 192.168.1.23:8744 is typed and nothing answers there, '
      'then the key\'s box says nothing answers at 192.168.1.23:8744 (A315, 1).',
      (tester) async {
        await showPairingPhone(
          tester,
          phoneKeepingNothing()..keyOffered = null,
          scanner: StillScanner(),
        );
        await tapAndSlide(tester, find.text('Type it instead'));

        await typeIn(tester, 'Address', '192.168.1.23:8744');

        expect(
          onTypeIt('Nothing answers at 192.168.1.23:8744'),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'Given the phone paired on the Wi-Fi with Studio-PC, none of its ways in answering,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: MachineDrawn.pc)
          ..pairedPc.value = studioKept
          ..pcAnswers.value = false
          ..loseServer(after: const Duration(seconds: 5));
      });

      testWidgets(
        'when it starts, '
        "then Home's foot says Studio-PC isn't at 192.168.1.23, with Scan again.",
        (tester) async {
          await showPairingPhone(tester, backend, scanner: StillScanner());

          expect(
            (
              words: onFoot(
                "Studio-PC isn't at 192.168.1.23",
              ).evaluate().length,
              again: onFoot('Scan again').evaluate().length,
            ),
            (words: 1, again: 1),
          );
        },
      );

      testWidgets('when Scan again is tapped, '
          'then the camera shows.', (tester) async {
        await showPairingPhone(tester, backend, scanner: StillScanner());

        await tapAndSlide(tester, onFoot('Scan again'));

        expect(onScan('Point at the code in Pair a phone'), findsOneWidget);
      });

      testWidgets(
        'when Scan again is tapped and the camera reads Studio-PC\'s new QR, '
        'then Home shows again, its toast saying Paired with Studio-PC.',
        (tester) async {
          final scanner = StillScanner();
          await showPairingPhone(tester, backend, scanner: scanner);

          await tapAndSlide(tester, onFoot('Scan again'));
          await cameraReads(tester, scanner, studioQr(code: 'M7TQ38').payload);

          expect(
            (
              scan: find.byType(ScanScreen).evaluate().length,
              toast: onToast('Paired with Studio-PC').evaluate().length,
            ),
            (scan: 0, toast: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the phone paired on the Wi-Fi with Studio-PC, its machine\'s info naming none, and waiting for its pushed code, '
    'when it starts, '
    "then Home's foot says it's pairing with Studio-PC.",
    (tester) async {
      await showPairingPhone(
        tester,
        FakeBackend(machine: MachineDrawn.pc)
          ..pairedPc.value = studioKept
          ..pairing.value = AppPairing.waiting,
        scanner: StillScanner(),
      );
      // The wait says itself once it has held (loading.md).
      await tester.pump(onItsWayAfter);

      expect(find.textContaining('Pairing with Studio-PC'), findsOneWidget);
    },
  );

  testWidgets(
    "Given the phone paired on the Wi-Fi with Studio-PC, its look finding it at its Wi-Fi's way in, and its streams not opening there, "
    'when it starts, '
    "then Home's foot says it can't reach its server, and offers no Scan again.",
    (tester) async {
      await showPairingPhone(
        tester,
        FakeBackend(machine: MachineDrawn.pc)
          ..pairedPc.value = studioKept
          ..loseServer(after: const Duration(seconds: 5)),
        scanner: StillScanner(),
      );

      expect(
        (
          unreached: onFoot("Can't reach your server").evaluate().length,
          again: onFoot('Scan again').evaluate().length,
        ),
        (unreached: 1, again: 0),
      );
    },
  );

  testWidgets(
    "Given the phone paired on the Wi-Fi with Studio-PC, its machine's info naming it Studio-PC, none of its ways in answering, "
    "when Scan again pairs by Office-PC's QR, and Office-PC's first reading, naming it Office-PC, comes after, "
    'then the toast says Paired with Office-PC.',
    (tester) async {
      final backend =
          FakeBackend(machine: MachineDrawn.pc.copyWith(name: 'Studio-PC'))
            ..pairedPc.value = studioKept
            ..pcAnswers.value = false
            ..loseServer(after: const Duration(seconds: 5));
      final scanner = StillScanner();
      await showPairingPhone(tester, backend, scanner: scanner);

      await tapAndSlide(tester, onFoot('Scan again'));
      backend.firstReading = Completer<void>().future;
      await cameraReads(tester, scanner, officeQr.payload);
      backend.machine = MachineDrawn.pc.copyWith(name: 'Office-PC');
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(onToast('Paired with Office-PC'), findsOneWidget);
    },
  );

  testWidgets("Given the phone paired with Studio-PC, Search's chat open, "
      'when its PC resets its pairing, '
      'then Pair with your PC shows, with no chat over it.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      machine: MachineDrawn.pc,
    )..pairedPc.value = studioKept;
    await showPairingPhone(tester, backend, scanner: StillScanner());
    openChat(tester, ChatState.search.id);
    await settle(tester);

    backend.pairing.value = AppPairing.unpaired;
    await settle(tester);

    expect(
      (
        pair: find.byType(PairWithPcScreen).hitTestable().evaluate().length,
        chat: find.byType(ChatScreen).evaluate().length,
      ),
      (pair: 1, chat: 0),
    );
  });

  testWidgets(
    "Given the phone paired with Studio-PC, Search's chat open, its PC resetting its pairing, "
    "when the camera reads Studio-PC's QR again, "
    'then Home shows, with no chat over it (A315).',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachineDrawn.pc,
      )..pairedPc.value = studioKept;
      final scanner = StillScanner();
      await showPairingPhone(tester, backend, scanner: scanner);
      openChat(tester, ChatState.search.id);
      await settle(tester);
      backend.pairing.value = AppPairing.unpaired;
      await settle(tester);

      await tapAndSlide(tester, find.text('Scan the code'));
      await cameraReads(tester, scanner, studioQr().payload);
      await settle(tester);

      expect(
        (
          home: find.byType(Home).hitTestable().evaluate().length,
          chat: find.byType(ChatScreen).evaluate().length,
        ),
        (home: 1, chat: 0),
      );
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, '
    'when it starts, '
    'then Pair with your PC says where Ruddr for the PC is, and to choose Pair a phone there.',
    (tester) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing(),
        scanner: StillScanner(),
      );

      expect(
        find.text(
          "Get Ruddr for your PC at ruddr.sh. There, open the R's menu and "
          'choose Pair a phone. Your phone and your PC need the same Wi-Fi.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given a phone that keeps nothing, '
      'when a screen reader reads Pair with your PC, '
      'then it says ruddr dot sh, as words with nothing to tap.', (
    tester,
  ) async {
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
    );

    final read = tester.getSemantics(find.textContaining('ruddr.sh'));

    expect(
      read,
      isSemantics(
        label:
            "Get Ruddr for your PC at ruddr dot sh. There, open the R's menu "
            'and choose Pair a phone. Your phone and your PC need the same '
            'Wi-Fi.',
        isLink: false,
        isButton: false,
        hasTapAction: false,
      ),
    );
  });

  testWidgets('Given a phone that keeps nothing, on Pair with your PC, '
      'when ruddr.sh is tapped, '
      'then no page opens (payments.md, n41).', (tester) async {
    final links = OpenedLinks();
    await showPairingPhone(
      tester,
      phoneKeepingNothing(),
      scanner: StillScanner(),
      overrides: [links.override],
    );

    await tester.tapOnText(find.textRange.ofSubstring('ruddr.sh'));
    await settle(tester);

    expect(links.opened, isEmpty);
  });

  testWidgets(
    'Given the phone paired on the Wi-Fi with Studio-PC, '
    'when its PC resets its pairing, '
    'then Pair with your PC says to choose Pair a phone on Studio-PC (A315).',
    (tester) async {
      final backend = FakeBackend(machine: MachineDrawn.pc)
        ..pairedPc.value = studioKept;
      await showPairingPhone(tester, backend, scanner: StillScanner());

      backend.pairing.value = AppPairing.unpaired;
      await settle(tester);

      expect(
        find.text(
          "On Studio-PC, open the R's menu and choose Pair a phone. "
          'Your phone and Studio-PC need the same Wi-Fi.',
        ),
        findsOneWidget,
      );
    },
  );

  group('Given a phone reading its keychain as it starts,', () {
    testWidgets('when it starts, '
        'then neither Home nor Pair with your PC shows (A315).', (
      tester,
    ) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing()..pairing.value = AppPairing.reading,
        scanner: StillScanner(),
      );

      expect(
        (
          home: find.byType(Home).evaluate().length,
          pair: find.byType(PairWithPcScreen).evaluate().length,
        ),
        (home: 0, pair: 0),
      );
    });

    testWidgets('when the read says it keeps nothing, '
        'then the next frame shows Pair with your PC whole, nothing running.', (
      tester,
    ) async {
      final backend = phoneKeepingNothing()..pairing.value = AppPairing.reading;
      await showPairingPhone(tester, backend, scanner: StillScanner());

      backend.pairing.value = AppPairing.unpaired;
      await tester.pump();

      expect(
        (
          opacityOf(tester, find.byType(PairWithPcScreen)),
          tester.hasRunningAnimations,
        ),
        (1, false),
      );
    });
  });

  group('Given a phone that keeps nothing, on Pair with your PC,', () {
    testWidgets(
      'when it pairs, '
      'then from the next frame Home comes in a step at each frame until it stands whole (motion.md, Another view fades in).',
      (tester) async {
        final backend = phoneKeepingNothing();
        await showPairingPhone(tester, backend, scanner: StillScanner());

        backend.pairing.value = AppPairing.paired;
        await tester.pump();
        final home = find.byType(Home);
        final frames = await eachFrame(
          tester,
          motionLimit,
          () => opacityOf(tester, home),
        );

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets('when it pairs, '
        'then Home rises from below as it comes in.', (tester) async {
      final backend = phoneKeepingNothing();
      await showPairingPhone(tester, backend, scanner: StillScanner());

      backend.pairing.value = AppPairing.paired;
      await tester.pump();
      await tester.pump(midMotion);
      final rising = tester.getTopLeft(find.byType(Home)).dy;
      await settle(tester);

      expect(rising, greaterThan(tester.getTopLeft(find.byType(Home)).dy));
    });

    testWidgets('when it pairs, and its PC then resets its pairing, '
        'then Pair with your PC comes down from above as it comes in.', (
      tester,
    ) async {
      final backend = phoneKeepingNothing();
      await showPairingPhone(tester, backend, scanner: StillScanner());
      backend.pairing.value = AppPairing.paired;
      await settle(tester);

      backend.pairing.value = AppPairing.unpaired;
      await tester.pump();
      await tester.pump(midMotion);
      final coming = tester.getTopLeft(find.byType(PairWithPcScreen)).dy;
      await settle(tester);

      expect(
        coming,
        lessThan(tester.getTopLeft(find.byType(PairWithPcScreen)).dy),
      );
    });
  });
}

/// A key the fake PC doesn't hold: the SHA-256 of nothing.
const otherKey =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
