import 'dart:async';
import 'dart:io';

/// A reverse proxy in front of a server on this machine, for the server's
/// reach (S446; SPEC §15): it takes calls and streams on 127.0.0.1, as a
/// proxy's reach the server from there, and adds to each the headers it
/// was started with, as a proxy says what it forwards. A stream's upgrade
/// goes through as the server answers it, compressed or not (S622).
final class ProxyStandIn {
  ProxyStandIn._(this._server, this._client, this._adds);

  final HttpServer _server;
  final HttpClient _client;
  final Map<String, String> Function(HttpRequest request) _adds;

  /// The tailnet address each call `tailscale serve` forwards comes from.
  static const tailnetAddress = '100.64.0.7';

  /// The port it listens on.
  int get port => _server.port;

  /// `tailscale serve` in front of the server on 127.0.0.1's [target]
  /// port, as SPEC §14 sets it: it adds `X-Forwarded-Host`, the host the
  /// call named, and `X-Forwarded-For`, the tailnet address it came from
  /// (Tailscale 1.104.6, ipn/ipnlocal/serve.go, addProxyForwardedHeaders).
  static Future<ProxyStandIn> tailscaleServe(int target) => _start(
    target,
    (request) => {
      'x-forwarded-host': request.headers.host ?? '127.0.0.1',
      'x-forwarded-for': tailnetAddress,
    },
  );

  /// A proxy that says what it forwards with the standard `Forwarded`
  /// header alone (RFC 7239), in front of [target].
  static Future<ProxyStandIn> forwarded(int target) =>
      _start(target, (_) => {'forwarded': 'for=192.0.2.60'});

  static Future<ProxyStandIn> _start(
    int target,
    Map<String, String> Function(HttpRequest request) adds,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    // What the server answers goes on as it came, compressed or not.
    final proxy = ProxyStandIn._(
      server,
      HttpClient()..autoUncompress = false,
      adds,
    );
    server.listen((request) => unawaited(proxy._forward(request, target)));
    return proxy;
  }

  Future<void> close() async {
    await _server.close(force: true);
    _client.close(force: true);
  }

  Future<void> _forward(HttpRequest request, int target) async {
    final added = _adds(request);
    final out = await _client.openUrl(
      request.method,
      Uri.parse('http://127.0.0.1:$target${request.uri}'),
    );
    request.headers.forEach((name, values) {
      if (name == HttpHeaders.hostHeader) return;
      for (final value in values) {
        out.headers.add(name, value);
      }
    });
    added.forEach(out.headers.set);
    await out.addStream(request);
    final answer = await out.close();
    request.response.statusCode = answer.statusCode;
    answer.headers.forEach((name, values) {
      if (name == HttpHeaders.transferEncodingHeader ||
          name == HttpHeaders.contentLengthHeader) {
        return;
      }
      for (final value in values) {
        request.response.headers.add(name, value);
      }
    });
    if (answer.statusCode == HttpStatus.switchingProtocols) {
      // An upgrade's handshake goes on as the server answered it, its
      // extensions among them, then its bytes both ways, unread: as Go's
      // ReverseProxy, `tailscale serve`'s, carries a WebSocket (S622;
      // docs/probes/s526-stream-compression.md, §3).
      request.response.headers.contentLength = 0;
      final server = await answer.detachSocket();
      final caller = await request.response.detachSocket();
      unawaited(_pipe(server, caller));
      unawaited(_pipe(caller, server));
      return;
    }
    await request.response.addStream(answer);
    await request.response.close();
  }

  /// What [from] sends, to [to], until [from] ends, then [to] ended too.
  static Future<void> _pipe(Socket from, Socket to) async {
    try {
      await to.addStream(from);
    } on Object {
      // One end gone: the other goes with it.
    }
    to.destroy();
  }
}
