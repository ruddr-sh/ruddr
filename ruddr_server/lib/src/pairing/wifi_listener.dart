import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart';

import '../chats/pictures_endpoint.dart';
import '../loopback.dart';
import '../own_server.dart';
import '../raw_bodies.dart';
import '../refusals.dart';
import '../serial.dart';
import '../answer_compression.dart';
import '../stream_bounds.dart';
import '../stream_compression.dart';
import 'pairing.dart';

/// The server's listener for a phone on your Wi-Fi (S448; SPEC §14 and
/// §15; phone.md, On your own Wi-Fi): https on 127.0.0.1, with the
/// certificate a phone pins by the key its pairing QR carries, where
/// Ruddr's Windows app forwards your Wi-Fi's connections, unread, and
/// Anywhere's endpoint its phones' (S479). It serves the API's endpoints,
/// as Serverpod's own server for them, a second one: Serverpod's TLS takes
/// all of a server's ports or none.
///
/// On a Mac or a Linux PC, with no WSL between, it answers your network
/// itself (S573): [answerNetwork] has it listen on every IPv4 address the
/// machine has, 127.0.0.1 among them, so one it takes later, as on another
/// Wi-Fi, needs nothing; then on 127.0.0.1 alone again. It answers private
/// networks alone, never the Internet ([onPrivateNetwork]); a VPN's peer or
/// a container meets the gate as one on your Wi-Fi does.
///
/// Its gate is its own, whatever the API's port takes: no call or stream
/// without a paired app's token but `ruddr.identify`, `pairing.watch`, and
/// `pairing.claimWithKeys` (S477) with a code; never what SPEC §15 takes
/// from loopback alone, the open claim, `pairing.reset` and
/// `ruddr savings`, nor what's your desktop's alone,
/// `pairing.phones` and `pairing.unpair` (S574). A phone leaves through it
/// (`pairing.leave`).
/// No call through it is loopback, though one comes from 127.0.0.1, through
/// the forwarder, or from the machine itself: [carries] tells them. What it
/// refuses, Serverpod refuses as it does a call its endpoint's login
/// refuses: 401 for no paired token, 403 for what it never takes, and a
/// stream's opening alike.
final class WifiListener {
  WifiListener._(
    this._api,
    this._secure,
    this._isPaired,
    this._bounds,
    this._log,
    this._server,
  );

  final Server _api;
  final SecurityContext _secure;
  final Future<bool> Function(String token) _isPaired;

  /// What bounds its streams' messages, a phone's and anybody else's (S962).
  final StreamBounds _bounds;
  final void Function(String message) _log;

  /// What it listens with: another each time [answerNetwork] moves it.
  _WifiServer _server;

  /// Whether it listens on your network too.
  var _onNetwork = false;
  var _closed = false;
  final _serial = Serial('wifi');

  /// The port it listens on, the same wherever it does.
  int get port => _server.port;

  /// Starts it on 127.0.0.1's [port], 0 for a free one, serving https with
  /// [secure], beside [pod]'s API, once that has started: the same
  /// endpoints, database, authentication and messages, so what a call on
  /// the API posts, as a reset's revoke, reaches its sessions as the API's.
  /// [isPaired] says whether a paired app holds a token, which its door asks of
  /// a call that carries much ([OwnServer.isPaired]).
  ///
  /// Throws [SocketException] when it can't listen there.
  static Future<WifiListener> start({
    required Serverpod pod,
    required int port,
    required SecurityContext secure,
    required Future<bool> Function(String token) isPaired,
    void Function(String message)? log,
  }) async {
    final bounds = StreamBounds(log: log);
    return WifiListener._(
      pod.server,
      secure,
      isPaired,
      bounds,
      log ?? ((_) {}),
      await _listen(
        pod.server,
        port,
        secure,
        isPaired,
        bounds,
        InternetAddress.loopbackIPv4,
      ),
    );
  }

