import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/io_client.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:test/test.dart';

import '../../../../ruddr_client/test/support/free_ports.dart';
import '../../hc/support/waits.dart' show hangAfter;
import '../../server_start_test.dart' show StartedServer;

/// The SHA-256 of [certificate], its DER bytes, in hex: the key a phone
/// pins the Wi-Fi listener by (S448).
String keyOf(X509Certificate certificate) =>
    '${sha256.convert(certificate.der)}';

/// What Linux tells of its kernel in `/proc/version`: WSL's, which is
/// Microsoft's, and a Linux PC's.
const wslKernel = 'Linux version 6.6.87.2-microsoft-standard-WSL2 #1 SMP';
const linuxKernel = 'Linux version 6.14.0-37-generic #37-Ubuntu SMP';

/// The compiled server in WSL, whatever this machine is, with its Wi-Fi
/// listener on a free port, once it listens there, stopped as the test ends:
/// on another system where [os] and its [kernel] name it, none for a Mac,
/// with [environment] besides, such as the hc core it reaches; by [entrypoint],
/// one that starts it on such a system.
Future<StartedServer> startWithWifi({
  MachineOs os = MachineOs.linux,
  String? kernel = wslKernel,
  Map<String, String> environment = const {},
  Set<String> agents = const {},
  String entrypoint = 'test/fixtures/on_a_system.dart',
}) async {
  // Named, as it listens there on 127.0.0.1 first, and on your network only
  // as a phone pairs: between the two, a port of the system's own range
  // could be taken there by a connection of any program's.
  final [wifiPort] = await freePorts(1);
  final server = await StartedServer.start(
    entrypoint: entrypoint,
    listeners: 2,
    environment: {
      ...environment,
      'RUDDR_WIFI_PORT': '$wifiPort',
      'TEST_OS': os.name,
    },
    agents: agents,
    files: {'system/proc/version': ?kernel},
  );
  addTearDown(server.stop);
  await server.untilSaid(wifiListens);
  return server;
}

/// What a server says once its Wi-Fi listener listens.
const wifiListens = 'wifi: a phone on your Wi-Fi reaches this server through';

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

/// [call] through [server]'s Wi-Fi listener at the machine's address [at],
/// pinned to [key], with [token], a paired app's, or none, from the
/// machine's address [from], when it's named.
Future<T> onWifi<T>(
  StartedServer server,
  String key,
  String? token,
  Future<T> Function(Client client) call, {
  String at = '127.0.0.1',
  String? from,
}) async {
  final client = await wifiClient(
    server.wifiPort!,
    key,
    token: token,
    at: at,
    from: from,
  );
  try {
    return await call(client);
  } finally {
    client.close();
  }
}

/// Pair a phone's panel on your desktop, open on a server's API until it's
/// closed ([close]), or the test ends.
final class PairPanel {
  PairPanel._(this._client)
    : _events = StreamIterator(_client.pairing.pairPhone());

  final Client _client;
  final StreamIterator<PhonePairingEvent> _events;
  var _open = true;

  /// Opens it on [server] with [token], your desktop app's.
  static PairPanel open(StartedServer server, String token) {
    final panel = PairPanel._(
      Client('http://127.0.0.1:${server.port}/')
        ..authKeyProvider = PairedKey(token),
    );
    addTearDown(panel.close);
    return panel;
  }

  /// What it hears next, once it comes: a code, or the phone that paired.
  Future<PhonePairingEvent> next() async => await _events.moveNext()
      ? _events.current
      : throw StateError('The panel ended.');

  /// The next code's QR, once it comes.
  Future<PairingQr> nextCode() async => (await next()).code!;

  /// Closes it, as Esc or Cancel does.
  Future<void> close() async {
    if (!_open) return;
    _open = false;
    await _events.cancel();
    _client.close();
  }
}

/// The QR of the code your desktop app, with [token], shows on [server], its
/// panel held open until the test ends, or its phone paired: the code pairs
/// until then.
Future<PairingQr> shownQr(StartedServer server, String token) =>
    PairPanel.open(server, token).nextCode();

/// What the QR your desktop app, with [token], shows on [server] carries, its
/// panel closed again: its code pairs nothing.
Future<PairingQr> qrSeen(StartedServer server, String token) async {
  final panel = PairPanel.open(server, token);
  final qr = await panel.nextCode();
  await panel.close();
  return qr;
}

/// The failure of [call], or null when it went through.
Future<Object?> failureOf(Future<Object?> Function() call) =>
    call().then<Object?>((_) => null, onError: (Object error) => error);

/// The key of the certificate the Wi-Fi listener on [port] serves, read
/// from its handshake, whatever it is.
Future<String> keyServedOn(int port) async {
  X509Certificate? served;
  final socket = await SecureSocket.connect(
    '127.0.0.1',
    port,
    onBadCertificate: (certificate) {
      served = certificate;
      return true;
    },
  );
  socket.destroy();
  return keyOf(served!);
}

/// A client of the Wi-Fi listener on [port] of the machine's address [at],
/// whose calls and streams take only the certificate whose key is [key], as
/// a phone pins the key its pairing QR carries, and come from the machine's
/// address [from], when it's named; with [token], a paired app's, else none.
/// Its calls connect there themselves ([_pinned]), and its streams through a
/// way of its own ([pinnedWay]), whose port the listener reads as the
/// address they all name. Its streams' handshake waits as long as a test
/// waits for what it expects ([hangAfter]), not Serverpod's 5 s, which a
/// loaded machine outlasts through Anywhere (L466).
Future<Client> wifiClient(
  int port,
  String key, {
  String? token,
  String at = '127.0.0.1',
  String? from,
}) async {
  final http = HttpClient()
    ..connectionFactory = (_, _, _) async {
      final connecting = _pinned(port, key, at: at, from: from);
      return ConnectionTask.fromSocket(
        connecting,
        () => connecting.then((socket) => socket.destroy()).ignore(),
      );
    };
  final way = await pinnedWay(port, key, at: at, from: from);
  return Client(
    'http://127.0.0.1:$way/',
    streamingConnectionTimeout: hangAfter,
    httpClientOverride: IOClient(http),
  )..authKeyProvider = PairedKey(token);
}

/// A port of 127.0.0.1 that passes each connection on, unread, to the
/// listener on [port] of the machine's address [at], as [_pinned] connects
/// there with [key] and [from]; one it can't connect for, it ends. It closes
/// as the test ends.
///
/// The pin is the way's own, as a stream's can't be its client's: `dart:io`
/// makes one client for every websocket of an isolate, at the first one
/// opened, by whichever test file of a batch opens it (L569).
Future<int> pinnedWay(
  int port,
  String key, {
  String at = '127.0.0.1',
  String? from,
}) async {
  final way = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(way.close);
  way.listen((caller) async {
    final SecureSocket listener;
    try {
      listener = await _pinned(port, key, at: at, from: from);
    } on IOException catch (error) {
      printOnFailure('The way to the listener on $at:$port: $error');
      caller.destroy();
      return;
    }
    await passBothWays(caller, listener);
  });
  return way.port;
}

/// A connection over https to the listener on [port] of the machine's
/// address [at], from the machine's address [from], when it's named; it
/// fails on any certificate but the one whose key is [key].
Future<SecureSocket> _pinned(
  int port,
  String key, {
  required String at,
  required String? from,
}) async => SecureSocket.secure(
  await Socket.connect(at, port, sourceAddress: from),
  context: SecurityContext(withTrustedRoots: false),
  onBadCertificate: (certificate) => keyOf(certificate) == key,
);
