import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../hc/support/waits.dart';

/// A page a dev server serves on 127.0.0.1 alone (S375), as one bound
/// there answers the desktop: each of its files by its absolute path, and
/// the paths it was asked for, in the order they came.
final class LoopbackPage {
  LoopbackPage._(this._server, this.asked);

  final HttpServer _server;

  /// The paths it was asked for, in the order they came.
  final List<String> asked;

  /// The port it serves on.
  int get port => _server.port;

  /// The entity tag of each of its files.
  static const etag = '"v1"';

  /// Serves [files], each by its absolute path, on a free port of
  /// 127.0.0.1, tagged [etag]; a path it doesn't hold is answered 404.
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
    Map<String, String> events = const {},
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final page = LoopbackPage._(server, []);
    server.listen((request) async {
      page.asked.add(request.uri.path);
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

/// Opens a tunnel to localhost's [port] through the proxy on 127.0.0.1's
/// [proxyPort], with [token] as its key, as a live reload's WebSocket
/// does, then asks for [path] through it: the first line the proxy
/// answered the tunnel with, and the body of what came back through it.
Future<({String tunnel, String body})> throughTunnel(
  int proxyPort,
  int port,
  String path, {
  required String token,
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
    'CONNECT localhost:$port HTTP/1.1\r\n'
    'Host: localhost:$port\r\n'
    'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
  );
  await opened.future;
  final head = latin1.decode(received);
  final tunnel = head.substring(0, head.indexOf('\r\n'));
  received.clear();
  socket.write(
    'GET $path HTTP/1.1\r\n'
    'Host: localhost:$port\r\n'
    'Connection: close\r\n\r\n',
  );
  await ended.future;
  socket.destroy();
  final answer = utf8.decode(received);
  return (
    tunnel: tunnel,
    body: answer.substring(answer.indexOf('\r\n\r\n') + 4),
  );
}

/// Opens a tunnel to localhost's [port] through the proxy on 127.0.0.1's
/// [proxyPort], with [token] as its key, then a WebSocket at [path]
/// through it, as a page's live reload does, and sends [message] once its
/// handshake is answered: the first line of that answer, and the first
/// message that came back. Its frames are written and read by hand, one
/// short text frame each way (RFC 6455, 5.2).
Future<({String handshake, String echoed})> webSocketThroughTunnel(
  int proxyPort,
  int port,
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
      'CONNECT localhost:$port HTTP/1.1\r\n'
      'Host: localhost:$port\r\n'
      'Proxy-Authorization: ${proxyKey(token)}\r\n\r\n',
    );
    await untilDone(tunnelled.future, 'the tunnel to open');
    socket.write(
      'GET $path HTTP/1.1\r\n'
      'Host: localhost:$port\r\n'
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
    return (handshake: heads.last, echoed: echoed);
  } finally {
    socket.destroy();
  }
}
