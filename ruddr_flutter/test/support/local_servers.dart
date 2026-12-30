import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_address.dart';

import 'pc_tls.dart';

export '../../../ruddr_client/test/support/free_ports.dart';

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

/// This machine's server for a desktop build that names [defined], as the
/// app looks for it ([localServerFor]), once its look as the app starts has
/// ended; none where the app looks for none.
Future<LocalServer?> foundAsItStarts({
  required String defined,
  required TargetPlatform platform,
  required Map<String, String> environment,
  required List<int> ports,
}) async {
  final local = localServerFor(
    defined: defined,
    platform: platform,
    environment: environment,
    ports: ports,
  );
  await local?.firstLook();
  return local;
}

/// A stand-in server: the port it listens on, and its stop.
typedef FakeServer = ({int port, Future<void> Function() stop});

/// A stream the app opened on a [fakeRuddr], and the `Authorization` it
/// opened with: none for none.
typedef OpenedStream = ({String endpoint, String method, String? key});

/// A call the app made to a [fakeRuddr], by its path, as
/// `/pairing/claimWithKeys`, and the `Authorization` it carried: none for none.
typedef MadeCall = ({String path, String? key});

/// An event of a class that the app doesn't know, as a later server's, for a
/// [fakeRuddr] to tell.
final class LaterEvent implements wire.SerializableModel {
  const LaterEvent();

  @override
  Map<String, Object?> toJson() => const {};
}

/// A refusal of a class that the app doesn't know, as a later server's, for a
/// [fakeRuddr] to end a stream with.
final class LaterRefusal implements wire.SerializableException {
  const LaterRefusal();

  @override
  Map<String, Object?> toJson() => const {};
}

/// What a [fakeRuddr] writes its streams with: Ruddr's own, and a later server's
/// two.
final class _Writes extends wire.SerializationManager {
  @override
  String? getClassNameForObject(Object? data) => switch (data) {
    LaterEvent() => 'LaterEvent',
    LaterRefusal() => 'LaterRefusal',
    _ => wire.Protocol().getClassNameForObject(data),
  };
}

