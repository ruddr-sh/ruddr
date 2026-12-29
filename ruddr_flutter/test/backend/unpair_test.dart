import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_ways.dart';
import '../support/fake_api.dart';
import '../support/keychains.dart';
import '../support/local_servers.dart';
import '../support/pair_with_pc.dart' show studioKept, studioQr;
import 'server_backend_test.dart' show backendOver, heard;

// The phones paired with this PC, one unpaired from the desktop, a phone that
// leaves its PC, and one its PC doesn't admit any more (S574; phone.md, *On your own Wi-Fi*; unpair/p1 B), as
// the app asks the server for them.

void main() {
  group("Given the desktop's app listing the phones paired,", () {
    late FakeApi api;
    late List<List<PairedPhone>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(backendOver(api).pairedPhones());
      await pumpEventQueue();
    });

    test(
      'when the server tells a Pixel 9 here now, an Android phone that told no model, last here at 9:30, and an iPhone that told none, never here since, '
      'then the app lists them so, by their models or their kinds of phone.',
      () async {
        final at = DateTime.utc(2026, 12, 21, 9, 30);

        api.phoneLists.last.add(
          wire.PairedPhonesEvent(
            kind: wire.PairedPhonesEventKind.phones,
            phones: [
              wire.PairedPhone(
                id: 1,
                platform: wire.DevicePlatform.android,
                model: 'Pixel 9',
                here: true,
              ),
              wire.PairedPhone(
                id: 2,
                platform: wire.DevicePlatform.android,
                here: false,
                lastHereAt: at,
              ),
              wire.PairedPhone(
                id: 3,
                platform: wire.DevicePlatform.iOS,
                here: false,
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(lists, [
          [
            const PairedPhone(id: 1, name: 'Pixel 9', here: true),
            PairedPhone(
              id: 2,
              name: 'Android phone',
              here: false,
              lastHere: at,
            ),
            const PairedPhone(id: 3, name: 'iPhone', here: false),
          ],
        ]);
      },
    );

    test('when the server tells a kind of event the app doesn\'t know, '
        'then it lists nothing.', () async {
      api.phoneLists.last.add(
        wire.PairedPhonesEvent(kind: wire.PairedPhonesEventKind.unknown),
      );
      await pumpEventQueue();

      expect(lists, isEmpty);
    });

    test('when the server is from before it, '
        'then it lists nothing, and asks no more.', () async {
      api.phoneLists.last.add(null);
      await pumpEventQueue();

      expect([lists, api.phoneLists.length], [<List<PairedPhone>>[], 1]);
    });
  });

  group(
    'Given a Pixel 9 paired with Studio-PC on the Wi-Fi, holding "phone-token",',
    () {
      final studio = PairedPc.of(studioQr(endpointId: testServerId));
      late FakeApi api;
      late MemoryTokens keep;
      late StandInAnywhere anywhere;
      late ServerBackend backend;

      setUp(() async {
        // PhoneWays makes its https the app's own, pinned to the PC it pairs
        // with: each test puts back the one before.
        reachLoopback();
        final pinned = PinnedHttps.here.pc;
        addTearDown(() => PinnedHttps.here.pc = pinned);
        api = FakeApi();
        keep = MemoryTokens('phone-token', studio);
        // Never dialled: no look of its ways begins.
        anywhere = StandInAnywhere(behind: 0);
        backend = backendOver(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          pushTarget: () async => 'fcm-1',
          ways: await PhoneWays.ready(
            keep: keep,
            built: null,
            anywhere: anywhere,
          ),
          model: () async => 'Pixel 9',
        );
        await pumpEventQueue();
        api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.paired),
        );
        await pumpEventQueue();
      });

      /// Has the phone leave its PC, and gives what it fails with, null once
      /// it left.
      Future<Object?> leaves() => backend.leave().then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      );

      /// How the phone stands: with its pairing, the token its keychain
      /// keeps, the one its calls carry, and the PC it keeps.
      Future<(AppPairing, String?, String?, PairedPc?)> stands() async => (
        backend.pairing.value,
        await keep.read(),
        api.pairedToken,
        backend.pairedPc.value,
      );

      test(
        'when it starts, '
        "then its pairing's watch tells its model, and names no push target, registered apart (L497).",
        () {
          expect(
            [
              for (final watch in api.pairingWatches)
                (watch.target, watch.model),
            ],
            [(null, 'Pixel 9')],
          );
        },
      );

      test(
        'when it leaves, and its PC answers, '
        'then it stands unpaired, its token forgotten, Studio-PC kept.',
        () async {
          final failed = await leaves();

          expect(
            (failed, await stands()),
            (null, (AppPairing.unpaired, null, null, studio)),
          );
        },
      );

      test('when it leaves, unpaired from the desktop a moment before, '
          'then it stands unpaired, as if it had left.', () async {
        api.leaveAnswers.add(wire.ServerpodClientUnauthorized());

        final failed = await leaves();

        expect(
          (failed, await stands()),
          (null, (AppPairing.unpaired, null, null, studio)),
        );
      });

      test("when it leaves, and its PC can't be reached, "
          'then it is out of reach, still paired with its token.', () async {
        api.leaveAnswers.add(const SocketException('No route to host'));

        final failed = await leaves();

        expect(
          [failed, await stands()],
          [
            isA<OutOfReach>(),
            (AppPairing.paired, 'phone-token', 'phone-token', studio),
          ],
        );
      });

      test('when it leaves, its PC out of reach already, '
          'then it is out of reach at once, its PC never asked.', () async {
        backend.reach.value = ServerReach.lost(
          since: DateTime.utc(2026, 12, 21, 9),
        );

        final failed = await leaves();

        expect(
          [
            failed,
            [for (final call in api.calls) call.first],
          ],
          [isA<OutOfReach>(), isNot(contains('leavePairing'))],
        );
      });

      test('when it leaves, and its PC goes out of reach before it answers, '
          'then it is out of reach, still paired with its token.', () async {
        api.leaveAnswers.add(Completer<void>().future);
        final failing = leaves();
        await pumpEventQueue();

        backend.reach.value = ServerReach.lost(
          since: DateTime.utc(2026, 12, 21, 9),
        );
        final failed = await failing;

        expect(
          [failed, await stands()],
          [
            isA<OutOfReach>(),
            (AppPairing.paired, 'phone-token', 'phone-token', studio),
          ],
        );
      });

      test(
        "when Studio-PC's server, reached through Anywhere, says it doesn't admit it, as one unpaired while it was off, "
        'then it stands unpaired, its token forgotten, Studio-PC kept.',
        () async {
          anywhere.refusedBy(testServerId);
          await pumpEventQueue();

          expect(await stands(), (AppPairing.unpaired, null, null, studio));
        },
      );

      test(
        "when another PC's server, reached through Anywhere, says it doesn't admit it, "
        'then it stands paired with Studio-PC still, with its token.',
        () async {
          anywhere.refusedBy('AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8');
          await pumpEventQueue();

          expect(await stands(), (
            AppPairing.paired,
            'phone-token',
            'phone-token',
            studio,
          ));
        },
      );

      test(
        "when it leaves a server from before it, "
        "then it says to update Ruddr there, still paired with its token.",
        () async {
          api.lacks.add('pairing.leave');

          final failed = await leaves();

          expect(
            [failed, await stands()],
            [
              isA<Refused>().having(
                (refused) => refused.reason,
                'why',
                "Update Ruddr on your PC to unpair one phone",
              ),
              (AppPairing.paired, 'phone-token', 'phone-token', studio),
            ],
          );
        },
      );
    },
  );

  group(
    'Given a phone paired with Studio-PC, holding "phone-token", starting while its keychain is slow to read,',
    () {
      final studio = PairedPc.of(studioQr(endpointId: testServerId));
      late FakeApi api;
      late SlowKeychain keep;
      late StreamController<void> keptBehind;
      late StandInAnywhere anywhere;
      late ServerBackend backend;
      late Future<void> starting;

      setUp(() async {
        reachLoopback();
        final pinned = PinnedHttps.here.pc;
        addTearDown(() => PinnedHttps.here.pc = pinned);
        api = FakeApi();
        keep = SlowKeychain();
        await keep.writePaired('phone-token', studio);
        keptBehind = StreamController();
        addTearDown(keptBehind.close);
        // Never dialled: no look of its ways begins.
        anywhere = StandInAnywhere(behind: 0);
        final ways = await PhoneWays.ready(
          keep: keep,
          built: null,
          anywhere: anywhere,
        );
        backend = backendOver(api);
        keep.holdingReads = true;
        starting = backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: ways,
          keptBehind: keptBehind.stream,
        );
        await pumpEventQueue();
      });

      /// Lets every read of its keychain held answer, in order, and the
      /// phone start.
      Future<void> keychainAnswers() async {
        keep.holdingReads = false;
        for (final read in keep.heldReads) {
          read.complete();
        }
        await starting;
        await pumpEventQueue();
      }

      /// How the phone stands: with its pairing, the token its keychain
      /// keeps, the one its calls carry, and the PC it keeps.
      Future<(AppPairing, String?, String?, PairedPc?)> stands() async => (
        backend.pairing.value,
        await keep.read(),
        api.pairedToken,
        backend.pairedPc.value,
      );

      test(
        "when Studio-PC's server, reached through Anywhere, says it doesn't admit it, and its keychain answers then, "
        'then it stands unpaired, its token forgotten, Studio-PC kept.',
        () async {
          anywhere.refusedBy(testServerId);
          await pumpEventQueue();
          await keychainAnswers();

          expect(await stands(), (AppPairing.unpaired, null, null, studio));
        },
      );

      test(
        'when it\'s refused so, its push handler keeps "token-2" behind it and says so, and its keychain answers then, '
        'then it holds "token-2", and its calls carry it.',
        () async {
          anywhere.refusedBy(testServerId);
          await pumpEventQueue();
          keep.holdingReads = false;
          await keep.write('token-2');
          keptBehind.add(null);
          await pumpEventQueue();
          await keychainAnswers();

          expect(await stands(), (
            AppPairing.unknown,
            'token-2',
            'token-2',
            studio,
          ));
        },
      );
    },
  );

  group(
    'Given a phone paired with Studio-PC, its watch open, whose runner has yet to say its model,',
    () {
      late FakeApi api;
      late Completer<String?> model;

      setUp(() async {
        reachLoopback();
        final pinned = PinnedHttps.here.pc;
        addTearDown(() => PinnedHttps.here.pc = pinned);
        api = FakeApi();
        model = Completer();
        final keep = MemoryTokens('phone-token', studioKept);
        await backendOver(api).startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          pushTarget: () async => 'fcm-1',
          ways: await PhoneWays.ready(keep: keep, built: null),
          model: () => model.future,
        );
        await pumpEventQueue();
        api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.paired),
        );
        await pumpEventQueue();
      });

      /// The model each opening of its watch told, and whether that one is
      /// open still.
      List<(String?, bool)> watches() => [
        for (final watch in api.pairingWatches)
          (watch.model, watch.states.hasListener),
      ];

      test(
        "when its runner says it's a Pixel 9, "
        'then its watch opens again, telling it, in place of the one before.',
        () async {
          model.complete('Pixel 9');
          await pumpEventQueue();

          expect(watches(), [(null, false), ('Pixel 9', true)]);
        },
      );

      test("when its runner can't say it, "
          'then its watch stays open as it was.', () async {
        model.complete(null);
        await pumpEventQueue();

        expect(watches(), [(null, true)]);
      });
    },
  );
}
