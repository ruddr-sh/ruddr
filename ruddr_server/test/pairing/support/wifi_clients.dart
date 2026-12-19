import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/io_client.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

import '../../hc/support/waits.dart' show hangAfter;

/// The SHA-256 of [certificate], its DER bytes, in hex: the key a phone
/// pins the Wi-Fi listener by (S448).
String keyOf(X509Certificate certificate) =>
    '${sha256.convert(certificate.der)}';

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

/// A client of the Wi-Fi listener on [port] whose calls take only the
/// certificate whose key is [key], as a phone pins the key its pairing QR
/// carries; with [token], a paired app's, else none. Its streams take the
/// key [pinStreams] gave for [port], and their handshake waits as long as
/// a test waits for what it expects ([hangAfter]), not Serverpod's 5 s,
/// which a loaded machine outlasts through Anywhere (L466).
Client wifiClient(int port, String key, {String? token}) => Client(
  'https://127.0.0.1:$port/',
  streamingConnectionTimeout: hangAfter,
  httpClientOverride: IOClient(
    HttpClient()
      ..badCertificateCallback = (certificate, _, _) =>
          keyOf(certificate) == key,
  ),
)..authKeyProvider = PairedKey(token);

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