/// A server on [port], or with 0 on one the system gives it as it binds,
/// that answers as Ruddr's: each call whose path
/// [calls] holds, as `/pairing/claimWithKeys`, with what it gives for the call's
/// arguments, once that comes; else `ruddr.identify` with `ruddr`,
/// `changes.list` with [build] and no changes, and every other call with
/// 404; and over its WebSocket, `machine.watch` with one reading,
/// `pairing.watch` with [pairing] when given, as a server with pairing
/// (S269), and every other stream as one it doesn't have; each stream of
/// [refusing], by `endpoint.method`, it refuses for its token, as
/// Serverpod's dispatch does a call that carries none (S446); each of
/// [revoking] it closes with an error after its first event, as Serverpod
/// closes a stream whose token a pairing reset revoked (S446). With
/// [taking], it answers only a call that carries that token, and refuses
/// every other as unauthenticated, as the Wi-Fi's gate refuses one without
/// a paired app's token. Each call the app makes is told to [made], and
/// each stream it opens to [opened], when given. It listens at [address], 127.0.0.1 unless given, over https
/// with [secure]'s certificate when given, as a PC the phone paired with on
/// the Wi-Fi (A309), each connection's handshake waiting for what [takes]
/// gives, when given: false closes it, as a phone closes one to a machine
/// that holds another key than its PC's (A616). With [stallsStreams], it takes each WebSocket's
/// upgrade and never answers it, as a slow link holds a stream's connect,
/// while it answers its calls. Each upgrade waits for what [upgrades]
/// gives as it comes, and each stream's opening for what [opens] gives, when
/// given; each WebSocket's end is told to [ended]; and it answers a stream
/// [tells] holds, by its endpoint and method, as
/// `machine.signInSubscription`, with the event it holds, or each of a list
/// of them, in order. A call it answers with a [wire.AgentException], and a stream
/// with any exception of the wire's, it refuses with that, as Serverpod sends one.
/// With [readsEvery],
/// its `machine.watch` tells a reading again each so long, as the owner's PC
/// does every 5 s; and it takes each stream of [mute], and brings nothing on
/// it. It keeps the pictures that come up in [pictures], when given. Its stop, which
/// closes its WebSockets and itself, as a server that goes away does: from
/// its first step it answers nothing more on them, so a message that comes
/// in as they close, or one whose answer waited for what [opens] gives,
/// goes unanswered, never into a socket it closed, and one upgraded
/// meanwhile is closed at once (L527).
Future<FakeServer> fakeRuddr(
  int port, {
  String build = '',
  wire.PairingStand? pairing,
  Set<String> refusing = const {},
  Set<String> revoking = const {},
  String? taking,
  Sink<OpenedStream>? opened,
  Sink<MadeCall>? made,
  Map<String, FutureOr<Object?> Function(Map<String, Object?> arguments)>
      calls =
      const {},
  InternetAddress? address,
  SecurityContext? secure,
  Future<bool> Function()? takes,
  bool stallsStreams = false,
  Future<void> Function()? upgrades,
  Future<void> Function(OpenedStream stream)? opens,
  Sink<void>? ended,
  Map<String, Object> tells = const {},
  Duration? readsEvery,
  Set<String> mute = const {},
  PicturesUp? pictures,
}) async {
  final at = address ?? InternetAddress.loopbackIPv4;
  final secured = secure == null
      ? null
      : _Taking(await ServerSocket.bind(at, port), secure, takes);
  final server = secured == null
      ? await HttpServer.bind(at, port)
      : HttpServer.listenOn(secured);
  final sockets = <WebSocket>[];
  var stopped = false;
  Future<void> stop() async {
    // It answers nothing from here on: a socket's close waits for its close
    // frame to go out, while what comes in meanwhile still arrives, and its
    // state still reads open; the app's own close goes on being read till
    // it comes.
    stopped = true;
    // The server leaves its port open, as another's.
    await secured?.close();
    for (final socket in sockets) {
      await socket.close();
    }
    await server.close(force: true);
  }

  addTearDown(stop);
  server.listen((request) async {
    if (WebSocketTransformer.isUpgradeRequest(request)) {
      // Held unanswered until the server stops.
      if (stallsStreams) return;
      await upgrades?.call();
      final socket = await WebSocketTransformer.upgrade(request);
      if (stopped) {
        await socket.close();
        return;
      }
      sockets.add(socket);
      socket.listen((data) {
        if (stopped) return;
        unawaited(
          _answerStreams(
            socket,
            data as String,
            stopped: () => stopped,
            pairing: pairing,
            refusing: refusing,
            revoking: revoking,
            opened: opened,
            opens: opens,
            tells: tells,
            readsEvery: readsEvery,
            mute: mute,
          ),
        );
      }, onDone: () => ended?.add(null));
      return;
    }
    final String body;
    try {
      if (pictures != null && request.uri.path == PicturesUp._path) {
        return await pictures._takes(request);
      }
      body = await utf8.decoder.bind(request).join();
    } on HttpException {
      // One its own stop cut as it came.
      if (stopped) return;
      rethrow;
    }
    final key = request.headers.value(HttpHeaders.authorizationHeader);
    made?.add((path: request.uri.path, key: key));
    if (taking != null && key != 'Bearer $taking') {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final answer = switch (request.uri.path) {
      final path when calls.containsKey(path) => await calls[path]!(
        body.isEmpty ? const {} : jsonDecode(body) as Map<String, Object?>,
      ),
      '/pictures/begin' when pictures != null => pictures._says(
        jsonDecode(body) as Map<String, Object?>,
      ),
      '/ruddr/identify' => 'ruddr',
      '/changes/list' => {'build': build, 'changes': <Object>[]},
      _ => null,
    };
    if (answer == null) {
      request.response.statusCode = HttpStatus.notFound;
    } else if (answer is wire.AgentException) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.headers.contentType = ContentType.json;
      request.response.write(wire.Protocol().encodeWithType(answer));
    } else {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(answer));
    }
    await request.response.close();
  });
  return (port: server.port, stop: stop);
}

