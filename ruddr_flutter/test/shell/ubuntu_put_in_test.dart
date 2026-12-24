import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart' show DistroStand;
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart';

import '../support/registry.dart';
import '../support/scratch_ubuntu.dart';
import '../support/wsl_pc.dart';

// What Ruddr does in an Ubuntu named as the one it puts in (A465;
// startup.md, *The first minutes*), by the shell's own lines: the user it
// makes, of your Windows name where Linux has none of it, and the settings
// it starts with; and nothing in one that's yours, which is left as it is.

/// Puts WSL in, to its end, on a PC whose [ubuntu] is in and whose last start
/// of the app kept that it began to put one in ([kept]), for [person], your
/// name with Windows; how it stands then.
Future<WslStand> goOnIn(
  ScratchUbuntu ubuntu, {
  required String person,
  required KeptWslSetUp kept,
}) {
  final registry = MemoryRegistry();
  final setUp = WslSetUp(
    wsl: ubuntu,
    installer: WslPc(),
    registry: registry,
    again: OpensAgain(registry: registry, executable: WslPc.ruddrHere),
    kept: kept,
    person: person,
  );
  return setUp.goOn().last.timeout(const Duration(seconds: 30));
}

/// How a PC whose [ubuntu] came by hand stands at Ruddr's first look, or,
/// once [pressed], at its first after Install WSL is clicked.
Future<WslStand> firstLookAt(
  ScratchUbuntu ubuntu, {
  bool pressed = false,
}) async {
  final pc = WslPc();
  final looked = Completer<void>();
  final stands = <WslStand>[];
  final setUp = WslSetUp(
    wsl: ubuntu,
    installer: pc,
    registry: pc.registry,
    again: OpensAgain(registry: pc.registry, executable: WslPc.ruddrHere),
    kept: KeptWslSetUp(),
    person: 'Zoë',
    pause: () {
      looked.complete();
      return Completer<void>().future;
    },
  );
  (pressed ? setUp.install() : setUp.goOn()).listen(
    stands.add,
    onDone: looked.complete,
  );
  await looked.future.timeout(const Duration(seconds: 30));
  return stands.last;
}

void main() {
  late KeptWslSetUp begun;

  setUp(
    () =>
        begun = KeptWslSetUp()
          ..left = (process: null, ubuntu: UbuntuLeft.begun, restart: null),
  );

  group('Given a new Ubuntu that Ruddr put in,', () {
    late ScratchUbuntu ubuntu;

    setUp(() async => ubuntu = await ScratchUbuntu.scratch());

    test("when Ruddr goes on there for Zoë, "
        'then it has the user zoe, whom it starts as, and is ready.', () async {
      final stand = await goOnIn(ubuntu, person: 'Zoë', kept: begun);

      expect(
        [ubuntu.people, ubuntu.startsAs, (stand as WslReady).putIn],
        [
          ['zoe'],
          'zoe',
          isTrue,
        ],
      );
    });

    test('when Ruddr goes on there for Zoë, '
        "then zoe's sudo asks for no password.", () async {
      await goOnIn(ubuntu, person: 'Zoë', kept: begun);

      expect(ubuntu.holds('sudoers.d/ruddr'), 'zoe ALL=(ALL) NOPASSWD:ALL\n');
    });

    test("when Ruddr goes on there for Backup, a user of the system's, "
        'then it has the user ruddr, whom it starts as.', () async {
      await goOnIn(ubuntu, person: 'Backup', kept: begun);

      expect(
        [ubuntu.people, ubuntu.startsAs],
        [
          ['ruddr'],
          'ruddr',
        ],
      );
    });

    test(
      "when Ruddr goes on there for Staff, a group of the system's and no user, "
      'then it has the user ruddr, whom it starts as.',
      () async {
        await goOnIn(ubuntu, person: 'Staff', kept: begun);

        expect(
          [ubuntu.people, ubuntu.startsAs],
          [
            ['ruddr'],
            'ruddr',
          ],
        );
      },
    );
  });

  test('Given an Ubuntu that Ruddr put in, closed once zoe was made there, '
      'when Ruddr goes on there again for Zoë, '
      "then it's Ruddr's still, with zoe alone, and is ready.", () async {
    final ubuntu = await ScratchUbuntu.scratch();
    await goOnIn(ubuntu, person: 'Zoë', kept: begun);
    begun.left = (process: null, ubuntu: UbuntuLeft.begun, restart: null);

    final stand = await goOnIn(ubuntu, person: 'Zoë', kept: begun);

    expect(
      [ubuntu.people, (stand as WslReady).putIn],
      [
        ['zoe'],
        isTrue,
      ],
    );
  });

  group("Given an Ubuntu by hand, with its first start's questions to ask,", () {
    late ScratchUbuntu ubuntu;

    setUp(() async {
      ubuntu = await ScratchUbuntu.scratch();
      ubuntu.stands = DistroStand.unopened;
      await ubuntu.hasFirstStart();
    });

    test('when Ruddr looks at it, '
        'then it waits for them, at Install WSL (A486).', () async {
      final stand = await firstLookAt(ubuntu);

      expect(stand, const WslStopped(WslStop.asked));
    });

    test(
      "when Ruddr looks at it as a terminal asks them, and Install WSL is clicked, "
      'then it opens no window of its own (A486).',
      () async {
        await ubuntu.runsFirstStart();

        final stand = await firstLookAt(ubuntu, pressed: true);

        expect(
          [stand, ubuntu.opened],
          [const WslStopped(WslStop.installing), isEmpty],
        );
      },
    );

    test('when Install WSL is clicked with no terminal at them, '
        'then Ubuntu opens in a window (A486).', () async {
      await firstLookAt(ubuntu, pressed: true);

      expect(ubuntu.opened, ['Ubuntu']);
    });

    test('when a user is named in its settings, and Ruddr looks at it, '
        'then it goes on in it (A486).', () async {
      await ubuntu.write('wsl.conf', '[user]\ndefault=ana\n');

      final stand = await firstLookAt(ubuntu);

      expect(stand, isA<WslReady>());
    });
  });

  test('Given a distro meant to run as root, with no first start of its own, '
      'when Ruddr looks at it, '
      'then it goes on in it (A486).', () async {
    final ubuntu = await ScratchUbuntu.scratch();
    ubuntu.stands = DistroStand.unopened;

    final stand = await firstLookAt(ubuntu);

    expect(stand, isA<WslReady>());
  });

  group(
    "Given Ruddr closed as it put an Ubuntu in, which failed, and an Ubuntu of yours there since, which starts as ana,",
    () {
      late ScratchUbuntu ubuntu;

      setUp(() async => ubuntu = await ScratchUbuntu.scratch(person: 'ana'));

      test(
        'when Ruddr goes on for Zoë, '
        'then yours is gone on in as it is, with ana alone, and no settings of its own written.',
        () async {
          final stand = await goOnIn(ubuntu, person: 'Zoë', kept: begun);

          expect(
            [
              (stand as WslReady).putIn,
              ubuntu.people,
              ubuntu.holds('wsl.conf'),
              ubuntu.holds('sudoers.d/ruddr'),
            ],
            [
              isFalse,
              ['ana'],
              isNull,
              isNull,
            ],
          );
        },
      );

      test('when Ruddr goes on for Zoë, '
          'then it keeps no more that it put one in.', () async {
        await goOnIn(ubuntu, person: 'Zoë', kept: begun);

        expect(begun.left, WslSetUpFile.nothing);
      });
    },
  );
}
