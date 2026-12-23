import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/io_client.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:test/test.dart';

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
/// with [environment] besides, such as the hc core it reaches.
Future<StartedServer> startWithWifi({
  MachineOs os = MachineOs.linux,
  String? kernel = wslKernel,
  Map<String, String> environment = const {},
}) async {
  final server = await StartedServer.start(
    entrypoint: 'test/fixtures/on_a_system.dart',
    listeners: 2,
    environment: {
      ...environment,
      'RUDDR_WIFI_PORT': '0',
      'TEST_OS': os.name,
    },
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
  final client = wifiClient(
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
/// whose calls take only the certificate whose key is [key], as a phone
/// pins the key its pairing QR carries, and come from the machine's address
/// [from], when it's named; with [token], a paired app's, else none. Its
/// streams take the key [pinStreams] gave for [port], and their handshake
/// waits as long as a test waits for what it expects ([hangAfter]), not
/// Serverpod's 5 s, which a loaded machine outlasts through Anywhere
/// (L466).
Client wifiClient(
  int port,
  String key, {
  String? token,
  String at = '127.0.0.1',
  String? from,
}) {
  bool pins(X509Certificate certificate) => keyOf(certificate) == key;
  final http = HttpClient()
    ..badCertificateCallback = (certificate, _, _) => pins(certificate);
  if (from != null) {
    http.connectionFactory = (uri, _, _) async {
      final socket = Socket.connect(uri.host, uri.port, sourceAddress: from);
      return ConnectionTask.fromSocket(
        socket.then(
          (socket) => SecureSocket.secure(socket, onBadCertificate: pins),
        ),
        () => socket.then((socket) => socket.destroy()).ignore(),
      );
    };
  }
  return Client(
    'https://$at:$port/',
    streamingConnectionTimeout: hangAfter,
    httpClientOverride: IOClient(http),
  )..authKeyProvider = PairedKey(token);
}

/// Each listener's key, by its port, that streams take ([pinStreams]).
final _streamKeys = <int, String>{};

/// Makes every stream of this test's isolate to the listener on [port]
/// take only the certificate whose key is [key]: a stream's websocket
/// connects through the one client `dart:io` makes for them, which pins
/// each listener by its port.
void pinStreams(int port, String key) {
  _streamKeys[port] = key;
  if (_streamsPinned) return;
  HttpOverrides.global = _StreamPins();
  _streamsPinned = true;
}

var _streamsPinned = false;

final class _StreamPins extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..badCertificateCallback = (certificate, _, port) =>
            _streamKeys[port] == keyOf(certificate);
}
