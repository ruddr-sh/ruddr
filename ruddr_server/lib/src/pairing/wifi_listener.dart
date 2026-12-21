import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart';

import '../loopback.dart';
import '../stream_compression.dart';
import 'pairing.dart';

/// The server's listener for a phone on your Wi-Fi (S448; SPEC §14 and
/// §15; phone.md, On your own Wi-Fi): https on 127.0.0.1, with the
/// certificate a phone pins by the key its pairing QR carries, where
/// Ruddr's Windows app forwards your Wi-Fi's connections, unread. It
/// serves the API's endpoints, as Serverpod's own server for them, a
/// second one: Serverpod's TLS takes all of a server's ports or none.
///
/// Its gate is its own, whatever the API's port takes: no call or stream
/// without a paired app's token but `ruddr.identify`, `pairing.watch`, and
/// `pairing.claim` and `pairing.claimWithKeys` (S477) with a code; never
/// what SPEC §15 takes from loopback alone, the open claim,
/// `pairing.reset` and `ruddr savings`.
/// Its calls come from 127.0.0.1, through the forwarder, yet none is
/// loopback: [carries] tells them. What it refuses, Serverpod refuses as
/// it does a call its endpoint's login refuses: 401 for no paired token,
/// 403 for what it never takes, and a stream's opening alike.
final class WifiListener {
  WifiListener._(this._server);

  final Server _server;

  /// The port it listens on.
  int get port => _server.port;

  /// Starts it on 127.0.0.1's [port], 0 for a free one, serving https with
  /// [secure], beside [pod]'s API, once that has started: the same
  /// endpoints, database, authentication and messages, so what a call on
  /// the API posts, as a reset's revoke, reaches its sessions as the API's.
  ///
  /// Throws [SocketException] when it can't listen there.
  static Future<WifiListener> start({
    required Serverpod pod,
    required int port,
    required SecurityContext secure,
  }) async {
    final api = pod.server;
    final server = _WifiServer(api, port: port, endpoints: _Gated(api));
    server.messageCentral = api.messageCentral;
    // Its streams go compressed, as the API's (S550; SPEC §5.3).
    compressStreams(server);
    final started = await onLoopbackOnly(
      () => server.start(authenticationHandler: api.authenticationHandler),
      secure: secure,
    );
    if (!started) {
      throw SocketException('can\'t listen on 127.0.0.1:$port', port: port);
    }
    return WifiListener._(server);
  }

  /// Whether [session]'s call came through it: never a loopback one,
  /// though it comes from 127.0.0.1.
  bool carries(Session session) => identical(session.server, _server);

  /// The address [session]'s call came from as it sees it, its source for
  /// the limit on wrong claims (Pairing.claim); null for a call that didn't
  /// come through it.
  String? sourceOf(Session session) => carries(session)
      ? '${session.request?.connectionInfo.remote.address}'
      : null;

  /// Stops it, its streams closed.
  Future<void> close() => _server.shutdown();
}

/// Serverpod's server for the listener, its database the API's.
final class _WifiServer extends Server {
  _WifiServer(this._api, {required super.port, required super.endpoints})
    : super(
        serverpod: _api.serverpod,
        serverId: _api.serverId,
        serializationManager: _api.serializationManager,
        databasePoolManager: null,
        passwords: _api.passwords,
        runMode: _api.runMode,
        name: 'Wi-Fi',
        caches: _api.caches,
        whitelistedExternalCalls: _api.whitelistedExternalCalls,
        httpResponseHeaders: _api.httpResponseHeaders,
        httpOptionsResponseHeaders: _api.httpOptionsResponseHeaders,
      );

  final Server _api;

  @override
  Database createDatabase(Session session) => _api.createDatabase(session);
}

/// The API's endpoints behind the listener's gate.
final class _Gated extends EndpointDispatch {
  _Gated(Server api) {
    connectors = {...api.endpoints.connectors};
    modules = {...api.endpoints.modules};
  }

  @override
  void initializeEndpoints(Server server) {}

  @override
  Future<MethodCallContext> getMethodCallContext({
    required FutureOr<Session> Function(EndpointConnector connector)
    createSessionCallback,
    required String endpointPath,
    required String methodName,
    required Map<String, dynamic> parameters,
    required SerializationManager serializationManager,
  }) async {
    Session? session;
    final context = await super.getMethodCallContext(
      createSessionCallback: (connector) async =>
          session = await createSessionCallback(connector),
      endpointPath: endpointPath,
      methodName: methodName,
      parameters: parameters,
      serializationManager: serializationManager,
    );
    _gate(session!, endpointPath, methodName, context.arguments);
    return context;
  }

  @override
  Future<MethodStreamCallContext> getMethodStreamCallContext({
    required FutureOr<Session> Function(EndpointConnector connector)
    createSessionCallback,
    required String endpointPath,
    required String methodName,
    required Map<String, dynamic> arguments,
    required SerializationManager serializationManager,
    required List<String> requestedInputStreams,
  }) async {
    Session? session;
    final context = await super.getMethodStreamCallContext(
      createSessionCallback: (connector) async =>
          session = await createSessionCallback(connector),
      endpointPath: endpointPath,
      methodName: methodName,
      arguments: arguments,
      serializationManager: serializationManager,
      requestedInputStreams: requestedInputStreams,
    );
    _gate(session!, endpointPath, methodName, context.arguments);
    return context;
  }

  @override
  Future<EndpointConnector> getEndpointConnector({
    required Session session,
    required String endpointPath,
  }) async {
    final connector = await super.getEndpointConnector(
      session: session,
      endpointPath: endpointPath,
    );
    _gate(session, endpointPath, null, const {});
    return connector;
  }

  /// Refuses [session]'s call of [endpoint]'s [method] with [arguments]
  /// unless the listener takes it.
  static void _gate(
    Session session,
    String endpoint,
    String? method,
    Map<String, dynamic> arguments,
  ) {
    switch ((endpoint, method)) {
      case ('ruddr', 'identify') || ('pairing', 'watch'):
        return;
      case ('pairing', 'claim' || 'claimWithKeys')
          when arguments['code'] != null:
        return;
      // From loopback alone (SPEC §15), which a call here never is.
      case ('pairing', 'claim' || 'claimWithKeys' || 'reset') ||
          ('ruddr', 'savings'):
        throw NotAuthorizedException(
          reason: AuthenticationFailureReason.insufficientAccess,
          message: 'never taken on your Wi-Fi: only on this PC itself',
        );
    }
    if (Pairing.appOf(session) == null) {
      throw NotAuthorizedException(
        reason: AuthenticationFailureReason.unauthenticated,
        message: 'a paired app\'s token is needed on your Wi-Fi',
      );
    }
  }
}
