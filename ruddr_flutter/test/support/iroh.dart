import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iroh_flutter/iroh_flutter.dart';
import 'package:ruddr_client/anywhere.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';

// Anywhere's pieces as the phone's tests run them (A332), each the server's
// tests' own, which the app's tests can't import, mechanics only: iroh's
// library and iroh-relay as this machine built them, a relay's gate, a
// stand-in of ruddr.sh, and an endpoint in the server's place. A test never
// builds iroh's library or the relay: one missing fails, saying how to.
// The relay's pieces are copies of `ruddr_server/test/pairing/support/
// iroh_relays.dart`: no package both suites reach holds test code, and a
// new one would be a new path in the repository's layout, which
// go-to-market/p2 settles (A332's review).

/// iroh's library, as `ruddr_server/tool/build_iroh.sh` built it from the
/// source the server's lock pins (S479), which the app's own iroh_flutter
/// pins too.
String irohLibrary() => _library;

final String _library = () {
  final asked = Process.runSync('../ruddr_server/tool/build_iroh.sh', [
    '--path',
  ]);
  if (asked.exitCode != 0) throw StateError('${asked.stderr}');
  final path = (asked.stdout as String).trim();
  if (!File(path).existsSync()) {
    throw StateError(
      'No iroh library at $path: build it once with '
      'ruddr_server/tool/build_iroh.sh.',
    );
  }
  return path;
}();

/// Loads [irohLibrary], as the phone's app loads the one its build
/// carries.
Future<void> loadIroh() => Iroh.init(libraryPath: irohLibrary());

/// iroh-relay 1.6.0, the relay Anywhere's are (anywhere/p2 A), as this
/// machine built it once (S479):
/// `cargo install iroh-relay@1.6.0 --features server --locked --root ~/.cache/iroh-relay/v1.6.0`.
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

