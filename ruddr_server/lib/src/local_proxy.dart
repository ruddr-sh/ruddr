import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/local_server.dart' show serverPorts;
import 'package:ruddr_client/socket_pass.dart';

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
///   addresses alone, and to none of [keptOff], nor to the server's own
///   [apiPort]; anything else is answered 403. A call through it would
///   reach the server from 127.0.0.1, with no proxy's header, as this
///   machine's own (S446; `fromThisMachine`): the server is reached through
///   `tailscale serve` alone.
/// - **A page of this machine's:** a request whose page is another site's
///   ([_otherSiteOf]) is answered 403, so a site open on the phone reaches
///   nothing here that trusts localhost (S960). One that opens a page goes, as
///   one from a localhost page does. A `CONNECT` names no page, and what goes
///   through its tunnel does: each request in it is read as any other is
///   (S962), Android's for a `ws://` address, and all an iPhone sends, whose
///   proxy is asked by `CONNECT` alone. A tunnel of TLS, as an `https://`
///   page's, can't be read, and goes unread.
/// - **Both forms a web view sends:** a request for a whole address,
///   forwarded with its body, and a `CONNECT`, a tunnel to the port, as a
///   live reload's WebSocket and an `https://` page take. One that nothing
///   answers is answered 502. A WebSocket goes on both ways once its request
///   did.
/// - **Any form of address:** a name, an IPv4 address or a bracketed IPv6
///   one alike (S406). A `CONNECT`'s target is read here, from the head
///   of its connection's first request, as `host:port` alone: dart:io's
///   server reads every request's target as a URI (`Uri.parse`), which
///   takes `127.0.0.1:5173` or `[::1]:5173` for a scheme that starts with
///   a digit, and ends the connection before any handler sees it. Any
///   other request goes on to dart:io's server, which reads whole
///   addresses of each form.
/// - **As it comes:** an answer goes on as each part of it arrives, as a
///   live reload's server-sent events do, never held for more.
/// - **Itself:** a request for no address of another, as the app sends to
///   see that the tailnet reaches it, is answered 200 with [name].
final class LocalProxy {
  LocalProxy({
    required this.isPaired,
    this.apiPort,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Whether a paired app holds [token].
  final Future<bool> Function(String token) isPaired;

  /// The port the server's API listens on, which it reaches none of
  /// (S446); none for a proxy beside no server.
  final int? apiPort;

  final void Function(String message) _log;

  /// The ports it reaches none of: the insights' and the web's, which
  /// SPEC §14 keeps off the tailnet. The database, SQLite's, has none.
  static final keptOff = {...serverPorts.skip(1)};

  /// What it answers a request for itself with.
  static const name = 'Ruddr\'s proxy for localhost links';

  /// The realm its 407 names.
  static const realm = 'Ruddr';

  /// Why it answers 407.
  static const _unkeyed =
      'Ruddr\'s proxy takes the key of an app paired with it';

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

  /// What a request that opens a tunnel starts with (RFC 9110, 9.3.6).
  static final _connect = ascii.encode('CONNECT ');

  /// The most of a request's head it reads for the head's end, dart:io's
  /// own limit for the heads it reads; a head not ended within it ends its
  /// connection.
  static const _headLimit = 1024 * 1024;

  /// A `CONNECT`'s target, its authority form (RFC 9112, 3.2.3): a
  /// bracketed IPv6 address, or a name or an IPv4 address, then its port.
  static final _authority = RegExp(
    r'^(?:\[([0-9A-Fa-f:.]+)\]|([^\[\]:/?#@\s]+)):([0-9]{1,5})$',
  );

  ServerSocket? _listener;
  HttpServer? _server;
  final _client = HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    ..autoUncompress = false;

  /// The connections it holds itself: those whose first request it is
  /// still reading, and each side of each tunnel and each WebSocket.
  final _held = <Socket>{};

  /// Listens on 127.0.0.1's [port], 0 for a free one. Returns the port it
  /// listens on; null when it couldn't bind it, which it logs.
  Future<int?> start(int port) async {
    final ServerSocket listener;
    try {
      listener = _listener = await ServerSocket.bind(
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
    final handed = StreamController<Socket>();
    final server = _server = HttpServer.listenOn(
      _Handed(listener, handed.stream),
    );
    // A dev server's answer goes on with its own headers alone.
    server.defaultResponseHeaders.clear();
    server.listen((request) => unawaited(_answer(request)));
    listener.listen(
      (socket) => unawaited(_first(socket, handed)),
      onError: handed.addError,
      onDone: handed.close,
    );
    _log(
      'localhost links reach this machine through 127.0.0.1:${listener.port}',
    );
    return listener.port;
  }

  /// Stops listening, and ends each request and tunnel under way.
  Future<void> close() async {
    await _listener?.close();
    await _server?.close(force: true);
    for (final socket in [..._held]) {
      socket.destroy();
    }
    _client.close(force: true);
  }

  /// Reads [socket]'s first request until its method shows: a `CONNECT`'s
  /// head, to its blank line, is read and answered here; any other request
  /// goes on to [_server] with what was read of it, through [handed].
  Future<void> _first(Socket socket, StreamSink<Socket> handed) async {
    _held.add(socket);
    final incoming = StreamIterator<Uint8List>(socket);
    final read = <int>[];
    var scanned = 0;
    try {
      while (true) {
        if (!_startsAsConnect(read)) {
          _held.remove(socket);
          handed.add(SocketBringing(socket, _rest(read, incoming)));
          return;
        }
        if (_headEnd(read, scanned) case final end?) {
          final lines = latin1.decode(read.sublist(0, end)).split('\r\n');
          await _open(
            socket,
            _rest(read.sublist(end), incoming),
            target: switch (lines.first.split(' ')) {
              [_, final target, _] => target,
              _ => '',
            },
            keys: [
              for (final line in lines.skip(1))
                if (line.indexOf(':') case final colon when colon > 0)
                  if (line.substring(0, colon).trim().toLowerCase() ==
                      HttpHeaders.proxyAuthorizationHeader)
                    line.substring(colon + 1).trim(),
            ],
          );
          return;
        }
        if (read.length > _headLimit || !await incoming.moveNext()) break;
        scanned = read.length;
        read.addAll(incoming.current);
      }
    } on Object catch (error) {
      _log('a connection to the proxy ended: $error');
    }
    _held.remove(socket);
    socket.destroy();
  }

  /// Whether [read] is the start of a `CONNECT`, as far as it goes.
  static bool _startsAsConnect(List<int> read) {
    for (var at = 0; at < read.length && at < _connect.length; at++) {
      if (read[at] != _connect[at]) return false;
    }
    return true;
  }

  /// Where the head in [read] ends, after its blank line; null while it
  /// hasn't. A blank line that ends before [scanned] was looked for.
  static int? _headEnd(List<int> read, int scanned) {
    for (var at = scanned < 3 ? 3 : scanned; at < read.length; at++) {
      if (read[at] == 10 &&
          read[at - 1] == 13 &&
          read[at - 2] == 10 &&
          read[at - 3] == 13) {
        return at + 1;
      }
    }
    return null;
  }

  /// [first], then what [incoming] brings after it.
  static Stream<Uint8List> _rest(
    List<int> first,
    StreamIterator<Uint8List> incoming,
  ) async* {
    try {
      if (first.isNotEmpty) yield Uint8List.fromList(first);
      while (await incoming.moveNext()) {
        yield incoming.current;
      }
    } finally {
      await incoming.cancel();
    }
  }

  Future<void> _answer(HttpRequest request) async {
    try {
      if (request.method == 'CONNECT') {
        // One after another request on its connection, whose target
        // dart:io read; one with an address never reaches here.
        final keys = request.headers[HttpHeaders.proxyAuthorizationHeader];
        final client = await request.response.detachSocket(writeHeaders: false);
        _held.add(client);
        return await _open(
          client,
          client,
          target: '${request.uri}',
          keys: keys ?? const [],
        );
      }
      if (!await _keyed(
        request.headers[HttpHeaders.proxyAuthorizationHeader],
      )) {
        request.response.headers.set(
          HttpHeaders.proxyAuthenticateHeader,
          'Basic realm="$realm"',
        );
        return await _refuse(
          request,
          HttpStatus.proxyAuthenticationRequired,
          _unkeyed,
        );
      }
      final address = request.uri;
      if (!address.hasAuthority || address.host.isEmpty) {
        request.response.write(name);
        return await request.response.close();
      }
      if (_refusalOf(address.host, address.port) case (
        :final status,
        :final why,
      )) {
        return await _refuse(request, status, why);
      }
      await _pass(request, address);
    } on Object catch (error) {
      await _ended(request, error);
    }
  }

  /// Answers [request], sent through a tunnel to [host]'s [port], which it
  /// goes to whatever it names.
  Future<void> _answerIn(HttpRequest request, String host, int port) async {
    try {
      await _pass(
        request,
        request.uri.replace(scheme: 'http', host: host, port: port),
      );
    } on Object catch (error) {
      await _ended(request, error);
    }
  }

  /// [request]'s answer couldn't be sent, or not all of it.
  Future<void> _ended(HttpRequest request, Object error) async {
    _log('a request for ${request.uri} ended: $error');
    try {
      await request.response.close();
    } on Object {
      // Its connection went already.
    }
  }

  /// Has [address], on this machine, answer [request], unless another site's
  /// page sent it.
  Future<void> _pass(HttpRequest request, Uri address) async {
    if (_otherSiteOf(request) case final site?) {
      return _refuse(
        request,
        HttpStatus.forbidden,
        'Ruddr\'s proxy serves this machine\'s localhost to its own pages, '
        'never to a page of $site',
      );
    }
    return _upgrades(request)
        ? _upgrade(request, address)
        : _forward(request, address);
  }

  /// Whether [request] asks for its connection to become another, as a
  /// WebSocket's does.
  static bool _upgrades(HttpRequest request) =>
      request.headers[HttpHeaders.upgradeHeader] != null &&
      _named(request.headers).contains('upgrade');

  /// Whether [values], a request's proxy authorization, carry a paired
  /// app's token as their password.
  Future<bool> _keyed(List<String>? values) async {
    final encoded = switch (values) {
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

  /// Why a request for [host]'s [port] is refused, and its status; null
  /// when it goes on.
  ({int status, String why})? _refusalOf(String host, int port) {
    if (!_isLoopback(host)) {
      return (
        status: HttpStatus.forbidden,
        why:
            'Ruddr\'s proxy reaches this machine\'s localhost alone, never '
            '$host',
      );
    }
    if (keptOff.contains(port)) {
      return (
        status: HttpStatus.forbidden,
        why: 'Ruddr\'s proxy reaches no port kept off the tailnet, as $port',
      );
    }
    if (port == apiPort) {
      return (
        status: HttpStatus.forbidden,
        why:
            'Ruddr\'s proxy never reaches Ruddr\'s server, on $port: the '
            'tailnet reaches it through tailscale serve',
      );
    }
    return null;
  }

  static bool _isLoopback(String host) =>
      host.toLowerCase() == 'localhost' ||
      (InternetAddress.tryParse(host)?.isLoopback ?? false);

  /// The site whose page sent [request], where it isn't this machine's
  /// localhost; null for one from a localhost page, for one that opens a page
  /// itself, whatever page linked it, and for one that names no page, as the
  /// app's own. A browser names the page in its `Origin` or its `Referer`, and
  /// where it holds both back, says in `Sec-Fetch-Site` that it's another's.
  static String? _otherSiteOf(HttpRequest request) {
    final headers = request.headers;
    String? said(String name) => headers[name]?.firstOrNull?.toLowerCase();
    if ((request.method == 'GET' || request.method == 'HEAD') &&
        said('sec-fetch-mode') == 'navigate' &&
        said('sec-fetch-dest') == 'document' &&
        said('sec-purpose') == null) {
      return null;
    }
    final pages = [
      for (final name in const ['origin', HttpHeaders.refererHeader])
        for (final page in headers[name] ?? const <String>[])
          if (Uri.tryParse(page)?.host case final host? when host.isNotEmpty)
            host,
    ];
    for (final host in pages) {
      if (!_isLoopback(host)) return host;
    }
    return pages.isEmpty && said('sec-fetch-site') == 'cross-site'
        ? 'another site'
        : null;
  }

  Future<void> _refuse(HttpRequest request, int status, String why) async {
    request.response
      ..statusCode = status
      ..persistentConnection = false
      ..headers.contentType = ContentType.text
      ..write(why);
    await request.response.close();
  }

  /// Sends [request], one that asks for another connection, to [address] as
  /// it came, but for this proxy's key, and passes on what both send after it,
  /// until both end.
  Future<void> _upgrade(HttpRequest request, Uri address) async {
    final client = await request.response.detachSocket(writeHeaders: false);
    _held.add(client);
    final socket = await _reached(
      client,
      address.host,
      address.port,
      asked: address.authority,
    );
    if (socket == null) return;
    final path = address.path.isEmpty ? '/' : address.path;
    final head = StringBuffer(
      '${request.method} $path${address.hasQuery ? '?${address.query}' : ''} '
      'HTTP/1.1\r\n',
    );
    request.headers.forEach((name, values) {
      if (name == HttpHeaders.proxyAuthorizationHeader) return;
      for (final value in values) {
        head.write('$name: $value\r\n');
      }
    });
    socket.add(latin1.encode('$head\r\n'));
    await passBothWays(client, socket);
    _held
      ..remove(client)
      ..remove(socket);
  }

  /// Forwards [request] to [address], with its body, and answers with
  /// what the address answers, as it comes.
  Future<void> _forward(HttpRequest request, Uri address) async {
    final HttpClientResponse answer;
    try {
      final out = await _client.openUrl(request.method, address)
        ..followRedirects = false;
      // As the phone sent them, and none of dart:io's own: a page may answer by
      // the browser that asks.
      out.headers
        ..removeAll(HttpHeaders.userAgentHeader)
        ..removeAll(HttpHeaders.acceptEncodingHeader);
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

  /// Answers the `CONNECT` for [target] that [client] sent, [keys] its
  /// proxy authorization, with a tunnel to the target, which takes
  /// [sent], what [client] sends after its head: refused as any request
  /// is, and 400 when [target] is no `host:port`.
  Future<void> _open(
    Socket client,
    Stream<Uint8List> sent, {
    required String target,
    required List<String> keys,
  }) async {
    if (!await _keyed(keys)) {
      return _refuseOn(
        client,
        HttpStatus.proxyAuthenticationRequired,
        _unkeyed,
      );
    }
    final authority = _authority.firstMatch(target);
    final host = authority?.group(1) ?? authority?.group(2);
    final port = int.parse(authority?.group(3) ?? '0');
    if (host == null ||
        port > 65535 ||
        (authority?.group(1) != null &&
            InternetAddress.tryParse(host)?.type != InternetAddressType.IPv6)) {
      return _refuseOn(
        client,
        HttpStatus.badRequest,
        'Ruddr\'s proxy opens a tunnel to a host and its port, never to '
        '"$target"',
      );
    }
    if (_refusalOf(host, port) case (:final status, :final why)) {
      return _refuseOn(client, status, why);
    }
    await _tunnel(client, sent, target, host, port);
  }

  /// The reason phrase of each status it answers a tunnel with.
  static const _reasons = {
    HttpStatus.badRequest: 'Bad Request',
    HttpStatus.forbidden: 'Forbidden',
    HttpStatus.proxyAuthenticationRequired: 'Proxy Authentication Required',
    HttpStatus.badGateway: 'Bad Gateway',
  };

  /// Answers [status] with [why] on [client], whose request it read
  /// itself, as [_refuse] answers one dart:io read, then ends it.
  Future<void> _refuseOn(Socket client, int status, String why) async {
    final body = utf8.encode(why);
    try {
      client
        ..add(
          ascii.encode(
            'HTTP/1.1 $status ${_reasons[status]}\r\n'
            '${status == HttpStatus.proxyAuthenticationRequired ? '${HttpHeaders.proxyAuthenticateHeader}: Basic realm="$realm"\r\n' : ''}'
            '${HttpHeaders.contentTypeHeader}: ${ContentType.text}\r\n'
            '${HttpHeaders.contentLengthHeader}: ${body.length}\r\n'
            '${HttpHeaders.connectionHeader}: close\r\n\r\n',
          ),
        )
        ..add(body);
      await client.close();
    } on Object {
      // Its connection went already.
    } finally {
      client.destroy();
      _held.remove(client);
    }
  }

  /// A connection to [host]'s [port], [asked] as [client] did, for it to go on
  /// through; null where nothing answers there, which [client] is told, and
  /// ends with.
  Future<Socket?> _reached(
    Socket client,
    String host,
    int port, {
    required String asked,
  }) async {
    try {
      final socket = await Socket.connect(host, port);
      _held.add(socket);
      return socket;
    } on SocketException catch (error) {
      await _refuseOn(
        client,
        HttpStatus.badGateway,
        'nothing answers on $asked: ${error.osError?.message ?? error}',
      );
      return null;
    }
  }

  /// What a tunnel of TLS starts with: the record of a handshake (RFC 8446,
  /// 5.1).
  static const _tlsHandshake = 0x16;

  /// Opens a tunnel from [client] to [host]'s [port], [target] as it was
  /// asked for, until both end: one of TLS, as what it [sent] starts, pipes it
  /// to the port and the port's bytes to [client], and any other has each of
  /// its requests answered ([_answerIn]).
  Future<void> _tunnel(
    Socket client,
    Stream<Uint8List> sent,
    String target,
    String host,
    int port,
  ) async {
    final socket = await _reached(client, host, port, asked: target);
    if (socket == null) return;
    client.add(ascii.encode('HTTP/1.1 200 Connection Established\r\n\r\n'));
    final incoming = StreamIterator(sent);
    final first = await _firstOf(incoming);
    final rest = _rest(first, incoming);
    if (first.firstOrNull == _tlsHandshake) {
      await passBothWays(client, socket, aSends: rest);
    } else {
      // It was there to say that something answers.
      socket.destroy();
      await _serve(client, rest, host, port);
    }
    _held
      ..remove(client)
      ..remove(socket);
  }

  /// The first bytes [incoming] brings; none where it ends, or breaks, before
  /// any.
  static Future<Uint8List> _firstOf(StreamIterator<Uint8List> incoming) async {
    try {
      while (await incoming.moveNext()) {
        if (incoming.current.isNotEmpty) return incoming.current;
      }
    } on SocketException {
      // Its connection went.
    }
    return Uint8List(0);
  }

  /// Answers each request [client] sends in [sent], through its tunnel to
  /// [host]'s [port], until it ends.
  Future<void> _serve(
    Socket client,
    Stream<Uint8List> sent,
    String host,
    int port,
  ) async {
    final ended = Completer<void>();
    final requests = HttpServer.listenOn(
      _Handed(
        _listener!,
        (StreamController<Socket>()..add(
              SocketBringing(client, _telling(sent, ended.complete)),
            ))
            .stream,
      ),
    );
    requests.defaultResponseHeaders.clear();
    requests.listen((request) => unawaited(_answerIn(request, host, port)));
    await ended.future;
    await requests.close();
  }

  /// [bytes], [ended] told once they end or nobody listens any more.
  static Stream<Uint8List> _telling(
    Stream<Uint8List> bytes,
    void Function() ended,
  ) async* {
    try {
      yield* bytes;
    } finally {
      ended();
    }
  }

  /// Copies [from]'s headers to [to], but those of one hop and those
  /// [from]'s `Connection` names.
  static void _copy(HttpHeaders from, HttpHeaders to) {
    final hop = {..._ownHop, ..._named(from)};
    from.forEach((name, values) {
      if (hop.contains(name)) return;
      for (final value in values) {
        to.add(name, value);
      }
    });
  }
}

/// What the `Connection` of [headers] names, in lower case.
Set<String> _named(HttpHeaders headers) => {
  for (final value in headers[HttpHeaders.connectionHeader] ?? <String>[])
    for (final name in value.split(','))
      if (name.trim().isNotEmpty) name.trim().toLowerCase(),
};

/// The listener [LocalProxy] hands dart:io's server the connections it
/// doesn't answer itself through: [_listener]'s port and address, and
/// [_sockets] for its connections.
final class _Handed extends Stream<Socket> implements ServerSocket {
  _Handed(this._listener, this._sockets);

  final ServerSocket _listener;
  final Stream<Socket> _sockets;

  @override
  StreamSubscription<Socket> listen(
    void Function(Socket socket)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _sockets.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  int get port => _listener.port;

  @override
  InternetAddress get address => _listener.address;

  @override
  Future<ServerSocket> close() async {
    await _listener.close();
    return this;
  }
}
