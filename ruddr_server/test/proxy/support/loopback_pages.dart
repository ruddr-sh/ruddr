import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/socket_pass.dart';

import '../../hc/support/waits.dart';

/// A page a dev server serves on one loopback address alone (S375), as one
/// bound there answers the desktop: each of its files by its absolute
/// path, and the paths it was asked for, in the order they came, by which
/// browsers.
final class LoopbackPage {
  LoopbackPage._(this._server, this.asked, this.browsers);

  final HttpServer _server;

  /// The paths it was asked for, in the order they came.
  final List<String> asked;

  /// What asked for each of [asked], as every `User-Agent` of it says.
  final List<String?> browsers;

  /// The port it serves on.
  int get port => _server.port;

  /// The entity tag of each of its files.
  static const etag = '"v1"';

  /// Serves [files], each by its absolute path, on a free port of [at],
  /// over TLS with [secure] when it's given, tagged [etag]; a path it
  /// doesn't hold is answered 404.
  /// Besides them, as a dev server's live reload and API do:
  ///
  /// - one asked for with If-None-Match naming [etag] is answered 304
  ///   with the length its 200 would have, as RFC 9110 (8.6) lets a
  ///   server, its head written by hand, as dart:io's response holds a
  ///   length to a body;
  /// - each of [events]'s paths is answered as server-sent events, its
  ///   event flushed at once and the answer held open;
  /// - a POST is answered with its body;
  /// - a WebSocket's handshake is taken, and each message sent back.
  static Future<LoopbackPage> serve(
    Map<String, String> files, {
    required InternetAddress at,
    Map<String, String> events = const {},
    SecurityContext? secure,
  }) async {
    final server = secure == null
        ? await HttpServer.bind(at, 0)
        : await HttpServer.bindSecure(at, 0, secure);
    final page = LoopbackPage._(server, [], []);
    server.listen((request) async {
      page.asked.add(request.uri.path);
      page.browsers.add(
        request.headers[HttpHeaders.userAgentHeader]?.join(', '),
      );
      final path = request.uri.path;
      final response = request.response;
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        final socket = await WebSocketTransformer.upgrade(request);
        socket.listen(socket.add);
        return;
      }
      if (request.method == 'POST') {
        final body = await request.expand((chunk) => chunk).toList();
        response
          ..contentLength = body.length
          ..add(body);
        return response.close();
      }
      if (events[path] case final event?) {
        response
          ..bufferOutput = false
          ..headers.contentType = ContentType('text', 'event-stream')
          ..write(event);
        return response.flush();
      }
      final file = files[path];
      final bytes = utf8.encode(file ?? '');
      if (file != null &&
          request.headers.value(HttpHeaders.ifNoneMatchHeader) == etag) {
        final socket = await response.detachSocket(writeHeaders: false);
        socket.write(
          'HTTP/1.1 304 Not Modified\r\n'
          'ETag: $etag\r\n'
          'Content-Length: ${bytes.length}\r\n'
          'Connection: close\r\n\r\n',
        );
        return socket.close();
      }
      response
        ..statusCode = file == null ? HttpStatus.notFound : HttpStatus.ok
        ..contentLength = bytes.length;
      if (file != null) response.headers.set(HttpHeaders.etagHeader, etag);
      response.add(bytes);
      await response.close();
    });
    return page;
  }

  Future<void> close() => _server.close(force: true);
}

/// What a request was answered: its status, its `Proxy-Authenticate`
/// header's value, and its body.
typedef Answer = ({int status, String? challenge, String body});

/// The value of `Proxy-Authorization` that carries [token], as the
/// phone's web view sends it once asked: Basic's, [token] its password.
String proxyKey(String token) =>
    'Basic ${base64.encode(utf8.encode('ruddr:$token'))}';

