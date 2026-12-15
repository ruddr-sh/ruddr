import 'dart:async';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// The server's listener for a phone on your Wi-Fi (S448; SPEC §14 and
/// §15; phone.md, On your own Wi-Fi): the compiled server, its listener on
/// a free port, serving https with the certificate a phone pins by the key
/// a code's QR carries, kept across restarts, behind a gate of its own.
void main() {
  const listens = 'wifi: a phone on your Wi-Fi reaches this server through';

  /// The compiled server, with its Wi-Fi listener on a free port, once it
  /// listens there.
  Future<StartedServer> startWithWifi() async {
    final server = await StartedServer.start(
      listeners: 2,
      environment: {'RUDDR_WIFI_PORT': '0'},
    );
    addTearDown(server.stop);
    await server.untilSaid(listens);
    return server;
  }

  /// [call] on [server]'s API port, with [token], a paired app's, or none.
  Future<T> onApi<T>(
    StartedServer server,
    String? token,
    Future<T> Function(Client client) call,
  ) async {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    try {
      return await call(client);
    } finally {
      client.close();
    }
  }

  /// [call] through [server]'s Wi-Fi listener, pinned to [key], with
  /// [token], a paired app's, or none.
  Future<T> onWifi<T>(
    StartedServer server,
    String key,
    String? token,
    Future<T> Function(Client client) call,
  ) async {
    final client = wifiClient(server.wifiPort!, key, token: token);
    try {
      return await call(client);
    } finally {
      client.close();
    }
  }

  /// The failure of [call], or null when it went through.
  Future<Object?> failureOf(Future<Object?> Function() call) =>
      call().then<Object?>((_) => null, onError: (Object error) => error);

  group(
    'Given the compiled server with its Wi-Fi listener on a free port, your desktop app paired with it on the API\'s port, and a code your app asked for there,',
    () {
      late StartedServer server;
      late String token;
      late PairingQr qr;

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
        qr = await onApi(server, token, (client) => client.pairing.code());
        pinStreams(server.wifiPort!, qr.key!);
      });

      test(
        'when the listener\'s certificate is read, then the code gives the listener\'s port and that certificate\'s SHA-256.',
        () async {
          final served = await keyServedOn(server.wifiPort!);

          expect([qr.port, qr.key], [server.wifiPort, served]);
        },
      );

      test(
        'when the Wi-Fi listener binds its port, then it listens on 127.0.0.1 only.',
        () async {
          final listeners = await server.listeningAddresses();
          final wifi = listeners.where(
            (address) => address.endsWith(':${server.wifiPort}'),
          );

          expect(wifi, ['127.0.0.1:${server.wifiPort}']);
        },
      );

      test(
        'when a client pinning the code\'s key calls ruddr.identify on the listener with no token, then it answers as Ruddr.',
        () async {
          final name = await onWifi(
            server,
            qr.key!,
            null,
            (client) => client.ruddr.identify(),
          );

          expect(name, 'ruddr');
        },
      );

      test(
        'when a client pinning another key calls ruddr.identify on the listener, then the call fails at the handshake.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              '0' * 64,
              null,
              (client) => client.ruddr.identify(),
            ),
          );

          expect('$failure', contains('CERTIFICATE_VERIFY_FAILED'));
        },
      );

      test(
        'when a client with no token calls changes.list on both ports, then both refuse it as unauthenticated, every call taking a token (go-to-market/p1 A).',
        () async {
          final onApiPort = await failureOf(
            () => onApi(server, null, (client) => client.changes.list()),
          );
          final onListener = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              null,
              (client) => client.changes.list(),
            ),
          );

          expect(
            [onApiPort, onListener],
            [
              isA<ServerpodClientUnauthorized>(),
              isA<ServerpodClientUnauthorized>(),
            ],
          );
        },
      );

      test(
        'when a client with no token calls pairing.code on the listener, then it is refused as unauthenticated.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              null,
              (client) => client.pairing.code(),
            ),
          );

          expect(failure, isA<ServerpodClientUnauthorized>());
        },
      );

      test(
        'when a client with no token opens machine.watch on the listener, then it is refused as unauthenticated.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              null,
              (client) => client.machine.watch().first,
            ),
          );

          expect(failure, isA<ServerpodClientUnauthorized>());
        },
      );

      test(
        'when a client with no token opens pairing.watch on the listener as a desktop, then it is told the open claim is held.',
        () async {
          final state = await onWifi(
            server,
            qr.key!,
            null,
            (client) => client.pairing.watch(null).first,
          );

          expect(state.stand, PairingStand.held);
        },
      );

      test(
        'when a client with no token makes the open claim on the listener, then it is refused as never taken there.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              null,
              (client) => client.pairing.claim(DevicePlatform.android, null),
            ),
          );

          expect(failure, isA<ServerpodClientForbidden>());
        },
      );

      test(
        'when your app\'s token calls ruddr.savings on the listener, then it is refused as never taken there, as from loopback alone (SPEC §15).',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              token,
              (client) => client.ruddr.savings(7),
            ),
          );

          expect(failure, isA<ServerpodClientForbidden>());
        },
      );

      test(
        'when your app\'s token calls pairing.reset on the listener, then it is refused as never taken there, and your app stays paired.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              qr.key!,
              token,
              (client) => client.pairing.reset(),
            ),
          );
          final stand = await onApi(
            server,
            token,
            (client) => client.pairing.watch(null).first,
          );

          expect(
            [failure, stand.stand],
            [
              isA<ServerpodClientForbidden>(),
              PairingStand.paired,
            ],
          );
        },
      );

      group(
        'when a phone with no token claims on the listener with the code, and opens machine.watch there with the token it is given,',
        () {
          late MachineEvent first;

          setUpAll(() async {
            final phone = await onWifi(
              server,
              qr.key!,
              null,
              (client) => client.pairing.claim(DevicePlatform.android, qr.code),
            );
            first = await onWifi(
              server,
              qr.key!,
              phone,
              (client) => client.machine.watch().first,
            );
          });

          test('then the watch gives the machine as it reads now.', () {
            expect(first.kind, MachineEventKind.reading);
          });
        },
      );

      group(
        'when your desktop opens pairing.pairPhone on the API and an Android phone claims the displayed code on the Wi-Fi listener,',
        () {
          late PhonePairingEvent offered;
          late List<PhonePairingEvent> remaining;

          setUpAll(() async {
            await onApi(server, token, (client) async {
              final panel = StreamIterator(client.pairing.pairPhone());
              try {
                if (!await panel.moveNext()) {
                  throw StateError('The pairing panel closed without a code.');
                }
                offered = panel.current;
                await onWifi(
                  server,
                  qr.key!,
                  null,
                  (client) => client.pairing.claim(
                    DevicePlatform.android,
                    offered.code!.code,
                  ),
                );
                remaining = [];
                while (await panel.moveNext()) {
                  remaining.add(panel.current);
                }
              } finally {
                await panel.cancel();
              }
            });
          });

          test(
            'then the panel code carries the same connection details as the desktop QR.',
            () {
              expect(offered.kind, PhonePairingEventKind.code);
              expect(
                [offered.code!.port, offered.code!.key, offered.code!.name],
                [qr.port, qr.key, qr.name],
              );
            },
          );

          test('then the panel reports the Android pairing and ends.', () {
            expect(
              remaining.map((event) => (event.kind, event.platform)),
              [(PhonePairingEventKind.paired, DevicePlatform.android)],
            );
          });
        },
      );
    },
  );

  group(
    'Given the compiled server with its Wi-Fi listener on a free port, your desktop app paired with it, and the key a code your app asked for gives,',
    () {
      late StartedServer server;
      late String token;
      late String before;

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
        before = (await onApi(
          server,
          token,
          (client) => client.pairing.code(),
        )).key!;
      });

      group(
        'when the server restarts in its folder, and your app asks for a code again,',
        () {
          late String? after;
          late String served;

          setUpAll(() async {
            final restarted = await server.restarted();
            addTearDown(restarted.stop);
            await restarted.untilSaid(listens);
            after = (await onApi(
              restarted,
              token,
              (client) => client.pairing.code(),
            )).key;
            served = await keyServedOn(restarted.wifiPort!);
          });

          test('then the new code gives the same key.', () {
            expect(after, before);
          });

          test('then the listener serves the certificate of that key.', () {
            expect(served, before);
          });
        },
      );
    },
  );

  group(
    'Given the compiled server with its Wi-Fi listener on a free port, your desktop app paired with it, and a code your app asked for there,',
    () {
      late StartedServer server;
      late PairingQr qr;

      setUpAll(() async {
        server = await startWithWifi();
        qr = await onApi(
          server,
          await server.appToken,
          (client) => client.pairing.code(),
        );
      });

      group(
        'when a phone claims on the listener with five wrong codes, then with the code,',
        () {
          late Object? failure;

          setUpAll(() async {
            for (final wrong in [
              'AAA-AAA',
              'AAA-AAB',
              'AAA-AAC',
              'AAA-AAD',
              'AAA-AAE',
            ]) {
              await failureOf(
                () => onWifi(
                  server,
                  qr.key!,
                  null,
                  (client) =>
                      client.pairing.claim(DevicePlatform.android, wrong),
                ),
              );
            }
            failure = await failureOf(
              () => onWifi(
                server,
                qr.key!,
                null,
                (client) =>
                    client.pairing.claim(DevicePlatform.android, qr.code),
              ),
            );
          });

          test(
            'then the claim with the code is refused, as the code ended.',
            () {
              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  contains('that code pairs nothing'),
                ),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the compiled server with its Wi-Fi listener on a free port, and no app paired with it, its open claim free,',
    () {
      late StartedServer server;
      late String key;

      setUpAll(() async {
        server = await startWithWifi();
        key = await keyServedOn(server.wifiPort!);
        pinStreams(server.wifiPort!, key);
      });

      test(
        'when a client with no token opens pairing.watch on the API\'s port as a desktop, then it is told the open claim is open.',
        () async {
          final state = await onApi(
            server,
            null,
            (client) => client.pairing.watch(null).first,
          );

          expect(state.stand, PairingStand.open);
        },
      );

      test(
        'when a client with no token opens pairing.watch on the listener as a desktop, then it is told the open claim is held, as a call through the listener is never this machine\'s, though it comes from 127.0.0.1 (SPEC §15).',
        () async {
          final state = await onWifi(
            server,
            key,
            null,
            (client) => client.pairing.watch(null).first,
          );

          expect(state.stand, PairingStand.held);
        },
      );
    },
  );

  group(
    'Given the compiled server with its Wi-Fi listener on a free port, and your desktop app paired with it by the open claim on the API\'s port,',
    () {
      late StartedServer server;
      late String token;

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
      });

      group(
        'when you reset the pairing on the API\'s port, then your app makes the open claim there again,',
        () {
          late String reset;
          late String? claimed;

          setUpAll(() async {
            reset = await onApi(
              server,
              token,
              (client) => client.pairing.reset(),
            );
            claimed = await onApi(
              server,
              null,
              (client) => client.pairing.claim(DevicePlatform.windows, null),
            );
          });

          test('then the reset unpairs your app.', () {
            expect(reset, startsWith('reset · 1 paired app unpaired'));
          });

          test('then the open claim gives your app a new token.', () {
            expect(claimed, allOf(isNotNull, isNot(token)));
          });
        },
      );
    },
  );
}
