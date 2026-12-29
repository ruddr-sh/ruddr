import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';

import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of the phone's Pair with your PC (design page 84, its phone's
// #phone-first, #phone-scan, #phone-type, #phone-paired and #phone-moved;
// A315), and of Scan's failure line and Type it's changed key (the
// coordinator's answer on A315), each in the light theme and the dark, at
// the drawing's size, for the coordinator to hold to the page. The camera's
// place is drawn dark. Then A571's: each refusal under its field, and Scan
// and Type it on the phone's side, over a keyboard whose place is left bare.

/// A phone that keeps nothing, with the shell page's chats at rest for its
/// Home, on the machine page's PC, whose info names none.
FakeBackend unpairedPhone() =>
    FakeBackend(chats: ChatState.atRest, machine: MachineDrawn.pc)
      ..pairing.value = AppPairing.unpaired
      ..pairedToken = null;

/// The phone paired on the Wi-Fi with Studio-PC, the shell page's chats at
/// rest on its Home, none of its ways in answering.
FakeBackend movedPhone() =>
    FakeBackend(chats: ChatState.atRest, machine: MachineDrawn.pc)
      ..pairedPc.value = studioKept
      ..pcAnswers.value = false
      ..loseServer(after: const Duration(seconds: 5));

/// Type it, with Studio-PC's address and its code typed, its key read.
Future<void> typedStudio(WidgetTester tester) async {
  await tapAndSlide(tester, find.text('Type it instead'));
  await typeIn(tester, 'Address', '192.168.1.23:8744');
  await typeIn(tester, 'Code', 'KTF 4QX');
}

/// The camera reads Studio-PC's QR, and the phone lets what it does come.
Future<void> scanStudio(WidgetTester tester, StillScanner scanner) async {
  await tapAndSlide(tester, find.text('Scan the code'));
  scanner.shows(studioQr().payload);
  await tester.pump();
  await tester.pump(motionLimit);
  await deliver(tester);
}