/// Asks for [address] through the proxy on 127.0.0.1's [proxyPort], as the
/// phone's web view does: with no key first, then, when the proxy asks for
/// one, with [token] as its password, when it's given.
Future<Answer> throughProxy(
  int proxyPort,
  String address, {
  String? token,
}) async {
  final client = HttpClient()
    ..findProxy = ((_) => 'PROXY 127.0.0.1:$proxyPort');
  if (token != null) {
    client.authenticateProxy = (host, port, scheme, realm) async {
      client.addProxyCredentials(
        host,
        port,
        realm ?? '',
        HttpClientBasicCredentials('ruddr', token),
      );
      return true;
    };
  }
  try {
    final response = await (await client.getUrl(Uri.parse(address))).close();
    return (
      status: response.statusCode,
      challenge: response.headers.value(HttpHeaders.proxyAuthenticateHeader),
      body: await utf8.decodeStream(response),
    );
  } finally {
    client.close(force: true);
  }
}

/// Sends [method] for [address] through the proxy on 127.0.0.1's
/// [proxyPort] with [key] as its `Proxy-Authorization` from the first, and
/// [body] when given, and [headers]: what it was answered.
Future<Answer> keyedThroughProxy(
  int proxyPort,
  String address, {
  required String key,
  String method = 'GET',
  String? body,
  Map<String, String> headers = const {},
}) async {
  final client = HttpClient()
    ..findProxy = ((_) => 'PROXY 127.0.0.1:$proxyPort');
  try {
    final request = await client.openUrl(method, Uri.parse(address));
    request.headers.set(HttpHeaders.proxyAuthorizationHeader, key);
    headers.forEach(request.headers.set);
    if (body != null) {
      final bytes = utf8.encode(body);
      request
        ..contentLength = bytes.length
        ..add(bytes);
    }
    final response = await request.close();
    return (
      status: response.statusCode,
      challenge: response.headers.value(HttpHeaders.proxyAuthenticateHeader),
      body: await utf8.decodeStream(response),
    );
  } finally {
    client.close(force: true);
  }
}

/// The first part of what [address] answers through the proxy on
/// 127.0.0.1's [proxyPort], with [token] as its key, while the answer is
/// still open, as a page's live reload reads its server-sent events.
Future<String> firstPartThroughProxy(
  int proxyPort,
  String address, {
  required String token,
}) async {
  final client = HttpClient()
    ..findProxy = ((_) => 'PROXY 127.0.0.1:$proxyPort');
  Future<String> firstPart() async {
    final request = await client.getUrl(Uri.parse(address));
    request.headers.set(HttpHeaders.proxyAuthorizationHeader, proxyKey(token));
    final response = await request.close();
    return utf8.decoder.bind(response).first;
  }

  try {
    return await untilDone(
      firstPart(),
      'the first part of $address\'s answer',
    );
  } finally {
    client.close(force: true);
  }
}

/// Asks the proxy on 127.0.0.1's [proxyPort] for itself, with [token] as
/// its key, as the app does to see that the tailnet reaches it.
Future<Answer> askingTheProxy(int proxyPort, {required String token}) async {
  final client = HttpClient();
  try {
    final request = await client.get('127.0.0.1', proxyPort, '/');
    request.headers.set(HttpHeaders.proxyAuthorizationHeader, proxyKey(token));
    final response = await request.close();
    return (
      status: response.statusCode,
      challenge: response.headers.value(HttpHeaders.proxyAuthenticateHeader),
      body: await utf8.decodeStream(response),
    );
  } finally {
    client.close(force: true);
  }
}