/// The one picture that comes up to a [fakeRuddr], or to more of them one after
/// the other, as a server keeps what came of it before its connection was cut.
final class PicturesUp {
  /// One whose first try takes [first] bytes and no more, whatever is sent, and
  /// stands on its way then ([onItsWay]); all of it with none.
  PicturesUp({this.first});

  static const _path = '/pictureBytes/send';

  final int? first;
  final _onItsWay = Completer<void>();

  /// What came of it, in order, each byte that came twice twice.
  final got = BytesBuilder();

  /// From which byte each try went.
  final froms = <int>[];

  /// Once its first try stands on its way.
  Future<void> get onItsWay => _onItsWay.future;

  Map<String, Object?> _says(Map<String, Object?> asked) =>
      got.length < (asked['size']! as int) ? {'got': got.length} : _whole;

  Map<String, Object?> get _whole => {'id': 'quay', 'got': got.length};

  Future<void> _takes(HttpRequest request) async {
    froms.add(int.parse(request.uri.queryParameters['from']!));
    final most = froms.length == 1 ? first : null;
    await for (final part in request) {
      got.add(part);
      if (most != null && got.length >= most) {
        _onItsWay.complete();
        await Completer<void>().future;
      }
    }
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(_whole));
    await request.response.close();
  }
}

/// Takes a connection once [answers] is done, for a `takes` that has a PC
/// answer when the test says.
Future<bool> takenOnce(Completer<void> answers) =>
    answers.future.then((_) => true);

/// A connection a [SilentPc] took: what was sent on it, and its end.
final class TakenConnection {
  /// Every byte sent on it, its handshake's aside.
  final sent = <int>[];
  final _ended = Completer<void>();

  /// Done once the phone closed it.
  Future<void> get ended => _ended.future;
}

/// A PC's https at [address]'s [port], with the test PC's certificate, that
/// says nothing: it holds each connection whose handshake it took until the
/// phone closes it, each handshake waiting for what [takes] gives. Its stop,
/// as its server goes, ends them and takes no more.
final class SilentPc {
  SilentPc._(this._server);

  static Future<SilentPc> at(
    InternetAddress address,
    int port, {
    Future<bool> Function()? takes,
  }) async {
    final server = await ServerSocket.bind(address, port);
    final pc = SilentPc._(server);
    addTearDown(pc.stop);
    _Taking(server, testPcSecurity(), takes).listen((socket) {
      final taken = TakenConnection();
      pc.taken.add(taken);
      pc._open.add(socket);
      socket.listen(
        taken.sent.addAll,
        onError: (Object _) {},
        onDone: taken._ended.complete,
      );
    });
    return pc;
  }

  final ServerSocket _server;
  final _open = <Socket>[];

  /// Each connection it took, in order.
  final taken = <TakenConnection>[];

  Future<void> stop() async {
    await _server.close();
    for (final socket in _open) {
      socket.destroy();
    }
  }
}

/// [_socket]'s connections over https, with a certificate, each once
/// [takes] took it, as an `HttpServer` serves them.
final class _Taking extends StreamView<Socket> implements ServerSocket {
  _Taking(this._socket, SecurityContext secure, Future<bool> Function()? takes)
    : super(_secured(_socket, secure, takes));

  final ServerSocket _socket;

  static Stream<Socket> _secured(
    ServerSocket socket,
    SecurityContext secure,
    Future<bool> Function()? takes,
  ) {
    final secured = StreamController<Socket>();
    socket.listen((connection) async {
      if (!(await takes?.call() ?? true)) return connection.destroy();
      try {
        final taken = await SecureSocket.secureServer(connection, secure);
        secured.isClosed ? taken.destroy() : secured.add(taken);
      } on Object {
        // One whose handshake failed, as from a phone that keeps another key.
      }
    }, onDone: secured.close);
    return secured.stream;
  }

  @override
  int get port => _socket.port;

  @override
  InternetAddress get address => _socket.address;

  @override
  Future<ServerSocket> close() async {
    await _socket.close();
    return this;
  }
}

