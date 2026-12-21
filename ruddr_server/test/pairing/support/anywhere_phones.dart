import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:iroh_quic/iroh_quic.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_pass/ruddr_pass.dart';
import 'package:ruddr_server/src/account/cloud_account.dart';
import 'package:ruddr_server/src/account/machine_id.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show RuddrAccount;
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:ruddr_server/src/pairing/endpoint_key.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../server_start_test.dart' show StartedServer;
import '../../support/iroh_library.dart';
import '../../support/scratch_files.dart' show newScratch;

/// The key the tests sign their machines' passes with, which
/// [anywhereEnvironment] names to a development run (S479;
/// CloudAccount.passKeysVariable).
final testPassKey = PassSigningKey.generate(id: 'the-anywhere-tests-key');

/// What a machine signed in keeps in its data folder (S418;
/// CloudAccount), as [StartedServer.start]'s files: a credential and an
/// account no cloud knows, and a pass [testPassKey] signed for this
/// machine, holding Anywhere for 14 days from now; its renewal far off, so
/// the server starts signed in with it and asks the cloud for its plan
/// alone, which the address [anywhereEnvironment] names fails.
Future<Map<String, String>> signedInWithAnywhere() async {
  const account = '00000000-0000-4000-8000-000000000001';
  // As the test's server reads it, which finds no drive of Windows'
  // (S547; serverEnvironment): Linux's own id, in WSL too.
  final machine = await MachineId(
    os: MachineOs.linux,
    vm: ThisMachine.vmOf(MachineOs.linux),
    windowsDrive: () async => null,
  ).read();
  final now = DateTime.now().toUtc();
  return {
    'account/account.json': jsonEncode({
      'credential': 'a-test-credential',
      'account': account,
      'pass': testPassKey.sign(
        account: account,
        machine: machine!,
        plan: Plan.anywhere,
        issuedAt: now,
        endsAt: now.add(const Duration(days: 14)),
      ),
      'renewAt': '2099-01-01T00:00:00.000Z',
    }),
  };
}

/// The environment of a compiled server that runs Anywhere's endpoint
/// (S479), mechanics only: its Wi-Fi listener on a free port, iroh's
/// library as this machine built it, [testPassKey] among the pass keys it
/// checks, Ruddr's cloud at a port of 127.0.0.1 that nothing listens on,
/// and no Codex, which it would run for its models, writing its journal in
/// the scratch home.
Future<Map<String, String>> anywhereEnvironment() async {
  final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = closed.port;
  await closed.close();
  final noCodex = await Directory.systemTemp.createTemp('no-codex.');
  addTearDown(() => noCodex.delete(recursive: true));
  return {
    'RUDDR_WIFI_PORT': '0',
    AnywhereEndpoint.libraryVariable: irohLibrary(),
    CloudAccount.passKeysVariable: jsonEncode({
      testPassKey.id: testPassKey.publicKey,
    }),
    'RUDDR_CLOUD': 'http://127.0.0.1:$port/',
    'RUDDR_CODEX': '${noCodex.path}/codex',
  };
}

/// Where [server]'s Anywhere endpoint said a phone reaches it directly,
/// once it said so ([anywhereSaid]).
Future<EndpointAddr> anywhereAt(StartedServer server) async {
  await server.untilSaid('anywhere: $anywhereBound');
  return anywhereSaid(server.output);
}

/// Where the last bind [said], an endpoint's log, says a phone reaches it
/// directly: its EndpointId, at 127.0.0.1 on its IPv4 socket's port.
Future<EndpointAddr> anywhereSaid(String said) async {
  await Iroh.init(libraryPath: irohLibrary());
  final bound = RegExp(
    r'through Anywhere as ([\w-]+), directly at 0\.0\.0\.0:(\d+)',
  ).allMatches(said).last;
  return EndpointAddr(
    PublicKey.fromBytes(base64Url.decode(base64Url.normalize(bound[1]!))),
    ipAddrs: ['127.0.0.1:${bound[2]}'],
  );
}

/// [at]'s EndpointId, as a pairing's QR and a claim's answer write it.
String endpointIdAt(EndpointAddr at) => endpointIdOf(at.id.asBytes());

/// The line each bind of Anywhere's endpoint says.
const anywhereBound = 'your phones reach this server through Anywhere as';