void main() {
  testWidgets('Given a phone that keeps nothing, in the light theme, '
      'when its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());

    final size = await captureWindow(tester, 'pair-pc-first.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      'when its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());

    final size = await captureWindow(tester, 'pair-pc-first.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the light theme, '
      'when Scan the code is tapped and its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await tapAndSlide(tester, find.text('Scan the code'));

    final size = await captureWindow(tester, 'pair-pc-scan.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      'when Scan the code is tapped and its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await tapAndSlide(tester, find.text('Scan the code'));

    final size = await captureWindow(tester, 'pair-pc-scan.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given a phone that keeps nothing, and none of Studio-PC's ways in answering, in the light theme, "
    "when the camera reads Studio-PC's QR and its window is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        unpairedPhone()..keyOffered = null,
        scanner: scanner,
      );
      await scanStudio(tester, scanner);

      final size = await captureWindow(tester, 'pair-pc-scan-failed.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a phone that keeps nothing, and none of Studio-PC's ways in answering, in the dark theme, "
    "when the camera reads Studio-PC's QR and its window is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        unpairedPhone()..keyOffered = null,
        scanner: scanner,
      );
      await scanStudio(tester, scanner);

      final size = await captureWindow(tester, 'pair-pc-scan-failed.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given a phone that keeps nothing, in the light theme, '
      "when Studio-PC's address and code are typed in Type it and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await typedStudio(tester);

    final size = await captureWindow(tester, 'pair-pc-type.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      "when Studio-PC's address and code are typed in Type it and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await typedStudio(tester);

    final size = await captureWindow(tester, 'pair-pc-type.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the light theme, '
      "when Studio-PC's address and code are typed, its key changes, Pair is tapped and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = unpairedPhone();
    await showPairingPhone(tester, backend, scanner: StillScanner());
    await typedStudio(tester);
    backend.keyOffered = otherKeyThere;
    await tapAndSlide(tester, find.text('Pair'));

    final size = await captureWindow(tester, 'pair-pc-type-key-changed.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      "when Studio-PC's address and code are typed, its key changes, Pair is tapped and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    final backend = unpairedPhone();
    await showPairingPhone(tester, backend, scanner: StillScanner());
    await typedStudio(tester);
    backend.keyOffered = otherKeyThere;
    await tapAndSlide(tester, find.text('Pair'));

    final size = await captureWindow(tester, 'pair-pc-type-key-changed.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the light theme, '
      'when 192.168.1 is typed in Type it, Code is tapped and its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await tapAndSlide(tester, find.text('Type it instead'));
    await typeIn(tester, 'Address', '192.168.1');
    await tapAndSlide(tester, typedField('Code'));

    final size = await captureWindow(tester, 'pair-pc-type-no-address.light');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC taking no such code, in the light theme, '
    "when Studio-PC's address and code are typed, Pair is tapped and its window is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: StillScanner(),
      );
      await typedStudio(tester);
      await tapAndSlide(tester, find.text('Pair'));

      final size = await captureWindow(
        tester,
        'pair-pc-type-code-refused.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      'when 192.168.1 is typed in Type it, Code is tapped and its window is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPairingPhone(tester, unpairedPhone(), scanner: StillScanner());
    await tapAndSlide(tester, find.text('Type it instead'));
    await typeIn(tester, 'Address', '192.168.1');
    await tapAndSlide(tester, typedField('Code'));

    final size = await captureWindow(tester, 'pair-pc-type-no-address.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC taking no such code, in the dark theme, '
    "when Studio-PC's address and code are typed, Pair is tapped and its window is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: StillScanner(),
      );
      await typedStudio(tester);
      await tapAndSlide(tester, find.text('Pair'));

      final size = await captureWindow(
        tester,
        'pair-pc-type-code-refused.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a phone that keeps nothing, and Studio-PC taking no such code, '
    "when the camera reads Studio-PC's QR and its window is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: scanner,
      );
      await scanStudio(tester, scanner);

      final size = await captureWindow(tester, 'pair-pc-scan-refused');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given a phone on its side that keeps nothing, '
      'when Scan the code is tapped and its window is captured, '
      'then the capture is the size of the phone on its side.', (tester) async {
    await showPairingPhone(
      tester,
      unpairedPhone(),
      scanner: StillScanner(),
      size: phoneSideways,
    );
    await tester.ensureVisible(find.text('Scan the code'));
    await tester.pump();
    await tapAndSlide(tester, find.text('Scan the code'));

    final size = await captureWindow(tester, 'pair-pc-scan-side');

    expect(size, phoneSideways);
  });

  testWidgets(
    'Given a phone on its side that keeps nothing, its text at 160 %, and Studio-PC taking no such code, '
    "when the camera reads Studio-PC's QR and its window is captured, "
    'then the capture is the size of the phone on its side.',
    (tester) async {
      setTextScale(tester, 1.6);
      final scanner = StillScanner();
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: scanner,
        size: phoneSideways,
      );
      await tester.ensureVisible(find.text('Scan the code'));
      await tester.pump();
      await scanStudio(tester, scanner);

      final size = await captureWindow(tester, 'pair-pc-scan-side-refused-160');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    'Given a phone on its side that keeps nothing, and nothing answering at 192.168.1.23, '
    'when 192.168.1.23 is typed in Type it over a keyboard of 217 and its window is captured, '
    'then the capture is the size of the phone on its side.',
    (tester) async {
      await showPairingPhone(
        tester,
        unpairedPhone()..keyOffered = null,
        scanner: StillScanner(),
        size: phoneSideways,
      );
      await tester.ensureVisible(find.text('Type it instead'));
      await tester.pump();
      await tapAndSlide(tester, find.text('Type it instead'));
      await tester.tap(typedField('Address'));
      await raiseKeyboard(tester, 217);
      await typeIn(tester, 'Address', '192.168.1.23');
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'pair-pc-type-side');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    'Given a phone on its side that keeps nothing, its text at 160 %, and Studio-PC taking no such code, '
    "when Studio-PC's address and code are typed, Pair is tapped, Code is tapped again over a keyboard of 217 and its window is captured, "
    'then the capture is the size of the phone on its side.',
    (tester) async {
      setTextScale(tester, 1.6);
      await showPairingPhone(
        tester,
        unpairedPhone()..claimFails = CodeRefused.new,
        scanner: StillScanner(),
        size: phoneSideways,
      );
      await tester.ensureVisible(find.text('Type it instead'));
      await tester.pump();
      await typedStudio(tester);
      await tapAndSlide(tester, find.text('Pair'));
      await tester.ensureVisible(typedField('Code'));
      await tester.pump();
      await tester.tap(typedField('Code'));
      await raiseKeyboard(tester, 217);
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'pair-pc-type-side-refused-160');

      expect(size, phoneSideways);
    },
  );

  testWidgets('Given a phone that keeps nothing, in the light theme, '
      "when the camera reads Studio-PC's QR and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final scanner = StillScanner();
    await showPairingPhone(tester, unpairedPhone(), scanner: scanner);
    await scanStudio(tester, scanner);

    final size = await captureWindow(tester, 'pair-pc-paired.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a phone that keeps nothing, in the dark theme, '
      "when the camera reads Studio-PC's QR and its window is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    final scanner = StillScanner();
    await showPairingPhone(tester, unpairedPhone(), scanner: scanner);
    await scanStudio(tester, scanner);

    final size = await captureWindow(tester, 'pair-pc-paired.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given the phone paired on the Wi-Fi with Studio-PC, none of its ways in answering, in the light theme, "
    'when its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPairingPhone(tester, movedPhone(), scanner: StillScanner());

      final size = await captureWindow(tester, 'pair-pc-moved.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone paired on the Wi-Fi with Studio-PC, none of its ways in answering, in the dark theme, "
    'when its window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPairingPhone(tester, movedPhone(), scanner: StillScanner());

      final size = await captureWindow(tester, 'pair-pc-moved.dark');

      expect(size, phoneDrawing);
    },
  );
}

/// A key Studio-PC's address offers once it changed: the SHA-256 of
/// nothing.
const otherKeyThere =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
