import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/fake_api.dart';
import '../support/keychains.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';

/// Why a phone whose PC answers on the Wi-Fi still isn't paired, each by its
/// kind (A571), so that Pair with your PC says each in words of its own.
void main() {
  group(
    'Given the test PC over https at 127.0.0.1, and a phone that keeps nothing,',
    () {
      late int port;
      late FakeApi api;
      late SlowKeychain keep;
      late ServerBackend backend;

      setUp(() async {
        final [pc, nowhere] = await freePorts(2);
        port = pc;
        await fakeRuddr(port, secure: testPcSecurity());
        keep = SlowKeychain();
        api = FakeApi();
        backend = ServerBackend(api);
        await backend.startPairing(
          keep: keep,
          platform: TargetPlatform.android,
          phone: true,
          ways: await PhoneWays.start(
            keep: keep,
            built: Uri.parse('http://127.0.0.1:$nowhere/'),
          ),
        );
      });

      /// What pairing by the test PC's QR fails with.
      Future<Object?> pairingFails() => backend
          .pairOnWiFi(
            PairingQr(
              addresses: const ['127.0.0.1'],
              port: port,
              code: 'KTF4QX',
              key: testPcKey,
              name: 'Studio-PC',
            ),
          )
          .then<Object?>((_) => null, onError: (Object error) => error);

      test(
        'when its server refuses the code it pairs with as unauthorized, then the code is refused.',
        () async {
          api.claimAnswers.add(
            wire.AgentException(
              kind: wire.AgentErrorKind.unauthorized,
              message: 'that code pairs nothing',
            ),
          );

          final failure = await pairingFails();

          expect(failure, isA<CodeRefused>());
        },
      );

      test(
        'when its server takes no code from it for a while, then the phone is held off.',
        () async {
          api.claimAnswers.add(
            wire.AgentException(
              kind: wire.AgentErrorKind.heldOff,
              message: 'too many wrong codes',
            ),
          );

          final failure = await pairingFails();

          expect(failure, isA<HeldOff>());
        },
      );

      test(
        'when its server refuses the claim with a kind this app does not know, then the claim broke off.',
        () async {
          api.claimAnswers.add(
            wire.AgentException(
              kind: wire.AgentErrorKind.unknown,
              message: 'not now',
            ),
          );

          final failure = await pairingFails();

          expect(failure, isA<ClaimBroke>());
        },
      );

      test(
        'when its connection breaks as it claims, and as it claims again, then the claim broke off, never that no way in answers.',
        () async {
          api.claimAnswers
            ..add(const SocketException('Connection reset by peer'))
            ..add(const SocketException('Connection reset by peer'));

          final failure = await pairingFails();

          expect(failure, isA<ClaimBroke>());
        },
      );

      group("when its claim is answered and its keychain can't keep it,", () {
        late Object? failure;

        setUp(() async {
          api.claimAnswers.add('token-1');
          keep.refuses = true;
          failure = await pairingFails();
        });

        test('then the pairing was not kept.', () {
          expect(failure, isA<PairingNotKept>());
        });

        test('then its calls carry no token.', () {
          expect(api.pairedToken, isNull);
        });
      });
    },
  );
}
