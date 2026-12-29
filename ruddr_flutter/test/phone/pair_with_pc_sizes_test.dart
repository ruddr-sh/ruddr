import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';

import '../support/app.dart' show deliver;
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';

/// A phone that keeps nothing, on the machine page's PC.
FakeBackend phoneKeepingNothing() => FakeBackend(machine: MachineDrawn.pc)
  ..pairing.value = AppPairing.unpaired
  ..pairedToken = null;

/// Opens Scan on a phone of [size], its text [text] times its size, whose
/// claim breaks off once Studio-PC answered: the longest of its refusals.
Future<StillScanner> openScan(
  WidgetTester tester, {
  required Size size,
  required double text,
}) async {
  setTextScale(tester, text);
  final scanner = StillScanner();
  await showPairingPhone(
    tester,
    phoneKeepingNothing()..claimFails = ClaimBroke.new,
    scanner: scanner,
    size: size,
  );
  await tester.ensureVisible(find.text('Scan the code'));
  await tester.pump();
  await tapAndSlide(tester, find.text('Scan the code'));
  return scanner;
}

/// The camera reads Studio-PC's QR, whose claim's end the phone then says.
Future<void> readsStudio(WidgetTester tester, StillScanner scanner) async {
  scanner.shows(studioQr().payload);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Where Scan's square, the line that says why it isn't paired, and Type it
/// instead stand, and what of the screen is under its bar.
({Rect square, Rect words, Rect type, Rect room}) scanParts(
  WidgetTester tester,
) {
  final screen = tester.getRect(find.byType(ScanScreen));
  final bar = tester.getRect(find.text('Scan the code on your PC'));
  return (
    square: tester.getRect(find.byType(ScanSquare)),
    words: tester.getRect(find.text(claimBrokeWords)),
    type: tester.getRect(find.text('Type it instead')),
    room: Rect.fromLTRB(screen.left, bar.bottom, screen.right, screen.bottom),
  );
}

/// Whether [parts] stand clear of one another, each whole in [room].
bool standApart(List<Rect> parts, Rect room) => [
  for (final (at, part) in parts.indexed) ...[
    room.expandToInclude(part) == room,
    for (final other in parts.skip(at + 1)) !part.overlaps(other),
  ],
].every((holds) => holds);

/// Opens Type it on a phone of [size], its text [text] times its size, on
/// [backend].
Future<void> openTypeIt(
  WidgetTester tester,
  FakeBackend backend, {
  required Size size,
  required double text,
}) async {
  setTextScale(tester, text);
  await showPairingPhone(tester, backend, scanner: StillScanner(), size: size);
  await tester.ensureVisible(find.text('Type it instead'));
  await tester.pump();
  await tapAndSlide(tester, find.text('Type it instead'));
}

/// Types [text] in Type it's field under [label], as you do: a tap on it
/// raises the keyboard to [keyboard] first.
Future<void> typeOver(
  WidgetTester tester,
  String label,
  String text, {
  required double keyboard,
}) async {
  await tester.ensureVisible(typedField(label));
  await tester.pump();
  await tester.tap(typedField(label));
  await raiseKeyboard(tester, keyboard);
  await typeIn(tester, label, text);
  await tester.pump(motionLimit);
}

/// Pair is pressed with the keyboard down, as a tap on it lets it go from
/// [keyboard], and the phone lets its claim's end come.
Future<void> pressPair(WidgetTester tester, {required double keyboard}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await lowerKeyboard(tester, keyboard);
  await tapAndSlide(tester, find.text('Pair'));
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// What of Type it's field under [label] and of [words] under it shows
/// between the bar and Pair or the keyboard: 1 for each that shows whole.
({double field, double words}) shownOf(
  WidgetTester tester,
  String label,
  String words,
) {
  final room = tester.getRect(
    find.descendant(
      of: find.byType(TypeItScreen),
      matching: find.byType(SingleChildScrollView),
    ),
  );
  double shown(Finder finder) {
    final part = tester.getRect(finder);
    final seen = part.intersect(room);
    return math.max(0, seen.height) / part.height;
  }

  return (field: shown(typedField(label)), words: shown(find.text(words)));
}

/// Pair with your PC's Scan and Type it on phones upright and on their side,
/// at 100 % and 160 % text (A571).
void main() {
  group('Given Scan on a phone upright, 412 × 915,', () {
    testWidgets(
      'at 100 % text, when the pairing doesn\'t finish, '
      'then the square, the line that says so and Type it instead stand apart, whole on the screen.',
      (tester) async {
        final scanner = await openScan(tester, size: phoneDrawing, text: 1);

        await readsStudio(tester, scanner);

        final (:square, :words, :type, :room) = scanParts(tester);
        expect(standApart([square, words, type], room), isTrue);
      },
    );

    testWidgets(
      'at 160 % text, when the pairing doesn\'t finish, '
      'then the square stays where it stood, and the line that says so and Type it instead stand apart under it, whole on the screen.',
      (tester) async {
        final scanner = await openScan(tester, size: phoneDrawing, text: 1.6);
        final stood = tester.getRect(find.byType(ScanSquare));

        await readsStudio(tester, scanner);

        final (:square, :words, :type, :room) = scanParts(tester);
        expect(
          (square, standApart([square, words, type], room)),
          (stood, true),
        );
      },
    );
  });

  testWidgets(
    'Given Scan on a small phone upright, 360 × 640, at 160 % text, '
    'when the pairing doesn\'t finish, '
    'then the square stays where it stood, and the line that says so and Type it instead stand apart under it, whole on the screen.',
    (tester) async {
      final scanner = await openScan(
        tester,
        size: const Size(360, 640),
        text: 1.6,
      );
      final stood = tester.getRect(find.byType(ScanSquare));

      await readsStudio(tester, scanner);

      final (:square, :words, :type, :room) = scanParts(tester);
      expect((square, standApart([square, words, type], room)), (stood, true));
    },
  );

  group('Given Scan on a phone on its side, 915 × 412,', () {
    testWidgets(
      'at 100 % text, when the pairing doesn\'t finish, '
      'then the line that says so and Type it instead stand beside the square, apart and whole on the screen.',
      (tester) async {
        final scanner = await openScan(tester, size: phoneSideways, text: 1);

        await readsStudio(tester, scanner);

        final (:square, :words, :type, :room) = scanParts(tester);
        expect(
          (
            beside: words.left > square.right && type.left > square.right,
            apart: standApart([square, words, type], room),
          ),
          (beside: true, apart: true),
        );
      },
    );

    testWidgets(
      'at 160 % text, when the pairing doesn\'t finish, '
      'then the line that says so and Type it instead stand beside the square, apart and whole on the screen.',
      (tester) async {
        final scanner = await openScan(tester, size: phoneSideways, text: 1.6);

        await readsStudio(tester, scanner);

        final (:square, :words, :type, :room) = scanParts(tester);
        expect(
          (
            beside: words.left > square.right && type.left > square.right,
            apart: standApart([square, words, type], room),
          ),
          (beside: true, apart: true),
        );
      },
    );
  });

  testWidgets(
    'Given Scan on a small phone on its side, 640 × 360, at 160 % text, '
    'when the pairing doesn\'t finish, '
    'then the line that says so and Type it instead stand beside the square, apart and whole on the screen.',
    (tester) async {
      final scanner = await openScan(
        tester,
        size: const Size(640, 360),
        text: 1.6,
      );

      await readsStudio(tester, scanner);

      final (:square, :words, :type, :room) = scanParts(tester);
      expect(
        (
          beside: words.left > square.right && type.left > square.right,
          apart: standApart([square, words, type], room),
        ),
        (beside: true, apart: true),
      );
    },
  );

  group('Given Type it on a phone upright, 412 × 915, at 100 % text,', () {
    testWidgets(
      'when 192.168.1.23 is typed over a keyboard of 300, and nothing answers there, '
      'then Address and the words under it show whole.',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing()..keyOffered = null,
          size: phoneDrawing,
          text: 1,
        );

        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 300);

        expect(
          shownOf(
            tester,
            'Address',
            'No answer from 192.168.1.23. Check that Ruddr is open on your PC, and that both are on the same Wi-Fi.',
          ),
          (field: 1.0, words: 1.0),
        );
      },
    );

    testWidgets(
      'when Address is tapped and a keyboard of 300 rises, '
      'then Pair stands whole over the keyboard, at its foot (phone.md, On your own Wi-Fi).',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing(),
          size: phoneDrawing,
          text: 1,
        );

        await tester.tap(typedField('Address'));
        await raiseKeyboard(tester, 300);

        final pair = tester.getRect(find.text('Pair'));
        final fields = tester.getRect(typedField('Code'));
        expect(
          (
            overKeyboard: pair.bottom <= phoneDrawing.height - 300,
            underFields: pair.top > fields.bottom,
          ),
          (overKeyboard: true, underFields: true),
        );
      },
    );
  });

  testWidgets(
    'Given Type it on a small phone upright, 360 × 640, at 160 % text, '
    'when 192.168.1.23 is typed over a keyboard of 260, and nothing answers there, '
    'then Address and the words under it show whole.',
    (tester) async {
      await openTypeIt(
        tester,
        phoneKeepingNothing()..keyOffered = null,
        size: const Size(360, 640),
        text: 1.6,
      );

      await typeOver(tester, 'Address', '192.168.1.23', keyboard: 260);

      expect(
        shownOf(
          tester,
          'Address',
          'No answer from 192.168.1.23. Check that Ruddr is open on your PC, and that both are on the same Wi-Fi.',
        ),
        (field: 1.0, words: 1.0),
      );
    },
  );

  testWidgets(
    'Given Type it on a small phone upright, 360 × 640, at 160 % text, its code refused, '
    'when Code is tapped and a keyboard of 260 rises, '
    'then Code and the words under it show whole.',
    (tester) async {
      await openTypeIt(
        tester,
        phoneKeepingNothing()..claimFails = CodeRefused.new,
        size: const Size(360, 640),
        text: 1.6,
      );
      await typeOver(tester, 'Address', '192.168.1.23', keyboard: 260);
      await typeOver(tester, 'Code', 'KTF 4QX', keyboard: 260);
      await pressPair(tester, keyboard: 260);

      await tester.ensureVisible(typedField('Code'));
      await tester.pump();
      await tester.tap(typedField('Code'));
      await raiseKeyboard(tester, 260);
      await tester.pump(motionLimit);

      expect(shownOf(tester, 'Code', codeRefusedWords), (
        field: 1.0,
        words: 1.0,
      ));
    },
  );

  group('Given Type it on a phone on its side, 915 × 412, at 100 % text,', () {
    testWidgets(
      'when 192.168.1.23 is typed over a keyboard of 217, and nothing answers there, '
      'then Address and the words under it show whole.',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing()..keyOffered = null,
          size: phoneSideways,
          text: 1,
        );

        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 217);

        expect(
          shownOf(
            tester,
            'Address',
            'No answer from 192.168.1.23. Check that Ruddr is open on your PC, and that both are on the same Wi-Fi.',
          ),
          (field: 1.0, words: 1.0),
        );
      },
    );

    testWidgets(
      'when its code is refused, Code is tapped and a keyboard of 217 rises, '
      'then Code and the words under it show whole.',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing()..claimFails = CodeRefused.new,
          size: phoneSideways,
          text: 1,
        );
        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 217);
        await typeOver(tester, 'Code', 'KTF 4QX', keyboard: 217);
        await pressPair(tester, keyboard: 217);

        await tester.tap(typedField('Code'));
        await raiseKeyboard(tester, 217);
        await tester.pump(motionLimit);

        expect(shownOf(tester, 'Code', codeRefusedWords), (
          field: 1.0,
          words: 1.0,
        ));
      },
    );

    testWidgets(
      'when its address and code are typed over a keyboard of 217, Pair is scrolled to and pressed, and the press lets the keyboard go before it ends, '
      'then it pairs.',
      (tester) async {
        final backend = phoneKeepingNothing();
        await openTypeIt(tester, backend, size: phoneSideways, text: 1);
        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 217);
        await typeOver(tester, 'Code', 'KTF 4QX', keyboard: 217);

        await tester.ensureVisible(find.text('Pair'));
        await tester.pump();
        final press = await tester.press(find.text('Pair'));
        await lowerKeyboard(tester, 217);
        await press.up();
        await deliver(tester);

        expect([for (final qr in backend.pairedOnWiFi) qr.code], ['KTF4QX']);
      },
    );
  });

  group('Given Type it on a phone on its side, 915 × 412, at 160 % text,', () {
    testWidgets(
      'when 192.168.1.23 is typed over a keyboard of 217, and nothing answers there, '
      'then Address and the words under it show whole.',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing()..keyOffered = null,
          size: phoneSideways,
          text: 1.6,
        );

        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 217);

        expect(
          shownOf(
            tester,
            'Address',
            'No answer from 192.168.1.23. Check that Ruddr is open on your PC, and that both are on the same Wi-Fi.',
          ),
          (field: 1.0, words: 1.0),
        );
      },
    );

    testWidgets(
      'when its code is refused, Code is tapped and a keyboard of 217 rises, '
      'then Code and the words under it show whole.',
      (tester) async {
        await openTypeIt(
          tester,
          phoneKeepingNothing()..claimFails = CodeRefused.new,
          size: phoneSideways,
          text: 1.6,
        );
        await typeOver(tester, 'Address', '192.168.1.23', keyboard: 217);
        await typeOver(tester, 'Code', 'KTF 4QX', keyboard: 217);
        await pressPair(tester, keyboard: 217);

        await tester.ensureVisible(typedField('Code'));
        await tester.pump();
        await tester.tap(typedField('Code'));
        await raiseKeyboard(tester, 217);
        await tester.pump(motionLimit);

        expect(shownOf(tester, 'Code', codeRefusedWords), (
          field: 1.0,
          words: 1.0,
        ));
      },
    );
  });
}
