import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

// Servers on scratch loopback ports for the app's search for this machine's
// Ruddr server (A121), each closed when the test or group that started it
// ends. The owner's own ports are never asked.

/// Lets the test reach servers on the loopback: flutter_test answers every
/// HTTP request with 400 so that widget tests reach no network. As it was
/// once the test or group ends.
void reachLoopback() {
  final before = HttpOverrides.current;
  HttpOverrides.global = null;
  addTearDown(() => HttpOverrides.global = before);
}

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

/// A stream the app opened on a [fakeRuddr], and the `Authorization` it
/// opened with: none for none.
typedef OpenedStream = ({String endpoint, String method, String? key});

/// A server on [port] that answers as Ruddr's: `ruddr.identify` with
/// `ruddr`, `changes.list` with [build] and no changes, and every other
/// call with 404; and over its WebSocket, `machine.watch` with one reading,
/// `pairing.watch` with [pairing] when given, as a server with pairing
/// (S269), and every other stream as one it doesn't have. Each stream the
/// app opens is told to [opened] when given. Its stop, which closes its
/// WebSockets and itself, as a server that goes away does.
Future<Future<void> Function()> fakeRuddr(
  int port, {
  String build = '',
  wire.PairingStand? pairing,
  Sink<OpenedStream>? opened,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  final sockets = <WebSocket>[];
  Future<void> stop() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await server.close(force: true);
  }

  addTearDown(stop);
  server.listen((request) async {
    if (WebSocketTransformer.isUpgradeRequest(request)) {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.listen(
        (data) => _answerStreams(
          socket,
          data as String,
          pairing: pairing,
          opened: opened,
        ),
      );
      return;
    }
    await utf8.decoder.bind(request).join();
    final answer = switch (request.uri.path) {
      '/ruddr/identify' => 'ruddr',
      '/changes/list' => {'build': build, 'changes': <Object>[]},
      _ => null,
    };
    if (answer == null) {
      request.response.statusCode = HttpStatus.notFound;
    } else {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(answer));
    }
    await request.response.close();
  });
  return stop;
}

/// What [fakeRuddr] answers on its WebSocket: a pong to each ping, and to
/// each stream it's asked to open, `machine.watch`'s one reading,
/// `pairing.watch`'s [pairing] when given, or that it has none such, each
/// opening told to [opened].
void _answerStreams(
  WebSocket socket,
  String data, {
  wire.PairingStand? pairing,
  Sink<OpenedStream>? opened,
}) {
  final message = wire.WebSocketMessage.fromJsonString(data, wire.Protocol());
  switch (message) {
    case wire.PingCommand():
      socket.add(wire.PongCommand.buildMessage());
    case wire.OpenMethodStreamCommand(:final endpoint, :final method):
      opened?.add((
        endpoint: endpoint,
        method: method,
        key: message.authentication,
      ));
      final Object? first = switch ((endpoint, method)) {
        ('machine', 'watch') => wire.MachineEvent(
          kind: wire.MachineEventKind.reading,
        ),
        ('pairing', 'watch') when pairing != null => wire.PairingState(
          stand: pairing,
        ),
        _ => null,
      };
      socket.add(
        wire.OpenMethodStreamResponse.buildMessage(
          connectionId: message.connectionId,
          responseType: first != null
              ? wire.OpenMethodStreamResponseType.success
              : wire.OpenMethodStreamResponseType.endpointNotFound,
          endpoint: endpoint,
          method: method,
        ),
      );
      if (first == null) return;
      socket.add(
        wire.MethodStreamMessage.buildMessage(
          connectionId: message.connectionId,
          endpoint: endpoint,
          method: method,
          object: first,
          serializationManager: wire.Protocol(),
        ),
      );
    default:
      break;
  }
}

/// A server on [port] that isn't Ruddr's: it answers every call, whatever
/// its path, with 200 and [name], as another server that names itself
/// would.
Future<void> otherServer(int port, {required String name}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    await utf8.decoder.bind(request).join();
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(name));
    await request.response.close();
  });
}
