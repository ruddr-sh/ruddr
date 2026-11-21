import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

// Servers on scratch loopback ports for the app's search for Ruddr's own
// (A121), each closed when the test or group that started it ends.

/// [count] loopback ports nothing listens on: none of Serverpod's defaults,
/// 8080 to 8082, which other projects hold, nor Ruddr's, 8740 to 8742,
/// which the owner's server holds.
Future<List<int>> freePorts(int count) async {
  const taken = {8080, 8081, 8082, 8740, 8741, 8742};
  final held = <ServerSocket>[];
  try {
    while (held.length < count) {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      if (taken.contains(socket.port)) {
        await socket.close();
      } else {
        held.add(socket);
      }
    }
    return [for (final socket in held) socket.port];
  } finally {
    for (final socket in held) {
      await socket.close();
    }
  }
}

/// A server on [port] that answers as Ruddr's: `ruddr.identify` with
/// `ruddr`, once [answersAfter] completes when it's given, and every other
/// call with 404. [identified] completes once it has answered.
Future<({HttpServer server, Future<void> identified})> fakeRuddr(
  int port, {
  Future<void>? answersAfter,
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
    await answersAfter;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode('ruddr'));
    await request.response.close();
    if (!identified.isCompleted) identified.complete();
  });
  return (server: server, identified: identified.future);
}

/// A server on [port] that isn't Ruddr's: it answers every call, whatever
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