  /// Listens [at] an address's [port].
  static Future<_WifiServer> _listen(
    Server api,
    int port,
    SecurityContext secure,
    Future<bool> Function(String token) isPaired,
    StreamBounds bounds,
    InternetAddress at,
  ) async {
    final server = _WifiServer(
      api,
      port: port,
      endpoints: _Gated(api),
      isPaired: isPaired,
      secure: (context: secure, at: at, over: bounds.over),
    );
    server.messageCentral = api.messageCentral;
    // One message to it holds so much, whoever sends it (S962).
    bounds.hold(server);
    // Its streams go compressed, as the API's (S550; SPEC §5.3).
    compressStreams(server);
    // And its calls' answers, Anywhere's among them (S616).
    compressAnswers(server);
    // And a picture goes up as its own bytes (S795).
    RawBodies.leave(server, PictureBytesEndpoint.path);
    final started = await server.start(
      authenticationHandler: api.authenticationHandler,
    );
    if (!started) {
      throw SocketException(
        'can\'t listen on ${at.address}:$port',
        address: at,
        port: port,
      );
    }
    return server;
  }

  /// Listens on every IPv4 address the machine has while your network is
  /// let in ([open]), and on 127.0.0.1 alone while it isn't (S573): done
  /// once it does. Moving, it closes the streams it holds, those of phones
  /// reset or never paired (Pairing.network). Whether it listens as asked:
  /// where it can't on your network, logged, it goes on on 127.0.0.1, and
  /// tries again as it's next asked.
  Future<bool> answerNetwork({required bool open}) => _serial.run(() async {
    if (_closed || open == _onNetwork) return !_closed;
    final port = this.port;
    await _server.shutdown();
    _onNetwork = false;
    if (open) {
      try {
        _server = await _listen(
          _api,
          port,
          _secure,
          _isPaired,
          _bounds,
          InternetAddress.anyIPv4,
        );
        _onNetwork = true;
        _log('your network reaches this server on port $port');
        return true;
      } on SocketException catch (error) {
        _log('your network can\'t reach this server: $error');
      }
    }
    try {
      _server = await _listen(
        _api,
        port,
        _secure,
        _isPaired,
        _bounds,
        InternetAddress.loopbackIPv4,
      );
      if (!open) _log('your network reaches this server no more');
      return !open;
    } on SocketException catch (error) {
      _log('no phone can reach this server: $error');
      return false;
    }
  });

  /// Whether [session]'s call came through it: never a loopback one,
  /// though it comes from 127.0.0.1.
  bool carries(Session session) => session.server is _WifiServer;

  /// The address [session]'s call came from as it sees it, its source for
  /// the limit on wrong claims (Pairing.claim); null for a call that didn't
  /// come through it.
  String? sourceOf(Session session) => carries(session)
      ? '${session.request?.connectionInfo.remote.address}'
      : null;

  /// Stops it, its streams closed.
  Future<void> close() => _closing ??= _serial.run(() async {
    _closed = true;
    await _server.shutdown();
  });
  Future<void>? _closing;
}

/// The listener's server, over the API's: its endpoints behind the gate, and
/// its database, the API's.
final class _WifiServer extends OwnServer {
  _WifiServer(
    super.over, {
    required super.port,
    required super.endpoints,
    required super.isPaired,
    required super.secure,
  }) : super(name: 'Wi-Fi', pinned: true);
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
      case ('pairing', 'claimWithKeys') when arguments['code'] != null:
        return;
      // From loopback alone (SPEC §15), which a call here never is; and the
      // list of your phones and the end of one, your desktop's alone (S574).
      case (
            'pairing',
            'claimWithKeys' ||
                'claimInstead' ||
                'reset' ||
                'phones' ||
                'unpair',
          ) ||
          ('ruddr', 'savings'):
        throw NotAuthorizedException(
          reason: AuthenticationFailureReason.insufficientAccess,
          message: 'this is done on $yourPc itself, never over your Wi-Fi',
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
