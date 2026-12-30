import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:test/test.dart';

export 'free_ports.dart';

// Servers on scratch loopback ports for the app's search for Ruddr's own
// (A121), each closed when the test or group that started it ends.

/// A server on [port], or with 0 on one the system gives it as it binds,
/// that answers as Ruddr's: `ruddr.identify` with
/// `ruddr`, once what [answersAfter] gives for it completes, and every other
/// call with 404. [identified] completes once it has answered.
Future<({HttpServer server, Future<void> identified})> fakeRuddr(
  int port, {
  Future<void> Function()? answersAfter,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  addTearDownOf(server);
  final identified = Completer<void>();
  server.listen((request) async {
    await utf8.decoder.bind(request).join();
    if (request.uri.path != '/ruddr/identify') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    await answersAfter?.call();
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode('ruddr'));
    await request.response.close();
    if (!identified.isCompleted) identified.complete();
  });
  return (server: server, identified: identified.future);
}

/// Ruddr's server as [fakeRuddr]'s, so busy that a look which waits
/// [findWithin], begun as a call came, gives up before that call is answered.
Future<HttpServer> busyRuddr() async {
  final silent = await fakeRuddr(
    0,
    answersAfter: () => Completer<void>().future,
  );
  final address = Uri.parse('http://localhost:${silent.server.port}/');
  final busy = await fakeRuddr(
    0,
    answersAfter: () => answersAsRuddr(address),
  );
  return busy.server;
}

/// A server on [port], or with 0 on one the system gives it as it binds,
/// that isn't Ruddr's: it answers every call, whatever
/// its path, with 200 and [name], as another server that names itself
/// would.
Future<HttpServer> otherServer(int port, {required String name}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  addTearDownOf(server);
  server.listen((request) async {
    await utf8.decoder.bind(request).join();
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(name));
    await request.response.close();
  });
  return server;
}

/// Closes [server] when the test or group that started it ends.
void addTearDownOf(HttpServer server) =>
    addTearDown(() => server.close(force: true));