/// Anywhere's endpoint in the test's own process (S479), on a key of its
/// own and this machine's iroh library: following [account], passing each
/// stream on to [wifiPort], admitting whom [admits] says and dialing
/// [relays]; each line it logs in [said]. It closes as the test ends.
Future<AnywhereEndpoint> endpointFollowing(
  Stream<RuddrAccount> account, {
  required int wifiPort,
  required Future<bool> Function(String endpointId) admits,
  required List<String> relays,
  required StringBuffer said,
}) async {
  final key = await EndpointKey.inFolder(await newScratch('anywhere-key'));
  final endpoint = AnywhereEndpoint(
    key: key!,
    wifiPort: wifiPort,
    admits: admits,
    library: irohLibrary(),
    relays: relays,
    log: said.writeln,
  )..follow(account);
  addTearDown(endpoint.close);
  return endpoint;
}

/// A listener on a free port of 127.0.0.1 in the Wi-Fi listener's place,
/// which sends back what each connection sends it, stopped as the test
/// ends.
final class EchoListener {
  EchoListener._(this._server);

  final ServerSocket _server;
  var _taken = 0;

  int get port => _server.port;

  static Future<EchoListener> start() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final listener = EchoListener._(server);
    server.listen((socket) {
      listener._taken++;
      socket.listen(
        socket.add,
        onDone: socket.close,
        // One whose other side broke off is gone.
        onError: (Object _) => socket.destroy(),
      );
    });
    addTearDown(server.close);
    return listener;
  }

  /// How many connections it took until now: it takes them in their order,
  /// so once one made here is echoed, every one made before it is counted.
  Future<int> taken() async {
    await echoOf(port);
    return --_taken;
  }
}

/// `ping`, as the [EchoListener] that [port] of 127.0.0.1 leads to sends it
/// back; fails when anything else comes, as through a connection that
/// wasn't admitted.
Future<String> echoOf(int port) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  socket.write('ping');
  await socket.flush();
  await socket.close();
  final echo = utf8.decode(
    await untilDone(
      socket.fold<List<int>>([], (all, bytes) => all..addAll(bytes)),
      'the echo',
    ),
  );
  return echo == 'ping' ? echo : throw StateError('not echoed: "$echo"');
}

/// A phone's Anywhere endpoint (S479): a key of its own, bound as the
/// server's is, with an address lookup that finds no one, so it dials the
/// server directly at the address it's given, and with no relays but those
/// it's made with, which it dials at once. It closes as the test ends.
final class AnywherePhone {
  AnywherePhone._(this._endpoint);

  final Endpoint _endpoint;

  static Future<AnywherePhone> make({List<String> relays = const []}) async {
    await Iroh.init(libraryPath: irohLibrary());
    final endpoint = await Endpoint.bindWithAddressLookup(
      resolve: (_) => null,
      relayMode: RelayMode.custom(RelayMap.fromUrls(relays)),
    );
    addTearDown(
      () => untilDone(endpoint.close(), 'a phone\'s endpoint to close'),
    );
    return AnywherePhone._(endpoint);
  }

  /// Its EndpointId, as its claim names it.
  String get endpointId => endpointIdOf(_endpoint.id.asBytes());

  /// Its connection to the server at [at], through which a test's
  /// clients call ([PhoneConnection.port]).
  Future<PhoneConnection> dial(EndpointAddr at) async {
    final connection = await untilDone(
      _endpoint.connect(at, utf8.encode(AnywhereEndpoint.alpn)),
      'the phone to connect through Anywhere',
    );
    final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(listener.close);
    listener.listen((socket) async {
      final SendStream send;
      final RecvStream received;
      try {
        (send, received) = await connection.openBi();
      } on IrohException {
        socket.destroy();
        return;
      }
      await passBetween(
        socketSide(socket),
        AnywhereEndpoint.streamSide(send, received),
      );
    });
    return PhoneConnection._(connection, listener.port);
  }
}

/// A phone's connection to the server through Anywhere, and the port on
/// 127.0.0.1 each of whose TCP connections it passes on, unread, through a
/// stream of its own on that connection: a client of the Wi-Fi listener
/// calls through it as through the listener itself, pinning the same key.
final class PhoneConnection {
  PhoneConnection._(this._connection, this.port);

  final Connection _connection;

  /// The port a test's clients call through.
  final int port;

  /// Opens a stream and writes [words] to it: done once they're on their
  /// way, whether the server takes the stream or not.
  Future<void> writes(String words) async {
    final (send, _) = await _connection.openBi();
    await send.writeAll(utf8.encode(words));
  }

  /// Why the connection closed, once it has.
  Future<String> get closed => _connection.closed();
}