/// What [fakeRuddr] answers on its WebSocket: a pong to each ping, and to
/// each stream it's asked to open, `machine.watch`'s one reading,
/// `pairing.watch`'s [pairing] when given, its refusal of those of
/// [refusing], or that it has none such, each opening told to [opened];
/// those of [revoking] closed with an error after their first event; and
/// what [tells] holds for the others, or in their place, each once what
/// [opens] gives comes, but for those of [mute], which are told nothing,
/// unless the stand-in has [stopped] meanwhile; with [readsEvery],
/// `machine.watch`'s reading again each so long.
Future<void> _answerStreams(
  WebSocket socket,
  String data, {
  required bool Function() stopped,
  wire.PairingStand? pairing,
  Set<String> refusing = const {},
  Set<String> revoking = const {},
  Sink<OpenedStream>? opened,
  Future<void> Function(OpenedStream stream)? opens,
  Map<String, Object> tells = const {},
  Duration? readsEvery,
  Set<String> mute = const {},
}) async {
  final message = wire.WebSocketMessage.fromJsonString(data, wire.Protocol());
  switch (message) {
    case wire.PingCommand():
      socket.add(wire.PongCommand.buildMessage());
    case wire.OpenMethodStreamCommand(:final endpoint, :final method):
      final stream = (
        endpoint: endpoint,
        method: method,
        key: message.authentication,
      );
      opened?.add(stream);
      await opens?.call(stream);
      if (stopped() || socket.readyState != WebSocket.open) return;
      if (refusing.contains('$endpoint.$method')) {
        socket.add(
          wire.OpenMethodStreamResponse.buildMessage(
            connectionId: message.connectionId,
            responseType:
                wire.OpenMethodStreamResponseType.authenticationFailed,
            endpoint: endpoint,
            method: method,
          ),
        );
        return;
      }
      final Object? told = tells['$endpoint.$method'];
      final Object? first = switch ((endpoint, method)) {
        _ when told != null => told,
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
      if (first == null || mute.contains('$endpoint.$method')) return;
      if (first is wire.SerializableException) {
        socket.add(
          wire.MethodStreamSerializableException.buildMessage(
            endpoint: endpoint,
            method: method,
            connectionId: message.connectionId,
            object: first,
            serializationManager: _Writes(),
          ),
        );
        return;
      }
      void tell() {
        for (final event in first is List<Object> ? first : [first]) {
          socket.add(
            wire.MethodStreamMessage.buildMessage(
              connectionId: message.connectionId,
              endpoint: endpoint,
              method: method,
              object: event,
              serializationManager: _Writes(),
            ),
          );
        }
      }

      tell();
      if (readsEvery != null && (endpoint, method) == ('machine', 'watch')) {
        Timer.periodic(readsEvery, (reading) {
          final over = stopped() || socket.readyState != WebSocket.open;
          over ? reading.cancel() : tell();
        });
      }
      if (!revoking.contains('$endpoint.$method')) return;
      socket.add(
        wire.CloseMethodStreamCommand.buildMessage(
          endpoint: endpoint,
          method: method,
          connectionId: message.connectionId,
          reason: wire.CloseReason.error,
        ),
      );
    default:
      break;
  }
}

/// A server on [port], or with 0 on one the system gives it as it binds,
/// that isn't Ruddr's: it answers every call, whatever
/// its path, with 200 and [name], as another server that names itself
/// would.
Future<HttpServer> otherServer(int port, {required String name}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    await utf8.decoder.bind(request).join();
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(name));
    await request.response.close();
  });
  return server;
}

/// A server on [port], or with 0 on one the system gives it as it binds,
/// that takes each connection and never answers on it,
/// neither a call nor a WebSocket's upgrade, as a network that isn't up
/// yet holds an app's connections. Its stop, which takes no more and drops
/// those it took, as when it closes once the test or group ends.
Future<FakeServer> stalledServer(int port) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
  final taken = <Socket>[];
  server.listen(taken.add);
  var stopped = false;
  Future<void> stop() async {
    if (stopped) return;
    stopped = true;
    await server.close();
    for (final socket in taken) {
      socket.destroy();
    }
  }

  addTearDown(stop);
  return (port: server.port, stop: stop);
}
