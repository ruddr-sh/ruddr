import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/app.dart' show deliver;
import '../support/calls.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';

/// The phones the app runs on, which each ask you before it may notify.
final _phones = TargetPlatformVariant(const {
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Whether Scan or Type it shows, and whether you can read the toast that
/// says it paired, whole.
({bool pairing, bool toast}) _shows(WidgetTester tester) {
  final toast = find.textContaining('Paired with ');
  return (
    pairing: [
      ScanScreen,
      TypeItScreen,
    ].any((screen) => find.byType(screen).evaluate().isNotEmpty),
    toast: toast.evaluate().isNotEmpty && drawnOpacityOf(tester, toast) == 1,
  );
}

/// When the phone asks for its permission to notify (A415): once it's
/// paired and Home says so, and never before.
void main() {
  group('Given an unpaired phone with push,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: MachineDrawn.pc)
        ..pairing.value = AppPairing.unpaired
        ..pairedToken = null;
    });

    testWidgets("when its PC's address is typed on Type it, "
        "then the PC's key shows and it asks for nothing.", (tester) async {
      final push = FakePush(first: 'fcm-1');
      await showPairingPhone(
        tester,
        backend,
        scanner: StillScanner(),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23:8744');

      expect(
        (
          key: find.textContaining('Its key is ').evaluate().length,
          asked: push.asked,
        ),
        (key: 1, asked: 0),
      );
    }, variant: _phones);

    testWidgets("when its PC's address and code are typed and Pair is tapped, "
        'then it asks once, Type it gone and the toast that it paired whole.', (
      tester,
    ) async {
      final askedOn = <({bool pairing, bool toast})>[];
      final push = FakePush(
        first: 'fcm-1',
        onAsked: () => askedOn.add(_shows(tester)),
      );
      await showPairingPhone(
        tester,
        backend,
        scanner: StillScanner(),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await tapAndSlide(tester, find.text('Type it instead'));

      await typeIn(tester, 'Address', '192.168.1.23:8744');
      await typeIn(tester, 'Code', 'KTF 4QX');
      await tapAndSlide(tester, find.text('Pair'));
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(askedOn, [(pairing: false, toast: true)]);
    }, variant: _phones);

    testWidgets(
      "when it pairs with its PC's QR, the PC read only later, "
      'then it asks once the PC is read and the toast that it paired is whole.',
      (tester) async {
        final askedOn = <({bool pairing, bool toast})>[];
        final push = FakePush(
          first: 'fcm-1',
          onAsked: () => askedOn.add(_shows(tester)),
        );
        final read = Completer<void>();
        backend.firstReading = read.future;
        final scanner = StillScanner();
        await showPairingPhone(
          tester,
          backend,
          scanner: scanner,
          overrides: [pushProvider.overrideWithValue(push)],
        );
        await tapAndSlide(tester, find.text('Scan the code'));

        scanner.shows(studioQr().payload);
        await deliver(tester);
        await tester.pump(motionLimit);
        await deliver(tester);
        final unread = push.asked;
        read.complete();
        await deliver(tester);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (unread: unread, askedOn: askedOn.join(', ')),
          (unread: 0, askedOn: '${(pairing: false, toast: true)}'),
        );
      },
      variant: _phones,
    );

    testWidgets('when FCM brings it the code C1 in front, '
        'then it pairs with C1, asking for nothing before.', (tester) async {
      final push = FakePush(first: 'fcm-1');
      await showPairingPhone(
        tester,
        backend,
        scanner: StillScanner(),
        overrides: [pushProvider.overrideWithValue(push)],
      );

      final before = push.asked;
      push.pushCode('C1');
      await deliver(tester);

      expect(
        (before: before, pairedWith: backend.pairedWith.join(', ')),
        (before: 0, pairedWith: 'C1'),
      );
    }, variant: _phones);
  });

  testWidgets('Given a paired phone with push, reading its keychain, '
      'when the keychain gives its token and its PC then says it is paired, '
      'then it asks once, with the token read.', (tester) async {
    final backend = FakeBackend(machine: MachineDrawn.pc)
      ..pairing.value = AppPairing.reading;
    final push = FakePush(first: 'fcm-1');
    await showPairingPhone(
      tester,
      backend,
      scanner: StillScanner(),
      overrides: [pushProvider.overrideWithValue(push)],
    );

    final reading = push.asked;
    backend.pairing.value = AppPairing.unknown;
    await deliver(tester);
    backend.pairing.value = AppPairing.paired;
    await deliver(tester);

    expect((reading: reading, read: push.asked), (reading: 0, read: 1));
  }, variant: _phones);

  testWidgets('Given a phone with push, its server from before pairing, '
      'when the app starts, '
      'then it asks once.', (tester) async {
    final backend = FakeBackend(machine: MachineDrawn.pc)
      ..pairing.value = AppPairing.unknown;
    final push = FakePush(first: 'fcm-1');

    await showPairingPhone(
      tester,
      backend,
      scanner: StillScanner(),
      overrides: [pushProvider.overrideWithValue(push)],
    );

    expect(push.asked, 1);
  }, variant: _phones);
}
