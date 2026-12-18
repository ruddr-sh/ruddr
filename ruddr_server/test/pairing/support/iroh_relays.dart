import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/endpoint_id.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';

/// iroh-relay 1.6.0, the relay Anywhere's are (anywhere/p2 A), as this
/// machine built it once (S479):
/// `cargo install iroh-relay@1.6.0 --features server --locked --root ~/.cache/iroh-relay/v1.6.0`.
/// A test never builds it: one missing fails, saying how to build it.
String irohRelay() {
  final path =
      '${Platform.environment['HOME']}/.cache/iroh-relay/v1.6.0/bin/iroh-relay';
  if (!File(path).existsSync()) {
    throw StateError(
      'No iroh-relay at $path: build it once with `cargo install '
      'iroh-relay@1.6.0 --features server --locked --root '
      '~/.cache/iroh-relay/v1.6.0`.',
    );
  }
  return path;
}

/// The gate a relay asks about each endpoint that connects, through its
/// `access.http` (anywhere.md, What ruddr.sh does), as ruddr.sh answers
/// it: `true` to admit, anything else to deny. This one answers [admits]
/// for every endpoint, and counts its asks about each ([asksAbout]).
final class RelayGate {
  RelayGate._(this._server, this.admits);

  final HttpServer _server;

  /// What it answers every endpoint: admitted or not.
  final bool admits;

  /// The EndpointId each ask named, as [endpointIdOf] writes one.
  final _asked = <String>[];

  /// How many times it was asked about [endpointId] until now.
  int asksAbout(String endpointId) =>
      _asked.where((id) => id == endpointId).length;

  /// The address the relay posts its asks to.
  String get url => 'http://127.0.0.1:${_server.port}/relay/access';

  /// One on a free port of 127.0.0.1, stopped as the test ends.
  static Future<RelayGate> start({required bool admits}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gate = RelayGate._(server, admits);
    server.listen((request) async {
      final id = request.headers.value('X-Iroh-Endpoint-Id');
      // The relay names it in lowercase hex.
      if (id != null) {
        gate._asked.add(
          endpointIdOf([
            for (var at = 0; at < id.length; at += 2)
              int.parse(id.substring(at, at + 2), radix: 16),
          ]),
        );
      }
      await request.drain<void>();
      request.response.write(admits ? 'true' : 'false');
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));
    return gate;
  }
}

/// iroh-relay in its development mode, plain http on a free port of
/// 127.0.0.1, with no QUIC address discovery, asking [gate] about each
/// endpoint that connects; started once it serves, and stopped by its pid
/// as the test ends.
final class LocalRelay {
  LocalRelay._(this.url);

  /// Its address, as an endpoint's relays name it.
  final String url;

  static Future<LocalRelay> start(RelayGate gate) async {
    final folder = await Directory.systemTemp.createTemp('iroh-relay.');
    addTearDown(() => folder.delete(recursive: true));
    final free = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = free.port;
    await free.close();
    final url = 'http://127.0.0.1:$port/';
    final config = File('${folder.path}/relay.toml');
    await config.writeAsString('''
http_bind_addr = "127.0.0.1:$port"
enable_quic_addr_discovery = false
enable_metrics = false
relay_urls = ["$url"]

[access.http]
url = "${gate.url}"
''');
    final relay = await Process.start(
      irohRelay(),
      ['--dev', '-c', config.path],
      environment: {
        'IROH_RELAY_HTTP_BEARER_TOKEN': 'the-relays-test-token',
        'RUST_LOG': 'iroh_relay=info',
        'NO_COLOR': '1',
      },
      includeParentEnvironment: false,
    );
    addTearDown(() async {
      relay.kill();
      await untilDone(relay.exitCode, 'the relay to stop');
    });
    final said = StringBuffer();
    relay.stdout.transform(utf8.decoder).listen(said.write);
    relay.stderr.transform(utf8.decoder).listen(said.write);
    await until(
      () => '$said'.contains('relay: serving on 127.0.0.1:$port'),
      what: 'the relay to serve',
    );
    return LocalRelay._(url);
  }
}
