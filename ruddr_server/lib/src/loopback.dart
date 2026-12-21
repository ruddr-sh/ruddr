import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart'
    show ServerpodConfig, ServerpodHttpAdapter, Session;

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
/// https. Its address is the loopback's whatever it asked for: a secure
/// socket binds where no override reaches.
Future<T> onLoopbackOnly<T>(
  Future<T> Function() body, {
  SecurityContext? secure,
}) => IOOverrides.runWithIOOverrides(body, _LoopbackOnly(secure));

/// [config] serving its API, Insights and web servers on the dart:io HTTP
/// adapter (S550), whose sockets [onLoopbackOnly] binds, whatever a config
/// file or SERVERPOD_HTTP_ADAPTER names. Serverpod 4.2 serves on
/// relic_native by default, which binds its sockets natively, where no
/// [IOOverrides] reaches: on every interface, the Wi-Fi listener's in plain
/// http.
ServerpodConfig onDartIo(ServerpodConfig config) =>
    config.copyWith(httpAdapter: ServerpodHttpAdapter.io);

final class _LoopbackOnly extends IOOverrides {
  _LoopbackOnly(this._secure);

  /// The TLS the next server socket bound serves; none once it took it.
  SecurityContext? _secure;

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
  }) {
    if (_secure case final secure?) {
      _secure = null;
      return SecureServerSocket.bind(
        InternetAddress.loopbackIPv4,
        port,
        secure,
        backlog: backlog,
        shared: shared,
      ).then(_Secure.new);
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

/// A secure server socket as a plain one, which an `HttpServer` serves on:
/// each connection once its handshake is done, a [SecureSocket] being a
/// [Socket]; one whose handshake failed is an error the server skips.
final class _Secure extends StreamView<Socket> implements ServerSocket {
  _Secure(this._socket) : super(_socket);

  final SecureServerSocket _socket;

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
/// 127.0.0.1 too, with no such header (SPEC §15). A call with no request,
/// as the server's own or a test's, comes from no process but the
/// server's, and is.
bool fromThisMachine(Session session) {
  if (!identical(session.server, session.server.serverpod.server)) {
    return false;
  }
  final request = session.request;
  if (request == null) return true;
  final remote = request.connectionInfo.remote.address.bytes;
  if (!InternetAddress.fromRawAddress(remote).isLoopback) return false;
  final headers = request.headers;
  return headers['x-forwarded-for'] == null &&
      headers['x-forwarded-host'] == null &&
      headers['forwarded'] == null;
}
