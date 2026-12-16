import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/fake_api.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';
import 'server_backend_test.dart' show backendOver;

/// Starts the phone's app on [api], its pairing and its note key kept in
/// its keychain, as `main` does: with its [ways] to its PC, as one that
/// pairs on the Wi-Fi starts.
Future<ServerBackend> startPhone(FakeApi api, {PhoneWays? ways}) async {
  final backend = backendOver(api);
  await backend.startPairing(
    keep: KeychainTokens(),
    platform: TargetPlatform.android,
    phone: true,
    pushTarget: () async => 'fcm-1',
    ways: ways,
  );
  await pumpEventQueue();
  return backend;
}

/// The phone's ways to its PC, from what its keychain keeps, with no PC
/// the build names.
Future<PhoneWays> waysOf() =>
    PhoneWays.start(keep: KeychainTokens(), built: null);

/// The note key each register gave [api], in order; none for one that
/// gave none.
List<String?> registeredKeys(FakeApi api) => [
  for (final call in api.calls)
    if (call case ['registerDevice', _, _, ...final key])
      key.isEmpty ? null : key.single as String,
];

/// The phone's note key (SPEC §24): made once, kept in its keychain beside
/// its pairing's token, and given at each register, so that a phone paired
/// before gets one with no new pairing.
void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // PhoneWays makes its https the app's own, pinned to the PC it pairs
  // with: each test puts back the one before.
  setUp(reachLoopback);

  setUp(() {
    final pinned = PinnedHttps.here.pc;
    addTearDown(() => PinnedHttps.here.pc = pinned);
  });

  test(
    'Given an Android phone with an FCM token and nothing in its keychain, '
    'when its app first starts and waits to pair on the Wi-Fi, '
    'then its keychain keeps a note key already, before any register.',
    () async {
      final api = FakeApi();

      final backend = await startPhone(api, ways: await waysOf());

      expect(
        (
          pairing: backend.pairing.value,
          registers: registeredKeys(api).length,
          kept: await KeychainTokens().keptNoteKey() != null,
        ),
        (pairing: AppPairing.unpaired, registers: 0, kept: true),
      );
    },
  );

  group('Given the phone with nothing in its keychain, its app started,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = await startPhone(api);
    });

    test(
      'when it registers "fcm-1", '
      'then the server is given the public half of the note key its keychain keeps now.',
      () async {
        await backend.registerDevice('fcm-1');
        final kept = await KeychainTokens().keptNoteKey();

        expect(registeredKeys(api), [kept!.publicKey]);
      },
    );

    test(
      'when it registers "fcm-1" as it starts and "fcm-2" as FCM refreshes it, at once, '
      'then the server is given the note key its keychain keeps, both times.',
      () async {
        await Future.wait([
          backend.registerDevice('fcm-1'),
          backend.registerDevice('fcm-2'),
        ]);
        final kept = await KeychainTokens().keptNoteKey();

        expect(registeredKeys(api), [kept!.publicKey, kept.publicKey]);
      },
    );
  });

  group(
    'Given the phone paired with "t1", whose app started once and registered "fcm-1",',
    () {
      late FakeApi first;
      late ServerBackend backend;

      setUp(() async {
        await KeychainTokens().write('t1');
        first = FakeApi();
        backend = await startPhone(first, ways: await waysOf());
        await backend.registerDevice('fcm-1');
      });

      test('when its app starts again and registers "fcm-1", '
          'then the server is given the same note key.', () async {
        final again = FakeApi();
        await (await startPhone(
          again,
          ways: await waysOf(),
        )).registerDevice('fcm-1');

        expect(registeredKeys(again), [registeredKeys(first).single!]);
      });

      test(
        'when it pairs anew on the Wi-Fi with the test PC over https at 127.0.0.1, which gives "t2" for the code C2, '
        'and its app starts again and registers "fcm-1", '
        'then its keychain keeps "t2", and the server is given the same note key.',
        () async {
          final [port] = await freePorts(1);
          await fakeRuddr(port, secure: testPcSecurity());
          first.claimAnswers.add('t2');
          await backend.pairOnWiFi(
            PairingQr(
              addresses: const ['127.0.0.1'],
              port: port,
              code: 'C2',
              key: testPcKey,
              name: 'Studio-PC',
            ),
          );
          final again = FakeApi();
          await (await startPhone(
            again,
            ways: await waysOf(),
          )).registerDevice('fcm-1');
          final token = await KeychainTokens().read();

          expect(token, 't2');
          expect(registeredKeys(again), [registeredKeys(first).single!]);
        },
      );

      test(
        'when the server forgets its pairing, it pairs anew with the code "C2" its push brings, '
        'and its app starts again and registers "fcm-1", '
        'then its keychain keeps "t2", and the server is given the same note key.',
        () async {
          first.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.held),
          );
          await pumpEventQueue();
          first.claimAnswers.add('t2');
          await backend.pairWith('C2');
          final again = FakeApi();
          await (await startPhone(
            again,
            ways: await waysOf(),
          )).registerDevice('fcm-1');
          final token = await KeychainTokens().read();

          expect(token, 't2');
          expect(registeredKeys(again), [registeredKeys(first).single!]);
        },
      );
    },
  );
}
