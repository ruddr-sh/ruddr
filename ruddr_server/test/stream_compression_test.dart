import 'dart:io';

import 'package:test/test.dart';

import 'pairing/support/wifi_clients.dart';
import 'server_start_test.dart' show StartedServer;
import 'support/proxy_stand_in.dart';

/// A device's streams go compressed (S526, S550; SPEC §5.3): the server
/// agrees to the app's permessage-deflate offer on the method streams'
/// socket, through the Wi-Fi listener and through Tailscale's proxy in
/// front of the API's port, as it did on relic_io 2.0's defaults, though
/// relic_io 2.1 compresses only an upgrade that asks for it. This machine's
/// own, the desktop's and the agents' command's, on the API's port, go as
/// they are (S622), as their calls' answers do (S616).
void main() {
  group(
    'Given the compiled server with its Wi-Fi listener on a free port, and tailscale serve in front of the API\'s port,',
    () {
      late StartedServer server;
      late ProxyStandIn tailnet;

      setUpAll(() async {
        server = await startWithWifi();
        tailnet = await ProxyStandIn.tailscaleServe(server.port);
        addTearDown(tailnet.close);
      });

      test(
        'when your app opens its method streams\' socket on the API\'s port, offering permessage-deflate, as dart:io\'s client does, '
        'then the server agrees to no extension (S622).',
        () async {
          final agreed = await extensionsAgreed(
            Uri.parse('http://127.0.0.1:${server.port}/v1/websocket'),
          );

          expect(agreed, isNull);
        },
      );

      test(
        'when the agent\'s command opens its method streams\' socket on the API\'s port, offering permessage-deflate, as dart:io\'s client does, '
        'then the server agrees to no extension (S622).',
        () async {
          final agreed = await extensionsAgreed(
            Uri.parse('http://localhost:${server.port}/v1/websocket'),
          );

          expect(agreed, isNull);
        },
      );

      test(
        'when the phone opens its method streams\' socket through tailscale serve, offering permessage-deflate, '
        'then the server agrees to it.',
        () async {
          final agreed = await extensionsAgreed(
            Uri.parse('http://127.0.0.1:${tailnet.port}/v1/websocket'),
          );

          expect(agreed, startsWith('permessage-deflate'));
        },
      );

      test(
        'when the phone opens its method streams\' socket through the Wi-Fi listener, offering permessage-deflate, '
        'then the server agrees to it.',
        () async {
          final wifi = server.wifiPort!;
          final way = await pinnedWay(wifi, await keyServedOn(wifi));

          final agreed = await extensionsAgreed(
            Uri.parse('http://127.0.0.1:$way/v1/websocket'),
          );

          expect(agreed, startsWith('permessage-deflate'));
        },
      );
    },
  );
}

/// The extensions the server agreed to as [socket], a method streams'
/// socket, opened with a WebSocket handshake offering permessage-deflate,
/// as dart:io's client offers it: its answer's `Sec-WebSocket-Extensions`,
/// none for none; a failure for an answer that isn't 101.
Future<String?> extensionsAgreed(Uri socket) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(socket);
    request.headers
      ..set(HttpHeaders.connectionHeader, 'Upgrade')
      ..set(HttpHeaders.upgradeHeader, 'websocket')
      ..set('Sec-WebSocket-Version', '13')
      ..set('Sec-WebSocket-Key', 'c3RyZWFtcy1jb21wcmVzcw==')
      ..set(
        'Sec-WebSocket-Extensions',
        'permessage-deflate; client_max_window_bits',
      );
    final response = await request.close();
    if (response.statusCode != HttpStatus.switchingProtocols) {
      throw StateError('$socket answered ${response.statusCode}');
    }
    final agreed = response.headers.value('Sec-WebSocket-Extensions');
    (await response.detachSocket()).destroy();
    return agreed;
  } finally {
    client.close(force: true);
  }
}
