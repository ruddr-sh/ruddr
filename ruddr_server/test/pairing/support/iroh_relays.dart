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
/// it: `true` to admit, anything else to deny. This one answers as its
/// test says, the same for every endpoint ([start]) or by each one's
/// EndpointId ([admitting]), and counts its asks about each
/// ([asksAbout]).
final class RelayGate {
  RelayGate._(this._server, this._admits);

  final HttpServer _server;

  /// Whether it admits the endpoint an ask names, by its EndpointId.
  final bool Function(String endpointId) _admits;

  /// The EndpointId each ask named, as [endpointIdOf] writes one.
  final _asked = <String>[];

  /// How many times it was asked about [endpointId] until now.
  int asksAbout(String endpointId) =>
      _asked.where((id) => id == endpointId).length;

  /// The address the relay posts its asks to.
  String get url => 'http://127.0.0.1:${_server.port}/relay/access';

  /// One on a free port of 127.0.0.1 that answers [admits] for every
  /// endpoint, stopped as the test ends.
  static Future<RelayGate> start({required bool admits}) =>
      admitting((_) => admits);

  /// One on a free port of 127.0.0.1 that admits each endpoint whose
  /// EndpointId [admits] takes as it's asked, as ruddr.sh admits the keys
  /// it holds then, stopped as the test ends.
  static Future<RelayGate> admitting(
    bool Function(String endpointId) admits,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gate = RelayGate._(server, admits);
    server.listen((request) async {
      final hex = request.headers.value('X-Iroh-Endpoint-Id');
      // The relay names it in lowercase hex.
      final id = hex == null
          ? null
          : endpointIdOf([
              for (var at = 0; at < hex.length; at += 2)
                int.parse(hex.substring(at, at + 2), radix: 16),
            ]);
      if (id != null) gate._asked.add(id);
      await request.drain<void>();
      request.response.write(id != null && gate._admits(id) ? 'true' : 'false');
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));
    return gate;
  }
}

/// iroh-relay in its development mode, plain http on a free port of
/// 127.0.0.1, with no QUIC address discovery, asking [gate] about each
/// endpoint that connects; started once it serves, and stopped by its pid
/// as the test ends, or as its test [stop]s it, then started [again] on
/// the same port.
final class LocalRelay {
  LocalRelay._(this.url, this._config, this._port, this._process);

  /// Its address, as an endpoint's relays name it.
  final String url;

  final String _config;
  final int _port;
  Process _process;

  /// Stops it, as a relay that goes down, once it ended.
  Future<void> stop() async {
    _process.kill();
    await untilDone(_process.exitCode, 'the relay to stop');
  }

  /// Starts it again once it stopped, on the same port with the same
  /// gate, as a relay that's back up, once it serves.
  Future<void> again() async {
    _process = await _serve(_config, _port);
  }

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
    return LocalRelay._(
      url,
      config.path,
      port,
      await _serve(config.path, port),
    );
  }

  /// iroh-relay on [config], serving on [port], stopped as the test ends.
  static Future<Process> _serve(String config, int port) async {
    final relay = await Process.start(
      irohRelay(),
      ['--dev', '-c', config],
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
    return relay;
  }
}
