import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart'
    show Request, ServerpodConfig, ServerpodHttpAdapter, Session;

/// Runs [body] with every server socket it binds to a wildcard address bound
/// to 127.0.0.1 instead, on Serverpod's dart:io adapter ([onDartIo]).
///
/// Serverpod 4.2.0 always binds `::`, every interface, and has no setting for
/// it. The server controls agents, which means shell access (SPEC §15), so it
/// listens on the loopback only: Windows reaches it through WSL's localhost
/// forwarding and the phone through `tailscale serve` (SPEC §14).
///
/// Sockets bound to a specific address keep it. Everything else in `dart:io`
/// answers as it does outside, the async file-type checks too (S127).
///
/// With [secure], the first server socket [body] binds serves TLS with it
/// (S448): the Wi-Fi listener's, which is Serverpod's plain server, as
/// its TLS takes all of a server's ports or none, on a socket that speaks
/// https. Its address is [secure]'s whatever it asked for: the loopback's,
/// or outside WSL every one of the machine's while your network is let in
/// (S573), where it takes private networks' connections alone
/// ([onPrivateNetwork]).
///
/// Each connection to a server socket [body] binds is what it's [over] to its
/// server, where that's given, past its https (S968).
Future<T> onLoopbackOnly<T>(
  Future<T> Function() body, {
  SecureBind? secure,
  Socket Function(Socket connection)? over,
}) => IOOverrides.runWithIOOverrides(body, _LoopbackOnly(secure, over));

/// Where a server socket that speaks https binds, [at], with its
/// certificate's [context], and what each of its connections is [over] to its
/// server, past its handshake, as with its streams' messages bounded (S962).
typedef SecureBind = ({
  SecurityContext context,
  InternetAddress at,
  Socket Function(Socket connection) over,
});

/// [config] serving its API, Insights and web servers on the dart:io HTTP
/// adapter (S550), whose sockets [onLoopbackOnly] binds, whatever a config
/// file or SERVERPOD_HTTP_ADAPTER names. Serverpod 4.2 serves on
/// relic_native by default, which binds its sockets natively, where no
/// [IOOverrides] reaches: on every interface, the Wi-Fi listener's in plain
/// http.
ServerpodConfig onDartIo(ServerpodConfig config) =>
    config.copyWith(httpAdapter: ServerpodHttpAdapter.io);

final class _LoopbackOnly extends IOOverrides {
  _LoopbackOnly(this._secure, this._over);

  /// What the next server socket bound serves TLS with, and where; none
  /// once it took it.
  SecureBind? _secure;

  /// What each connection is to its server; as it comes without it.
  final Socket Function(Socket connection)? _over;

  /// The type of what's at [path], as [FileSystemEntity.typeSync] tells it:
  /// what `FileSystemEntity.type`, `isDirectory`, `isFile`, `isLink` and
  /// `Link.exists` answer in the server.
  ///
  /// Under any override, as of Dart 3.12.2, the base answers `notFound`
  /// for every path, a folder and a file too: it hands the path's bytes to
  /// the IO service without the NUL they end in outside an override.
  @override
  Future<FileSystemEntityType> fseGetType(
    String path,
    bool followLinks,
  ) async => super.fseGetTypeSync(path, followLinks);

  @override
  Future<ServerSocket> serverSocketBind(
    dynamic address,
    int port, {
    int backlog = 0,
    bool v6Only = false,
    bool shared = false,
  }) async {
    final socket = await _bound(address, port, backlog, v6Only, shared);
    final over = _over;
    return over == null ? socket : _Serving(socket, socket.map(over));
  }

  Future<ServerSocket> _bound(
    dynamic address,
    int port,
    int backlog,
    bool v6Only,
    bool shared,
  ) {
    if (_secure case final secure?) {
      _secure = null;
      return super
          .serverSocketBind(secure.at, port, backlog: backlog, shared: shared)
          .then((socket) => _Secure(socket, secure));
    }
    return super.serverSocketBind(
      _isWildcard(address) ? InternetAddress.loopbackIPv4 : address,
      port,
      backlog: backlog,
      v6Only: v6Only,
      shared: shared,
    );
  }

  static bool _isWildcard(Object? address) => switch (address) {
    InternetAddress(type: InternetAddressType.IPv4 || InternetAddressType.IPv6)
        when address.rawAddress.every((byte) => byte == 0) =>
      true,
    '::' || '0.0.0.0' => true,
    _ => false,
  };
}