/// Opens a tunnel to [target], a `host:port`, through the proxy on
/// 127.0.0.1's [proxyPort], with [token] as its key, as a live reload's
/// WebSocket and all an iPhone sends do, then asks for [path] through it, with
/// [headers] besides: the first line the proxy answered the tunnel with, and
/// the status and the body of what came back through it. With [inTwo], the
/// request's head goes in two pieces, the second once the proxy has answered
/// another caller since the first came.
Future<({String tunnel, int status, String body})> throughTunnel(
  int proxyPort,
  String target,
  String path, {
  required String token,
  Map<String, String> headers = const {},
  bool inTwo = false,
}) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  final received = <int>[];
  final ended = Completer<void>();
  final opened = Completer<void>();
  socket.listen(
    (bytes) {
      received.addAll(bytes);
      if (!opened.isCompleted && latin1.decode(received).contains('\r\n\r\n')) {
        opened.complete();
      }
    },
    onDone: () {
      if (!opened.isCompleted) opened.complete();
      ended.complete();
    },
    onError: (Object _) {},
  );
  socket.write(
    'CONNECT $target HTTP/1.1\r\n'
    'Host: $target\r\n'
    'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
  );
  await opened.future;
  final head = latin1.decode(received);
  final tunnel = head.substring(0, head.indexOf('\r\n'));
  received.clear();
  socket.write('GET $path HTTP/1.1\r\nHo');
  if (inTwo) {
    await socket.flush();
    await askingTheProxy(proxyPort, token: token);
  }
  socket.write(
    [
      'st: $target',
      for (final MapEntry(:key, :value) in {
        'Connection': 'close',
        ...headers,
      }.entries)
        '$key: $value',
      '\r\n',
    ].join('\r\n'),
  );
  await ended.future;
  socket.destroy();
  final answer = utf8.decode(received);
  return (
    tunnel: tunnel,
    status: int.parse(answer.split(' ')[1]),
    body: answer.substring(answer.indexOf('\r\n\r\n') + 4),
  );
}

/// A client whose requests all go through one tunnel to [target], a
/// `host:port`, through the proxy on 127.0.0.1's [proxyPort], with [token] as
/// its key, as a browser sends one after another down the tunnel it holds: one
/// that would open a second fails.
Future<HttpClient> clientInTunnel(
  int proxyPort,
  String target, {
  required String token,
}) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  socket.write(
    'CONNECT $target HTTP/1.1\r\n'
    'Host: $target\r\n'
    'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
  );
  final incoming = StreamIterator<Uint8List>(socket);
  // It answers with a head alone, and nothing more until it's asked.
  var head = '';
  while (!head.endsWith('\r\n\r\n')) {
    if (!await untilDone(incoming.moveNext(), 'the tunnel to open')) {
      throw StateError('the proxy ended the connection, no tunnel open');
    }
    head += latin1.decode(incoming.current);
  }
  Stream<Uint8List> rest() async* {
    while (await incoming.moveNext()) {
      yield incoming.current;
    }
  }

  Socket? tunnel = SocketBringing(socket, rest());
  return HttpClient()
    ..connectionFactory = (_, _, _) async {
      final held = tunnel ?? (throw StateError('the tunnel is in use'));
      tunnel = null;
      return ConnectionTask.fromSocket(Future.value(held), held.destroy);
    };
}

