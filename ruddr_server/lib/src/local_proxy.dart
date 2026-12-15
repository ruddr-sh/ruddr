import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
///   addresses alone, and to none of [keptOff], nor to the server's own
///   [apiPort]; anything else is answered 403. A call through it would
///   reach the server from 127.0.0.1, with no proxy's header, as this
///   machine's own (S446; `fromThisMachine`): the server is reached through
///   `tailscale serve` alone.
/// - **Both forms a web view sends:** a request for a whole address,
///   forwarded with its body, and a `CONNECT`, a tunnel to the port, as a
///   live reload's WebSocket and an `https://` page take. One that nothing
///   answers is answered 502.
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
  /// still reading, and each side of each tunnel.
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
          handed.add(_Replayed(socket, _rest(read, incoming)));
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

  /// Answers the `CONNECT` for [target] that [client] sent, [keys] its
  /// proxy authorization, with a tunnel to the target, which takes
  /// [sent], what [client] sends after its head: refused as any request
  /// is, and 400 when [target] is no `host:port`.
  Future<void> _open(
    Socket client,
    Stream<List<int>> sent, {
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

  /// Opens a tunnel from [client] to [host]'s [port], [target] as it was
  /// asked for, and pipes [sent] to the port and the port's bytes to
  /// [client] until both end.
  Future<void> _tunnel(
    Socket client,
    Stream<List<int>> sent,
    String target,
    String host,
    int port,
  ) async {
    final Socket socket;
    try {
      socket = await Socket.connect(host, port);
    } on SocketException catch (error) {
      return _refuseOn(
        client,
        HttpStatus.badGateway,
        'nothing answers on $target: ${error.osError?.message ?? error}',
      );
    }
    _held.add(socket);
    client.add(ascii.encode('HTTP/1.1 200 Connection Established\r\n\r\n'));
    Future<void> pipe(Stream<List<int>> from, Socket to) async {
      try {
        await to.addStream(from);
        await to.close();
      } on Object {
        to.destroy();
      }
    }

    await Future.wait([pipe(sent, socket), pipe(socket, client)]);
    client.destroy();
    socket.destroy();
    _held
      ..remove(client)
      ..remove(socket);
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

/// A connection whose first bytes [LocalProxy] read already: [_incoming]
/// brings them again, then the rest, and all else is [_socket]'s. dart:io
/// gives a socket it detaches from its server the same shape.
final class _Replayed extends Stream<Uint8List> implements Socket {
  _Replayed(this._socket, this._incoming);

  final Socket _socket;
  final Stream<Uint8List> _incoming;

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List bytes)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _incoming.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Encoding get encoding => _socket.encoding;

  @override
  set encoding(Encoding value) => _socket.encoding = value;

  @override
  void write(Object? object) => _socket.write(object);

  @override
  void writeln([Object? object = '']) => _socket.writeln(object);

  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);

  @override
  void add(List<int> data) => _socket.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) =>
      _socket.addStream(stream);

  @override
  void destroy() => _socket.destroy();

  @override
  Future<dynamic> flush() => _socket.flush();

  @override
  Future<dynamic> close() => _socket.close();

  @override
  Future<dynamic> get done => _socket.done;

  @override
  int get port => _socket.port;

  @override
  InternetAddress get address => _socket.address;

  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;

  @override
  int get remotePort => _socket.remotePort;

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);
}