/// Whether [address] is on a private network (S573; SPEC §15), such as your
/// Wi-Fi, and never the Internet's: loopback, RFC 1918's 10.0.0.0/8,
/// 172.16.0.0/12 and 192.168.0.0/16, link-local's 169.254.0.0/16, or
/// 100.64.0.0/10, a tailnet's. Of IPv6's, loopback alone: what asks listens
/// on IPv4.
bool onPrivateNetwork(InternetAddress address) => switch (address.rawAddress) {
  _ when address.isLoopback => true,
  [10, _, _, _] => true,
  [172, >= 16 && < 32, _, _] => true,
  [192, 168, _, _] => true,
  [169, 254, _, _] => true,
  [100, >= 64 && < 128, _, _] => true,
  _ => false,
};

/// A server socket that speaks https with a certificate, as a plain one,
/// which an `HttpServer` serves on: each connection once its handshake is
/// done, a [SecureSocket] being a [Socket]; one whose handshake failed is an
/// error the server skips. One from no private network ([onPrivateNetwork])
/// is closed before its handshake, so it's shown no certificate: a machine
/// with an address on the Internet never answers it.
final class _Secure extends _Serving {
  _Secure(ServerSocket socket, SecureBind bind)
    : super(socket, _secured(socket, bind));

  static Stream<Socket> _secured(ServerSocket socket, SecureBind bind) {
    late final StreamController<Socket> secured;
    late final StreamSubscription<Socket> connections;
    Future<void> secure(Socket connection) async {
      try {
        final socket = await SecureSocket.secureServer(
          connection,
          bind.context,
        );
        if (secured.isClosed || !secured.hasListener) return socket.destroy();
        secured.add(bind.over(socket));
      } on Object catch (error, stack) {
        if (!secured.isClosed) secured.addError(error, stack);
      }
    }

    secured = StreamController(
      onListen: () => connections = socket.listen(
        (connection) => _isPrivate(connection)
            ? unawaited(secure(connection))
            : connection.destroy(),
        onError: secured.addError,
        onDone: secured.close,
      ),
      onPause: () => connections.pause(),
      onResume: () => connections.resume(),
      onCancel: () => connections.cancel(),
    );
    return secured.stream;
  }

  /// Whether [connection] comes from a private network: not one already
  /// gone, whose address none can tell.
  static bool _isPrivate(Socket connection) {
    try {
      return onPrivateNetwork(connection.remoteAddress);
    } on SocketException {
      return false;
    }
  }
}

/// A server socket whose connections are those given, as an `HttpServer` serves
/// on it.
base class _Serving extends StreamView<Socket> implements ServerSocket {
  _Serving(this._socket, super.connections);

  final ServerSocket _socket;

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

/// Whether [session]'s call comes from this machine itself (S446; SPEC
/// §15): its connection from a loopback address, with none of the headers
/// a proxy adds. `tailscale serve` proxies the tailnet's calls from
/// 127.0.0.1 too, and sets `X-Forwarded-Host` on each, and
/// `X-Forwarded-For` with its source (Tailscale 1.104.6,
/// ipn/ipnlocal/serve.go, addProxyForwardedHeaders), so a call through it
/// is never this machine's; nor is one with a standard `Forwarded`. Nor is
/// one through a server of its pod but the API's own, as the Wi-Fi
/// listener's (S448), whose calls Ruddr's Windows app forwards from
/// 127.0.0.1 too, with no such header (SPEC §15), and which a Mac or a Linux
/// PC answers your network on, its own calls by its address there too
/// (S573). A call with no request, as the server's own or a test's, comes
/// from no process but the server's, and is.
bool fromThisMachine(Session session) {
  if (!identical(session.server, session.server.serverpod.server)) {
    return false;
  }
  final request = session.request;
  return request == null || requestFromThisMachine(request);
}

/// Whether [request], to the API's own server, comes from this machine
/// itself, by [fromThisMachine]'s rule on what a request carries: its
/// connection from a loopback address, with none of a proxy's headers.
/// What reads a call before its session does reads it here, as the API's
/// answers' compression (S616).
bool requestFromThisMachine(Request request) {
  final remote = request.connectionInfo.remote.address.bytes;
  if (!InternetAddress.fromRawAddress(remote).isLoopback) return false;
  final headers = request.headers;
  return headers['x-forwarded-for'] == null &&
      headers['x-forwarded-host'] == null &&
      headers['forwarded'] == null;
}