/// Waits for [met] to hold, looking again every few milliseconds, for a
/// minute at most; then fails, saying it waited for [what].
Future<void> until(
  FutureOr<bool> Function() met, {
  required String what,
}) async {
  final deadline = DateTime.now().add(const Duration(minutes: 1));
  while (!await met()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Waited a minute for $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// The gate a relay asks about each endpoint that connects, through its
/// `access.http` (anywhere.md, What ruddr.sh does), as ruddr.sh answers
/// it: `true` to admit, anything else to deny, by each one's EndpointId as
/// [admits] says when it's asked; each ask counted ([asksAbout]).
final class RelayGate {
  RelayGate._(this._server, this._admits);

  final HttpServer _server;
  final bool Function(String endpointId) _admits;
  final _asked = <String>[];

  /// How many times it was asked about [endpointId] until now.
  int asksAbout(String endpointId) =>
      _asked.where((id) => id == endpointId).length;

  /// The address the relay posts its asks to.
  String get url => 'http://127.0.0.1:${_server.port}/relay/access';

  /// One on a free port of 127.0.0.1, stopped as the test ends.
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
      await relay.exitCode;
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

/// A network's way to 127.0.0.1's UDP port [to], on a port of its own,
/// that passes nothing either way until it's [open]ed, then every packet:
/// a phone's direct path that takes its time. It ends as the test ends.
final class SlowPath {
  SlowPath._(this._phones, this._server, this.to);

  final RawDatagramSocket _phones;
  final RawDatagramSocket _server;

  /// The port its packets go on to.
  final int to;

  int? _phone;
  var _open = false;

  /// Its own port, on 127.0.0.1.
  int get port => _phones.port;

  /// Passes every packet from now on.
  void open() => _open = true;

  static Future<SlowPath> bind({required int to}) async {
    final loopback = InternetAddress.loopbackIPv4;
    final path = SlowPath._(
      await RawDatagramSocket.bind(loopback, 0),
      await RawDatagramSocket.bind(loopback, 0),
      to,
    );
    path._phones.listen((_) {
      final packet = path._phones.receive();
      if (packet == null) return;
      path._phone = packet.port;
      if (path._open) path._server.send(packet.data, loopback, to);
    });
    path._server.listen((_) {
      final packet = path._server.receive();
      if (packet == null) return;
      path._phones.send(packet.data, loopback, path._phone!);
    });
    addTearDown(path._phones.close);
    addTearDown(path._server.close);
    return path;
  }
}

/// ruddr.sh as the phone asks it of Anywhere (C34, C35), on a free port
/// of 127.0.0.1: each server's home relay [homeRelays] names, by its key
/// in hex; and a pairing's admission, which [admits] answers and which
/// [onAdmit] hears, each asked told in [admissions]. Each call it takes is
/// told in [calls], as `endpoint.method`. Stopped as the test ends.
final class StandInRuddrSh {
  StandInRuddrSh._(this._server);

  final HttpServer _server;

  /// Each server's home relay, by its EndpointId in hex.
  final homeRelays = <String, String>{};

  /// Whether it admits a phone by a ticket.
  var admits = true;

  /// Hears each admission it gives, the phone's EndpointId in hex.
  void Function(String phone)? onAdmit;

  /// Each call it took, in order.
  final calls = <String>[];

  /// Each admission asked, in order.
  final admissions = <({String server, String ticket, String phone})>[];

  /// Its address, as the phone names ruddr.sh by.
  String get address => 'http://127.0.0.1:${_server.port}/';

  static Future<StandInRuddrSh> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final cloudStandIn = StandInRuddrSh._(server);
    server.listen(cloudStandIn._answer);
    addTearDown(() => server.close(force: true));
    return cloudStandIn;
  }

  Future<void> _answer(HttpRequest request) async {
    final call = request.uri.path.substring(1).replaceAll('/', '.');
    final arguments =
        jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>;
    calls.add(call);
    final Object? answer;
    switch (call) {
      case 'anywhere.homeRelay':
        answer = homeRelays[arguments['server']];
      case 'anywhere.admitPairing':
        final asked = (
          server: arguments['server'] as String,
          ticket: arguments['ticket'] as String,
          phone: arguments['phone'] as String,
        );
        admissions.add(asked);
        if (admits) onAdmit?.call(asked.phone);
        answer = admits;
      default:
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
    }
    request.response
      ..headers.contentType = ContentType.json
      ..write(cloud.SerializationManager.encode(answer));
    await request.response.close();
  }
}

/// Anywhere's endpoint in the test's own process, in the server's place
/// (S479's, mechanics only): on a key of its own, taking every phone that
/// dials it, each stream passed on, unread, to 127.0.0.1's [behind], as the
/// server passes it to its Wi-Fi listener ([quicStreamSide]); dialing
/// [relays]. Each connection it took is counted ([taken]), and each that
/// stands still ([standing]). One that admits no phone closes each as
/// [closes] says. It closes as the test ends.
final class EndpointBehind {
  EndpointBehind._(this._endpoint, this.behind, this.closes);

  final Endpoint _endpoint;

  /// How it closes each connection at once, as a server closes one it
  /// doesn't admit; none for one that takes them all.
  final ({int errorCode, String reason})? closes;

  /// The port on 127.0.0.1 its streams go to.
  final int behind;

  final _connections = <Connection>[];

  /// How many connections it took until now.
  int get taken => _connections.length;

  var _ended = 0;
  final _ends = StreamController<void>.broadcast();

  /// How many of the connections it took stand now, not closed.
  int get standing => taken - _ended;

  /// Until [count] of its connections at most stand.
  Future<void> untilStanding(int count) async {
    if (standing <= count) return;
    await _ends.stream.firstWhere((_) => standing <= count);
  }

  /// The direct addresses iroh gives it, as a phone's paths to it name
  /// them.
  List<String> get directs => _endpoint.addr.ipAddrs;

  /// Its EndpointId, as its QR names it.
  String get id => endpointIdOf(_endpoint.id.asBytes());

  /// Where a phone reaches it directly: 127.0.0.1, at its IPv4 socket's
  /// port.
  AnywhereAt get direct => (
    relays: const [],
    directs: [
      for (final socket in _endpoint.boundSockets)
        if (socket.startsWith('0.0.0.0:'))
          '127.0.0.1:${socket.split(':').last}',
    ],
  );

  /// Its home relay, once it connected to one of its relays.
  Future<void> untilAtItsRelay() async {
    await for (final address in _endpoint.watchAddr()) {
      if (address.relayUrls.isNotEmpty) return;
    }
  }

  static Future<EndpointBehind> bind({
    required int behind,
    List<String> relays = const [],
    ({int errorCode, String reason})? closes,
  }) async {
    await loadIroh();
    final endpoint = await Endpoint.bindWithAddressLookup(
      resolve: (_) => null,
      alpns: [utf8.encode(anywhereAlpn)],
      relayMode: RelayMode.custom(RelayMap.fromUrls(relays)),
    );
    final bound = EndpointBehind._(endpoint, behind, closes);
    addTearDown(endpoint.close);
    unawaited(bound._accept());
    return bound;
  }

  /// Closes each connection it took, as a server that goes away a moment
  /// does: a phone dials again.
  void closeConnections() {
    for (final connection in _connections) {
      connection.close(reason: utf8.encode('gone a moment'));
    }
  }

  Future<void> _accept() async {
    while (true) {
      final Connection? connection;
      try {
        connection = await _endpoint.accept();
      } on IrohException {
        if (_endpoint.isClosed) return;
        continue;
      }
      if (connection == null) return;
      _connections.add(connection);
      unawaited(
        connection
            .closed()
            .then<void>((_) {}, onError: (Object _) {})
            .whenComplete(() {
              _ended++;
              _ends.add(null);
            }),
      );
      if (closes case (:final errorCode, :final reason)) {
        connection.close(errorCode: errorCode, reason: utf8.encode(reason));
        continue;
      }
      unawaited(_passOn(connection));
    }
  }

  Future<void> _passOn(Connection connection) async {
    while (true) {
      final SendStream send;
      final RecvStream received;
      try {
        (send, received) = await connection.acceptBi();
      } on IrohException {
        return;
      }
      unawaited(() async {
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          behind,
        );
        await passBetween(quicStreamSide(send, received), socketSide(socket));
      }());
    }
  }
}

/// Anywhere's way through iroh as the phone's app makes it ([IrohAnywhere]),
/// on [irohLibrary], keeping what it reached in [keep], asking ruddr.sh at
/// [ruddrSh] ([StandInRuddrSh.address]), dialing [relays], each dial
/// waiting [dialWithin] at most, the time [now]'s, the machine's unless
/// given.
IrohAnywhere irohAnywhere({
  required TokenKeep keep,
  required String ruddrSh,
  List<String> relays = const [],
  Duration dialWithin = IrohAnywhere.dialsWithin,
  DateTime Function()? now,
}) => IrohAnywhere(
  keep: keep,
  cloud: RuddrSh(ruddrSh),
  relays: relays,
  init: loadIroh,
  dialWithin: dialWithin,
  now: now,
);

/// [irohAnywhere], as a phone in an isolate of its own makes it with the
/// keychain it keeps there (`withPhoneWays`).
AnywhereWay Function(TokenKeep keep) throughIroh({
  required String ruddrSh,
  List<String> relays = const [],
  Duration dialWithin = IrohAnywhere.dialsWithin,
}) =>
    (keep) => irohAnywhere(
      keep: keep,
      ruddrSh: ruddrSh,
      relays: relays,
      dialWithin: dialWithin,
    );
