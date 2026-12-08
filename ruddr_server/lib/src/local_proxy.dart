import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show serverPorts;

/// A localhost link opens on the phone through Ruddr (S375; SPEC §14): a
/// forward proxy on 127.0.0.1 alone, which Tailscale forwards on the
/// tailnet as raw TCP, and which the phone's web view sends its requests
/// for localhost to. A dev server on this machine then answers the phone
/// as it answers the desktop, and the page keeps its localhost address,
/// its absolute paths with it.
///
/// - **Only a paired app:** every request carries a paired app's token as
///   the password of its `Proxy-Authorization: Basic`, as [isPaired] finds
///   it (Pairing.authenticate). One without is answered 407, which asks
///   the web view for it.
/// - **Only this machine:** it forwards to `localhost` and the loopback
///   addresses alone, and to none of [keptOff]; anything else is answered
///   403.
/// - **Both forms a web view sends:** a request for a whole address,
///   forwarded with its body, and a `CONNECT`, a tunnel to the port, as a
///   live reload's WebSocket and an `https://` page take. One that nothing
///   answers is answered 502.
/// - **As it comes:** an answer goes on as each part of it arrives, as a
///   live reload's server-sent events do, never held for more.
/// - **Itself:** a request for no address of another, as the app sends to
///   see that the tailnet reaches it, is answered 200 with [name].
final class LocalProxy {
  LocalProxy({required this.isPaired, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// Whether a paired app holds [token].
  final Future<bool> Function(String token) isPaired;

  final void Function(String message) _log;

  /// The ports it reaches none of: the insights' and the web's, which
  /// SPEC §14 keeps off the tailnet. The database, SQLite's, has none.
  static final keptOff = {...serverPorts.skip(1)};

  /// What it answers a request for itself with.
  static const name = 'Ruddr\'s proxy for localhost links';

  /// The realm its 407 names.
  static const realm = 'Ruddr';

  /// The headers of one hop alone, which go no further (RFC 9110, 7.6.1),
  /// and the body's, which each side sets for itself.
  static const _ownHop = {
    'connection',
    'keep-alive',
    'proxy-authenticate',
    'proxy-authorization',
    'proxy-connection',
    'te',
    'trailer',
    'transfer-encoding',
    'upgrade',
    'host',
    'content-length',
  };

  static final _basic = RegExp(r'^Basic\s+(\S+)$', caseSensitive: false);

  HttpServer? _server;
  final _client = HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    ..autoUncompress = false;
  final _tunnels = <Socket>{};

  /// Listens on 127.0.0.1's [port], 0 for a free one. Returns the port it
  /// listens on; null when it couldn't bind it, which it logs.
  Future<int?> start(int port) async {
    final HttpServer server;
    try {
      server = _server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        port,
      );
    } on SocketException catch (error) {
      _log(
        'no proxy for localhost links: 127.0.0.1:$port can\'t be bound '
        '(${error.osError?.message ?? error.message})',
      );
      return null;
    }
    // A dev server's answer goes on with its own headers alone.
    server.defaultResponseHeaders.clear();
    server.listen((request) => unawaited(_answer(request)));
    _log('localhost links reach this machine through 127.0.0.1:${server.port}');
    return server.port;
  }

  /// Stops listening, and ends each request and tunnel under way.
  Future<void> close() async {
    await _server?.close(force: true);
    for (final socket in [..._tunnels]) {
      socket.destroy();
    }
    _client.close(force: true);
  }

  Future<void> _answer(HttpRequest request) async {
    try {
      if (!await _keyed(request)) {
        request.response.headers.set(
          HttpHeaders.proxyAuthenticateHeader,
          'Basic realm="$realm"',
        );
        return await _refuse(
          request,
          HttpStatus.proxyAuthenticationRequired,
          'Ruddr\'s proxy takes the key of an app paired with it',
        );
      }
      final (:host, :port, :address) = _targetOf(request);
      if (host == null) {
        request.response.write(name);
        return await request.response.close();
      }
      if (!_isLoopback(host)) {
        return await _refuse(
          request,
          HttpStatus.forbidden,
          'Ruddr\'s proxy reaches this machine\'s localhost alone, never '
          '$host',
        );
      }
      if (keptOff.contains(port)) {
        return await _refuse(
          request,
          HttpStatus.forbidden,
          'Ruddr\'s proxy reaches no port kept off the tailnet, as $port',
        );
      }
      if (address == null) return await _tunnel(request, host, port);
      await _forward(request, address);
    } on Object catch (error) {
      _log('a request for ${request.uri} ended: $error');
      try {
        await request.response.close();
      } on Object {
        // Its connection went already.
      }
    }
  }

  /// Whether [request] carries a paired app's token as its proxy
  /// authorization's password.
  Future<bool> _keyed(HttpRequest request) async {
    final encoded =
        switch (request.headers[HttpHeaders.proxyAuthorizationHeader]) {
          [final value] => _basic.firstMatch(value.trim())?.group(1),
          _ => null,
        };
    if (encoded == null) return false;
    final String pair;
    try {
      pair = utf8.decode(base64.decode(encoded));
    } on FormatException {
      return false;
    }
    final colon = pair.indexOf(':');
    return colon >= 0 && await isPaired(pair.substring(colon + 1));
  }

  /// What [request] asks for: a `CONNECT`'s host and port with no
  /// address; a whole address's host and port with the address; no host
  /// for one of the proxy itself.
  static ({String? host, int port, Uri? address}) _targetOf(
    HttpRequest request,
  ) {
    if (request.method == 'CONNECT') {
      // Its target is `host:port`, which dart:io reads as a scheme and a
      // path.
      final authority = Uri.tryParse('//${request.uri}');
      return (host: authority?.host, port: authority?.port ?? 0, address: null);
    }
    final address = request.uri;
    if (!address.hasAuthority || address.host.isEmpty) {
      return (host: null, port: 0, address: null);
    }
    return (host: address.host, port: address.port, address: address);
  }

  static bool _isLoopback(String host) =>
      host.toLowerCase() == 'localhost' ||
      (InternetAddress.tryParse(host)?.isLoopback ?? false);

  Future<void> _refuse(HttpRequest request, int status, String why) async {
    request.response
      ..statusCode = status
      ..persistentConnection = false
      ..headers.contentType = ContentType.text
      ..write(why);
    await request.response.close();
  }

  /// Forwards [request] to [address], with its body, and answers with
  /// what the address answers, as it comes.
  Future<void> _forward(HttpRequest request, Uri address) async {
    final HttpClientResponse answer;
    try {
      final out = await _client.openUrl(request.method, address)
        ..followRedirects = false;
      _copy(request.headers, out.headers);
      if (request.headers.chunkedTransferEncoding) {
        out.headers.chunkedTransferEncoding = true;
      } else {
        out.contentLength = request.contentLength < 0
            ? 0
            : request.contentLength;
      }
      await out.addStream(request);
      answer = await out.close();
    } on IOException catch (error) {
      return _refuse(
        request,
        HttpStatus.badGateway,
        'nothing answers on ${address.host}:${address.port}: $error',
      );
    }
    final response = request.response
      ..statusCode = answer.statusCode
      ..reasonPhrase = answer.reasonPhrase
      // Each part as it arrives, as a server-sent event, never held for
      // more (S375).
      ..bufferOutput = false;
    _copy(answer.headers, response.headers);
    if (answer.contentLength >= 0 && !_bodiless(answer.statusCode)) {
      response.contentLength = answer.contentLength;
    }
    await response.addStream(answer);
    await response.close();
  }

  /// Whether an answer of [status] carries no content whatever its
  /// Content-Length says, a 204's or a 304's (RFC 9110, 6.4.1): a 304's
  /// names the length a 200 would have, which dart:io would hold its body
  /// to, so it goes with none, which a cache never takes from a 304
  /// anyway (RFC 9111, 3.2).
  static bool _bodiless(int status) =>
      status == HttpStatus.noContent || status == HttpStatus.notModified;

  /// Opens a tunnel from [request]'s connection to [host]'s [port], and
  /// pipes each side's bytes to the other until both end.
  Future<void> _tunnel(HttpRequest request, String host, int port) async {
    final Socket target;
    try {
      target = await Socket.connect(host, port);
    } on SocketException catch (error) {
      return _refuse(
        request,
        HttpStatus.badGateway,
        'nothing answers on $host:$port: ${error.osError?.message ?? error}',
      );
    }
    final client = await request.response.detachSocket(writeHeaders: false);
    _tunnels.addAll([client, target]);
    client.add(ascii.encode('HTTP/1.1 200 Connection Established\r\n\r\n'));
    Future<void> pipe(Socket from, Socket to) async {
      try {
        await to.addStream(from);
        await to.close();
      } on Object {
        to.destroy();
      }
    }

    await Future.wait([pipe(client, target), pipe(target, client)]);
    client.destroy();
    target.destroy();
    _tunnels
      ..remove(client)
      ..remove(target);
  }

  /// Copies [from]'s headers to [to], but those of one hop and those
  /// [from]'s `Connection` names.
  static void _copy(HttpHeaders from, HttpHeaders to) {
    final hop = {
      ..._ownHop,
      for (final value in from[HttpHeaders.connectionHeader] ?? <String>[])
        for (final name in value.split(','))
          if (name.trim().isNotEmpty) name.trim().toLowerCase(),
    };
    from.forEach((name, values) {
      if (hop.contains(name)) return;
      for (final value in values) {
        to.add(name, value);
      }
    });
  }
}
