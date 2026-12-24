@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart' show wifiClient;

/// Anywhere's two keys in a pairing (S477; anywhere.md, How the two meet;
/// anywhere/p1 A), against the compiled server: its endpoint's Ed25519 key,
/// made once in its data folder and kept across restarts and pairing
/// resets, whose public key, the server's EndpointId, a code's QR and a
/// keyed claim's answer name; and a phone's own EndpointId, which its keyed
/// claim names and its pairing keeps. The claim from before (`claim`)
/// answers as it did, the token alone.
void main() {
  /// The compiled server in a fresh data folder of its own, stopped when
  /// the test or group ends.
  Future<StartedServer> started({int? wifiPort}) async {
    // No Codex: the server never runs this machine's for its models,
    // which would write its journal in the scratch home.
    final noCodex = await Directory.systemTemp.createTemp('no-codex.');
    addTearDown(() => noCodex.delete(recursive: true));
    final server = await StartedServer.start(
      listeners: wifiPort == null ? 1 : 2,
      environment: {
        'RUDDR_CODEX': '${noCodex.path}/codex',
        if (wifiPort != null) 'RUDDR_WIFI_PORT': '$wifiPort',
      },
    );
    addTearDown(server.stop);
    return server;
  }

  /// The endpoint's key file in [server]'s data folder.
  File keyOf(StartedServer server) =>
      File('${server.folder}/anywhere/endpoint.key');

  /// The EndpointId of the Ed25519 key whose 32 bytes are [secret]: its
  /// public key, as base64url with no padding.
  Future<String> endpointIdOf(List<int> secret) async {
    final pair = await Ed25519().newKeyPairFromSeed(secret);
    final public = await pair.extractPublicKey();
    return base64Url.encode(public.bytes).replaceAll('=', '');
  }

  /// A client of [server]'s with [token], a paired app's, or none.
  Client clientOf(StartedServer server, [String? token]) {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(client.close);
    return client;
  }

  /// The EndpointId kept on each of [server]'s paired apps, by what it
  /// runs on, as its database holds them now.
  Map<String, String?> endpointIdsKept(StartedServer server) {
    final db = sqlite3.open(
      '${server.folder}/ruddr_dev.db',
      mode: OpenMode.readOnly,
    );
    try {
      return {
        for (final row in db.select(
          'SELECT "platform", "endpointId" FROM "paired_device"',
        ))
          row['platform'] as String: row['endpointId'] as String?,
      };
    } finally {
      db.close();
    }
  }

  group('Given a fresh data folder,', () {
    group(
      'when the compiled server starts in it, and your app makes a code,',
      () {
        late List<int> secret;
        late int mode;
        late String keyId;
        late String? qrId;

        setUpAll(() async {
          final server = await started();
          final key = keyOf(server);
          secret = await key.readAsBytes();
          mode = (await key.stat()).mode & 0x1ff;
          keyId = await endpointIdOf(secret);
          final app = clientOf(server, await server.appToken);
          qrId = (await app.pairing.code()).endpointId;
        });

        test(
          'then the folder holds the endpoint\'s key, its 32 bytes, readable by you alone.',
          () {
            expect((secret.length, mode.toRadixString(8)), (32, '600'));
          },
        );

        test(
          'then the code\'s QR names that key\'s EndpointId, as base64url.',
          () {
            expect(qrId, keyId);
          },
        );
      },
    );
  });

  group(
    'Given the compiled server, started in a fresh data folder, and the EndpointId your app\'s code named,',
    () {
      late StartedServer server;
      late List<int> secret;
      late String? before;

      setUp(() async {
        server = await started();
        secret = await keyOf(server).readAsBytes();
        final app = clientOf(server, await server.appToken);
        before = (await app.pairing.code()).endpointId;
      });

      group('when it restarts, and your app makes a code again,', () {
        late List<int> after;
        late String? again;

        setUp(() async {
          final restarted = await server.restarted();
          addTearDown(restarted.stop);
          after = await keyOf(restarted).readAsBytes();
          final app = clientOf(restarted, await server.appToken);
          again = (await app.pairing.code()).endpointId;
        });

        test('then its key reads the same.', () {
          expect(after, secret);
        });

        test('then the QR names the same EndpointId.', () {
          expect(again, allOf(isNotNull, before));
        });
      });

      group(
        'when you reset pairing, your app pairs again with no code, and makes a code,',
        () {
          late List<int> after;
          late String? again;

          setUp(() async {
            await clientOf(server, await server.appToken).pairing.reset();
            final paired = await clientOf(
              server,
            ).pairing.claim(DevicePlatform.windows, null);
            after = await keyOf(server).readAsBytes();
            again = (await clientOf(
              server,
              paired,
            ).pairing.code()).endpointId;
          });

          test('then its key reads the same.', () {
            expect(after, secret);
          });

          test('then the QR names the same EndpointId.', () {
            expect(again, allOf(isNotNull, before));
          });
        },
      );
    },
  );

  group(
    'Given the compiled server, started in a fresh data folder, its open claim free,',
    () {
      late StartedServer server;
      late String serverId;

      setUpAll(() async {
        server = await started();
        serverId = await endpointIdOf(await keyOf(server).readAsBytes());
      });

      group(
        'when your desktop app makes the open claim with keys, naming no EndpointId,',
        () {
          late PairingToken answer;
          late Map<String, String?> kept;

          setUpAll(() async {
            answer = await clientOf(
              server,
            ).pairing.claimWithKeys(DevicePlatform.windows, null);
            kept = endpointIdsKept(server);
          });

          test('then its pairing keeps no EndpointId.', () {
            expect(kept, {'windows': null});
          });

          test('then the answer names the server\'s EndpointId.', () {
            expect(answer.endpointId, serverId);
          });
        },
      );
    },
  );

  group(
    'Given the compiled server, started in a fresh data folder, and a code your desktop app made,',
    () {
      late StartedServer server;
      late String serverId;
      late String code;

      setUpAll(() async {
        server = await started();
        serverId = await endpointIdOf(await keyOf(server).readAsBytes());
        final app = clientOf(server, await server.appToken);
        code = (await app.pairing.code()).code;
      });

      group(
        'when a phone claims with keys with it, naming its own EndpointId "8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo",',
        () {
          late PairingToken answer;
          late Map<String, String?> kept;

          setUpAll(() async {
            answer = await clientOf(server).pairing.claimWithKeys(
              DevicePlatform.android,
              code,
              endpointId: '8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo',
            );
            kept = endpointIdsKept(server);
          });

          test('then its pairing keeps that EndpointId.', () {
            expect(
              kept['android'],
              '8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo',
            );
          });

          test('then the answer names the server\'s EndpointId.', () {
            expect(answer.endpointId, serverId);
          });
        },
      );
    },
  );

  group(
    'Given the Wi-Fi listener on a free port and the server offer for Pair a phone,',
    () {
      late PairingQr offer;
      late StartedServer server;
      late String serverId;

      setUpAll(() async {
        server = await started(wifiPort: 0);
        await server.untilSaid(
          'wifi: a phone on your Wi-Fi reaches this server through',
        );
        serverId = await endpointIdOf(await keyOf(server).readAsBytes());
        final app = clientOf(server, await server.appToken);
        final events = StreamIterator(app.pairing.pairPhone());
        addTearDown(events.cancel);
        if (!await events.moveNext().timeout(const Duration(seconds: 30))) {
          throw StateError('Pair a phone ended without an offer.');
        }
        offer = events.current.code!;
      });

      group(
        'when a phone sends its EndpointId with a keyed claim over Wi-Fi pinned to the offer\'s certificate,',
        () {
          const phoneId = '8QPBDFRjaMNwdjxSjjO4q3q37nyfRMw8khZYsDepedo';
          late PairingToken answer;
          late String? kept;

          setUpAll(() async {
            final phone = await wifiClient(offer.port!, offer.key!);
            addTearDown(phone.close);
            answer = await phone.pairing.claimWithKeys(
              DevicePlatform.android,
              offer.code,
              endpointId: phoneId,
            );
            kept = endpointIdsKept(server)['android'];
          });

          test('then the offer names the server\'s EndpointId.', () {
            expect(offer.endpointId, serverId);
          });

          test('then the answer names the server\'s EndpointId.', () {
            expect(answer.endpointId, serverId);
          });

          test('then the pairing keeps the phone\'s EndpointId.', () {
            expect(kept, phoneId);
          });

          test(
            'then the answer names neither a home relay nor a direct address, as the server, signed in to no account, runs no Anywhere (S610).',
            () {
              expect([answer.homeRelay, answer.directs], [isNull, isNull]);
            },
          );
        },
      );

      test(
        'when a client with no token makes the open claim with keys on the listener, then it is refused as never taken there, as the open claim is.',
        () async {
          final phone = await wifiClient(offer.port!, offer.key!);
          addTearDown(phone.close);

          final failure = await phone.pairing
              .claimWithKeys(DevicePlatform.windows, null)
              .then<Object?>((_) => null, onError: (Object error) => error);

          expect(failure, isA<ServerpodClientForbidden>());
        },
      );
    },
  );

  group(
    'Given the compiled server, started in a fresh data folder, and a code your desktop app made for a phone whose app is from before S477,',
    () {
      late StartedServer server;
      late String code;

      setUpAll(() async {
        server = await started();
        final app = clientOf(server, await server.appToken);
        code = (await app.pairing.code()).code;
      });

      group(
        'when that phone claims with it through pairing.claim, as its app\'s client calls it, reading the answer as a string,',
        () {
          late String answer;
          late PairingQr made;
          late Map<String, String?> kept;

          setUpAll(() async {
            answer = await clientOf(server).callServerEndpoint<String>(
              'pairing',
              'claim',
              {'platform': DevicePlatform.android, 'code': code},
            );
            made = await clientOf(server, answer).pairing.code();
            kept = endpointIdsKept(server);
          });

          test(
            'then the answer is its token, which a call in your voice takes.',
            () {
              expect(made.code, isNotEmpty);
            },
          );

          test('then its pairing keeps no EndpointId.', () {
            expect(kept, containsPair('android', null));
          });
        },
      );
    },
  );
}
