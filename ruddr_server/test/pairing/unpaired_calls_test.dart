@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_server/src/own_server.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// A call on the Wi-Fi listener with no paired app's token carries little
/// (S960; SPEC §15): the compiled server over real HTTP, asked as anybody on
/// your network may ask it.
void main() {
  group(
    'Given the server with its Wi-Fi listener, and your desktop app paired with it,',
    () {
      late StartedServer server;
      late String token;

      /// The Wi-Fi listener's port, past its TLS.
      late int wifi;

      /// What the door answers a call that needs a paired app for its size, where
      /// one that reached its endpoint would be refused in the endpoint's words.
      const needsPairing = (
        HttpStatus.unauthorized,
        'A paired app\'s token is needed for so much.',
      );

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
        final qr = await shownQr(server, token);
        wifi = await pinnedWay(server.wifiPort!, qr.key!);
      });

      test(
        'when somebody with no token sends a call of 20 MB on your Wi-Fi, '
        'then it is refused for its size, which needs a paired app.',
        () async {
          expect(await _sent(wifi, bytes: 20 << 20), needsPairing);
        },
      );

      test(
        'when somebody with a token no app is paired with sends a call of 20 MB on your Wi-Fi, '
        'then it is refused for its size, which needs a paired app.',
        () async {
          expect(
            await _sent(wifi, bytes: 20 << 20, token: 'no-app-holds-this'),
            needsPairing,
          );
        },
      );

      test(
        'when somebody with no token sends more on your Wi-Fi than a call may carry, not saying how much, '
        'then it is refused as too large.',
        () async {
          expect(
            await _identified(wifi, filling: OwnServer.mostUnpaired),
            HttpStatus.requestEntityTooLarge,
          );
        },
      );

      test(
        'when your app sends as much with its token on your Wi-Fi, '
        'then it is answered.',
        () async {
          expect(
            await _identified(
              wifi,
              filling: OwnServer.mostUnpaired,
              token: token,
            ),
            HttpStatus.ok,
          );
        },
      );
    },
  );
}

/// What 127.0.0.1's [port] answers a call of [bytes], all of them sent, with
/// [token] where it's given: its status and its words.
Future<(int, String)> _sent(
  int port, {
  required int bytes,
  String? token,
}) async {
  final client = HttpClient();
  try {
    final request = await client.post('127.0.0.1', port, '/ruddr');
    request.contentLength = bytes;
    if (await PairedKey(token).authHeaderValue case final value?) {
      request.headers.set(HttpHeaders.authorizationHeader, value);
    }
    request.add(Uint8List(bytes));
    final response = await untilDone(request.close(), 'the call answered');
    return (response.statusCode, await utf8.decodeStream(response));
  } finally {
    client.close(force: true);
  }
}

/// The status 127.0.0.1's [port] answers `ruddr.identify` with, sent in parts
/// with [filling] bytes more than it takes, and [token] where it's given.
Future<int> _identified(
  int port, {
  required int filling,
  String? token,
}) async {
  final client = HttpClient();
  try {
    final request = await client.post('127.0.0.1', port, '/ruddr');
    if (await PairedKey(token).authHeaderValue case final value?) {
      request.headers.set(HttpHeaders.authorizationHeader, value);
    }
    request.write(jsonEncode({'method': 'identify', 'filling': '0' * filling}));
    final response = await untilDone(request.close(), 'the call answered');
    return response.statusCode;
  } finally {
    client.close(force: true);
  }
}