/// Opens a tunnel to [target], a `host:port`, through the proxy on
/// 127.0.0.1's [proxyPort], with [token] as its key, then a WebSocket at
/// [path] through it, as a page's live reload does, and sends [message]
/// once its handshake is answered: the first line of the tunnel's answer
/// and of the handshake's, and the first message that came back. Its
/// frames are written and read by hand, one short text frame each way
/// (RFC 6455, 5.2).
Future<({String tunnel, String handshake, String echoed})>
webSocketThroughTunnel(
  int proxyPort,
  String target,
  String path,
  String message, {
  required String token,
}) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  final received = <int>[];
  // The first line of each head that came, the tunnel's then the
  // handshake's, each taken off what came.
  final heads = <String>[];
  final tunnelled = Completer<void>();
  final answered = Completer<void>();
  final framed = Completer<String>();
  void take() {
    for (final waiting in [tunnelled, answered]) {
      if (waiting.isCompleted) continue;
      final text = latin1.decode(received);
      final end = text.indexOf('\r\n\r\n');
      if (end < 0) return;
      heads.add(text.substring(0, text.indexOf('\r\n')));
      received.removeRange(0, end + 4);
      waiting.complete();
    }
    if (!framed.isCompleted &&
        received.length >= 2 &&
        received.length >= 2 + received[1]) {
      framed.complete(utf8.decode(received.sublist(2, 2 + received[1])));
    }
  }

  socket.listen((bytes) {
    received.addAll(bytes);
    take();
  }, onError: (Object _) {});
  try {
    socket.write(
      'CONNECT $target HTTP/1.1\r\n'
      'Host: $target\r\n'
      'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
    );
    await untilDone(tunnelled.future, 'the tunnel to open');
    socket.write(
      'GET $path HTTP/1.1\r\n'
      'Host: $target\r\n'
      'Upgrade: websocket\r\n'
      'Connection: Upgrade\r\n'
      'Sec-WebSocket-Key: ${base64.encode(List.filled(16, 7))}\r\n'
      'Sec-WebSocket-Version: 13\r\n\r\n',
    );
    await untilDone(answered.future, 'the WebSocket\'s handshake answered');
    const mask = [1, 2, 3, 4];
    final payload = utf8.encode(message);
    socket.add([
      0x81,
      0x80 | payload.length,
      ...mask,
      for (final (at, byte) in payload.indexed) byte ^ mask[at % 4],
    ]);
    final echoed = await untilDone(framed.future, 'the message to come back');
    return (tunnel: heads.first, handshake: heads.last, echoed: echoed);
  } finally {
    socket.destroy();
  }
}

/// Asks the proxy on 127.0.0.1's [proxyPort] for a tunnel to [target], as
/// written, with [key] as its `Proxy-Authorization` when it's given, and
/// reads what it answers until it ends the connection, as it does once it
/// refuses one.
Future<Answer> tunnelAnswer(
  int proxyPort,
  String target, {
  String? key,
}) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  try {
    socket.write(
      'CONNECT $target HTTP/1.1\r\n'
      'Host: $target\r\n'
      '${key == null ? '' : 'Proxy-Authorization: $key\r\n'}\r\n',
    );
    final text = utf8.decode(
      await untilDone(
        socket.fold(<int>[], (all, bytes) => all..addAll(bytes)),
        'the proxy to end the connection',
      ),
    );
    final end = text.indexOf('\r\n\r\n');
    if (end < 0) {
      throw StateError('the proxy ended the connection with no answer');
    }
    final head = text.substring(0, end).split('\r\n');
    return (
      status: int.parse(head.first.split(' ')[1]),
      challenge: [
        for (final line in head.skip(1))
          if (line.toLowerCase().startsWith('proxy-authenticate:'))
            line.substring(line.indexOf(':') + 1).trim(),
      ].singleOrNull,
      body: text.substring(end + 4),
    );
  } finally {
    socket.destroy();
  }
}

/// Asks for [address], an `https://` one, through the proxy on
/// 127.0.0.1's [proxyPort], as a web view does: in a tunnel, asked for
/// with [token] as its key, then over TLS, trusting [trusting]'s
/// certificates alone.
Future<Answer> httpsThroughProxy(
  int proxyPort,
  String address, {
  required String token,
  required SecurityContext trusting,
}) async {
  final client = HttpClient(context: trusting)
    ..findProxy = ((_) => 'PROXY ruddr:$token@127.0.0.1:$proxyPort');
  try {
    final response = await (await client.getUrl(Uri.parse(address))).close();
    return (
      status: response.statusCode,
      challenge: response.headers.value(HttpHeaders.proxyAuthenticateHeader),
      body: await utf8.decodeStream(response),
    );
  } finally {
    client.close(force: true);
  }
}

