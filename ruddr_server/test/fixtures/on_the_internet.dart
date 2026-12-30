import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/loopback.dart';
import 'package:ruddr_server/src/pairing/wifi_certificate.dart';

/// An https server bound as the Wi-Fi listener is on your network, on every
/// address of a machine that has 203.0.113.7, an address of the Internet's
/// (RFC 5737), and 192.168.1.23 (S573): it calls itself from each of them,
/// and prints, as JSON, whether that call was shown its certificate, and
/// what it was answered. Its certificate goes in the folder named.
Future<void> main(List<String> args) async {
  final certificate = await WifiCertificate.inFolder(
    args.single,
    openssl: '/usr/bin/openssl',
    log: stderr.writeln,
  );
  final server = await onLoopbackOnly(
    () => HttpServer.bind(InternetAddress.anyIPv4, 0),
    secure: (
      context: certificate!.context,
      at: InternetAddress.anyIPv4,
      over: (connection) => connection,
    ),
  );
  server.listen(
    (request) => (request.response..write('answered')).close(),
    onError: (Object _) {},
  );
  final calls = <String, Object>{};
  for (final from in ['203.0.113.7', '192.168.1.23']) {
    var shown = false;
    final client = HttpClient()
      ..badCertificateCallback = (_, _, _) => shown = true;
    String? answer;
    try {
      final request = await client.getUrl(
        Uri.parse('https://$from:${server.port}/'),
      );
      answer = await utf8.decodeStream(await request.close());
    } on IOException {
      answer = null;
    }
    client.close(force: true);
    calls[from] = {'certificate': shown, 'answer': answer};
  }
  await server.close(force: true);
  stdout.writeln(jsonEncode(calls));
}
