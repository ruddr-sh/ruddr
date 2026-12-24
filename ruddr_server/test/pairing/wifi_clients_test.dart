import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// The tests' own client of the Wi-Fi listener ([wifiClient]) takes the one
/// key it's given, whatever stream its isolate opened before it: a batch
/// runs several test files in one isolate, whose websockets `dart:io` makes
/// one client for, at the first (L569).
void main() {
  group(
    'Given the compiled server with its Wi-Fi listener on a free port, and a plain stream this isolate opened on the API\'s port before any on the listener,',
    () {
      late StartedServer server;
      late String key;

      setUpAll(() async {
        server = await startWithWifi();
        key = await keyServedOn(server.wifiPort!);
        await onApi(
          server,
          null,
          (client) => client.pairing.watch(null).first,
        );
      });

      test(
        'when a client pinned to the listener\'s key opens pairing.watch there, '
        'then it\'s told how the pairing stands.',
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

      test(
        'when a client pinned to another key opens pairing.watch there, '
        'then its stream doesn\'t connect.',
        () async {
          final failure = await failureOf(
            () => onWifi(
              server,
              '0' * key.length,
              null,
              (client) => client.pairing.watch(null).first,
            ),
          );

          expect(failure, isA<WebSocketConnectException>());
        },
      );
    },
  );
}