/// On one connection to the proxy on 127.0.0.1's [proxyPort], with
/// [token] as each request's key: asks for [address] and reads its whole
/// answer, keeping the connection, as a web view keeps it for its next
/// request, then opens a tunnel to [target] on it and asks for [path]
/// through the tunnel. Returns the first line the proxy answered the
/// tunnel with, and the body of what came back through it.
Future<({String tunnel, String body})> tunnelAfterRequest(
  int proxyPort,
  String address,
  String target,
  String path, {
  required String token,
}) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  final received = <int>[];
  var closed = false;
  var came = Completer<void>();
  void wake() {
    came.complete();
    came = Completer<void>();
  }

  socket.listen(
    (bytes) {
      received.addAll(bytes);
      wake();
    },
    onDone: () {
      closed = true;
      wake();
    },
    onError: (Object _) {},
  );
  Future<String> readUntil(bool Function(String text) holds, String what) {
    return untilDone(() async {
      while (true) {
        final text = utf8.decode(received);
        if (holds(text)) return text;
        if (closed) {
          throw StateError('the proxy ended the connection before $what');
        }
        await came.future;
      }
    }(), what);
  }

  try {
    socket.write(
      'GET $address HTTP/1.1\r\n'
      'Host: $target\r\n'
      'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
    );
    await readUntil((text) {
      final end = text.indexOf('\r\n\r\n');
      final length = RegExp(
        r'^content-length:\s*(\d+)\s*$',
        caseSensitive: false,
        multiLine: true,
      ).firstMatch(end < 0 ? '' : text.substring(0, end));
      return length != null &&
          text.length - end - 4 >= int.parse(length.group(1)!);
    }, 'the answer to $address');
    received.clear();
    socket.write(
      'CONNECT $target HTTP/1.1\r\n'
      'Host: $target\r\n'
      'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
    );
    final head = await readUntil(
      (text) => text.contains('\r\n\r\n'),
      'the tunnel to open',
    );
    final tunnel = head.substring(0, head.indexOf('\r\n'));
    received.clear();
    socket.write(
      'GET $path HTTP/1.1\r\n'
      'Host: $target\r\n'
      'Connection: close\r\n\r\n',
    );
    final answer = await readUntil((_) => closed, 'the answer to $path');
    return (
      tunnel: tunnel,
      body: answer.substring(answer.indexOf('\r\n\r\n') + 4),
    );
  } finally {
    socket.destroy();
  }
}

/// Sends [head] to the proxy on 127.0.0.1's [proxyPort] as the start of a
/// request, and reads what comes back until the proxy ends the
/// connection.
Future<List<int>> answerToHead(int proxyPort, List<int> head) async {
  final socket = await Socket.connect('127.0.0.1', proxyPort);
  // The proxy may end the connection while the head is still being
  // written, which the write then fails on.
  unawaited(socket.done.then((_) {}, onError: (Object _) {}));
  try {
    final answer = socket
        .handleError((Object _) {})
        .fold(<int>[], (all, bytes) => all..addAll(bytes));
    socket.add(head);
    return await untilDone(answer, 'the proxy to end the connection');
  } finally {
    socket.destroy();
  }
}

/// A certificate for the IP address [ip] and its key, as PEM, made by
/// openssl for this run: what a page serves TLS with, and a client
/// trusts alone.
Future<({List<int> chain, List<int> key})> certificateFor(String ip) async {
  final folder = await Directory.systemTemp.createTemp('ruddr-proxy-tls-');
  try {
    final made = await Process.run('openssl', [
      'req',
      '-x509',
      '-newkey',
      'ec',
      '-pkeyopt',
      'ec_paramgen_curve:prime256v1',
      '-nodes',
      '-keyout',
      '${folder.path}/key.pem',
      '-out',
      '${folder.path}/cert.pem',
      '-days',
      '1',
      '-subj',
      '/CN=$ip',
      '-addext',
      'subjectAltName=IP:$ip',
    ]);
    if (made.exitCode != 0) throw StateError('openssl: ${made.stderr}');
    return (
      chain: await File('${folder.path}/cert.pem').readAsBytes(),
      key: await File('${folder.path}/key.pem').readAsBytes(),
    );
  } finally {
    await folder.delete(recursive: true);
  }
}
