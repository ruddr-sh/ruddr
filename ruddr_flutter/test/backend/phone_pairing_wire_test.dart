import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// Pair a phone through the server's `pairing.pairPhone` (S448; phone.md,
// *On your own Wi-Fi*), and the machine's rename, as the window asks the
// server for them.

/// A made-up SHA-256 of the Wi-Fi listener's certificate, in hex.
const key = '9b41d07ce35a28f6b1047d2ea95c3f80e6d12a74bc58903f17e6a2d4c0b95e81';

/// A code event as the server sends it, with what its QR carries.
wire.PhonePairingEvent offered(
  String code, {
  required DateTime endsAt,
  required int? port,
  required String? key,
}) => wire.PhonePairingEvent(
  kind: wire.PhonePairingEventKind.code,
  code: wire.PairingQr(
    code: code,
    endsAt: endsAt,
    port: port,
    key: key,
    name: 'Studio-PC',
  ),
);

/// What [pairing] ends with: its error, or null for an event or none.
Future<Object?> endOf(Stream<PhonePairing> pairing) =>
    pairing.first.then((_) => null, onError: (Object error) => error);

void main() {
  group('Given Pair a phone open on the server,', () {
    late FakeApi api;
    late Heard<PhonePairing> pairings;

    setUp(() {
      api = FakeApi();
      pairings = Heard(backendOver(api).pairPhone());
    });

    test(
      "when the server gives the code 8Q3-M7T, ending at 10:05, on its Wi-Fi listener's port 8744 with its key, "
      'then Pair a phone shows 8Q3M7T until 10:05, with that port and key.',
      () async {
        await api.tellPhonePairing(
          offered(
            '8Q3-M7T',
            endsAt: DateTime.utc(2026, 12, 13, 10, 5),
            port: 8744,
            key: key,
          ),
        );

        expect(
          pairings.said.single,
          PairingOffer(
            code: '8Q3M7T',
            endsAt: DateTime.utc(2026, 12, 13, 10, 5),
            port: 8744,
            key: key,
          ),
        );
      },
    );

    test(
      "when the server gives the code 8Q3-M7T with its EndpointId 11qYAYKx…, "
      "then Pair a phone's offer carries both keys for its QR (A331).",
      () async {
        await api.tellPhonePairing(
          wire.PhonePairingEvent(
            kind: wire.PhonePairingEventKind.code,
            code: wire.PairingQr(
              code: '8Q3-M7T',
              endsAt: DateTime.utc(2026, 12, 13, 10, 5),
              port: 8744,
              key: key,
              name: 'Studio-PC',
              endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
            ),
          ),
        );
        final offer = pairings.said.single as PairingOffer;
        final qr = PairingQr.of(
          offer,
          addresses: const ['192.168.1.23'],
          name: 'Studio-PC',
        );
        final scanned = PairingQr.read(qr.payload);

        expect(
          offer,
          PairingOffer(
            code: '8Q3M7T',
            endsAt: DateTime.utc(2026, 12, 13, 10, 5),
            port: 8744,
            key: key,
            endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
          ),
        );
        expect(
          (scanned?.key, scanned?.endpointId),
          (key, '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'),
        );
      },
    );

    test(
      "when the server gives the code 8Q3-M7T with its EndpointId 11qYAYKx… and the pairing ticket 8tWqf3vZ…, "
      "then Pair a phone's offer carries the ticket for its QR (A332).",
      () async {
        await api.tellPhonePairing(
          wire.PhonePairingEvent(
            kind: wire.PhonePairingEventKind.code,
            code: wire.PairingQr(
              code: '8Q3-M7T',
              endsAt: DateTime.utc(2026, 12, 13, 10, 5),
              port: 8744,
              key: key,
              name: 'Studio-PC',
              endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
              ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
            ),
          ),
        );

        expect(
          (pairings.said.single as PairingOffer).ticket,
          '8tWqf3vZ0kQx1RmE7yH2Lg',
        );
      },
    );

    test('when the server gives the code 8Q3-M7T, then H2W-Z9C as it ends, '
        'then Pair a phone shows 8Q3M7T, then H2WZ9C.', () async {
      await api.tellPhonePairing(
        offered(
          '8Q3-M7T',
          endsAt: DateTime.utc(2026, 12, 13, 10, 5),
          port: 8744,
          key: key,
        ),
      );
      await api.tellPhonePairing(
        offered(
          'H2W-Z9C',
          endsAt: DateTime.utc(2026, 12, 13, 10, 10),
          port: 8744,
          key: key,
        ),
      );

      expect(
        [for (final pairing in pairings.said) (pairing as PairingOffer).code],
        ['8Q3M7T', 'H2WZ9C'],
      );
    });

    test('when a phone on Android claims the code shown, '
        'then Pair a phone reads it paired, on Android.', () async {
      await api.tellPhonePairing(
        wire.PhonePairingEvent(
          kind: wire.PhonePairingEventKind.paired,
          platform: wire.DevicePlatform.android,
        ),
      );

      expect(pairings.said.single, const PhonePaired(system: 'Android'));
    });

    test(
      'when a phone claims the code shown, '
      'then the window stops listening and opens no pairing again.',
      () async {
        await api.tellPhonePairing(
          wire.PhonePairingEvent(
            kind: wire.PhonePairingEventKind.paired,
            platform: wire.DevicePlatform.android,
          ),
        );

        expect(
          [for (final pairing in api.phonePairings) pairing.hasListener],
          [false],
        );
      },
    );

    test('when the server drops the pairing before a phone claims it, '
        'then the window opens it again, for a fresh code.', () async {
      await api.phonePairings.single.close();
      await pumpEventQueue();

      expect(
        [for (final pairing in api.phonePairings) pairing.hasListener],
        [false, true],
      );
    });
  });

  test('Given Pair a phone open on the server, '
      'when the window closes it, '
      "then the server's pairing is cancelled, which ends its code.", () async {
    final api = FakeApi();
    final pairing = backendOver(api).pairPhone().listen((_) {});

    await pairing.cancel();

    expect(api.phonePairings.single.hasListener, isFalse);
  });

  test(
    'Given a server that runs no Wi-Fi listener, '
    'when Pair a phone opens and its code comes with no port and no key, '
    "then it's refused, in words that say your PC can't pair one over your Wi-Fi now, and to restart it.",
    () async {
      final api = FakeApi();

      final end = endOf(backendOver(api).pairPhone());
      await api.tellPhonePairing(
        offered(
          '8Q3-M7T',
          endsAt: DateTime.utc(2026, 12, 13, 10, 5),
          port: null,
          key: null,
        ),
      );
      final error = await end;

      expect(
        error,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          "Your PC can't pair a phone over your Wi-Fi now. Restart it, then try again.",
        ),
      );
    },
  );

  test(
    'Given a server from before S448, which has no pairPhone, '
    'when Pair a phone opens, '
    "then it's refused, in words that say to update Ruddr on your PC.",
    () async {
      final api = FakeApi();

      final end = endOf(backendOver(api).pairPhone());
      await api.tellPhonePairing(null);
      final error = await end;

      expect(
        error,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Update Ruddr on your PC to pair on your Wi-Fi',
        ),
      );
    },
  );

  test('Given a server that renames its machine, '
      'when you rename the machine Studio-PC, '
      'then the server is asked to rename it Studio-PC.', () async {
    final api = FakeApi();

    await backendOver(api).renameMachine('Studio-PC');

    expect(api.calls, [
      ['renameMachine', 'Studio-PC'],
    ]);
  });
}
