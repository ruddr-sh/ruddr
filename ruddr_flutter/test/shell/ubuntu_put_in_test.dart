import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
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

void main() {
  late KeptWslSetUp begun;

  setUp(
    () =>
        begun = KeptWslSetUp()
          ..left = (process: null, ubuntu: UbuntuLeft.begun),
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
    begun.left = (process: null, ubuntu: UbuntuLeft.begun);

    final stand = await goOnIn(ubuntu, person: 'Zoë', kept: begun);

    expect(
      [ubuntu.people, (stand as WslReady).putIn],
      [
        ['zoe'],
        isTrue,
      ],
    );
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
