import 'dart:async';
import 'dart:io' show stderr;
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import 'loopback.dart';
import 'open_streams.dart';
import 'reads_aside.dart' show ReadsOver;
import 'timing/call_timing.dart';

/// One of the servers Ruddr answers on, the API's or the Wi-Fi listener's
/// (S955; SPEC §15): Serverpod's own [over], its endpoints and its database,
/// behind a door that answers Ruddr's own programs, and no web page.
///
/// A page open in a browser on this machine calls it from a loopback address,
/// as your own app does, so what SPEC §15 takes from this machine with no
/// token was any site's to ask. The door stands before all else a server does
/// with a request, a page's `OPTIONS` and its WebSocket among them: one that
/// isn't let in ([refusalAtDoor]) is answered 403, and reaches no endpoint.
base class OwnServer extends Server {
  OwnServer(
    this.over, {
    int? port,
    String? name,
    EndpointDispatch? endpoints,
    this.pinned = false,
    this.isPaired,
    this.drains,
    this.secure,
  }) : super(
         serverpod: over.serverpod,
         serverId: over.serverId,
         port: port ?? over.port,
         serializationManager: over.serializationManager,
         databasePoolManager: null,
         passwords: over.passwords,
         runMode: over.runMode,
         name: name ?? over.name,
         caches: over.caches,
         whitelistedExternalCalls: over.whitelistedExternalCalls,
         endpoints: endpoints ?? over.endpoints,
         httpResponseHeaders: over.httpResponseHeaders,
         httpOptionsResponseHeaders: over.httpOptionsResponseHeaders,
       );

  /// The server it answers as, whose database is its own.
  final Server over;

  /// Whether its callers know it by its certificate's key alone, as a phone
  /// does the Wi-Fi listener: it answers to whatever name your network or you
  /// gave this machine, as one you type on your phone (A571). No browser
  /// takes that certificate, so a name made to lead here brings it none.
  final bool pinned;

  /// Whether a paired app holds a token. Where it's given, as on the Wi-Fi
  /// listener, a call of more than [mostUnpaired] bytes needs one that does,
  /// and is refused with none of its body kept (S960): Serverpod reads a body
  /// whole, up to 64 MB of it, before its endpoint's gate asks who calls, so
  /// anybody on your network could fill the server's memory with a few dozen.
  final Future<bool> Function(String token)? isPaired;

  /// Where it listens and with which certificate, as the Wi-Fi listener; none,
  /// and it's on 127.0.0.1, in plain http.
  final SecureBind? secure;

  /// The most a call carries with no paired app's token, where [isPaired] asks
  /// for one: far more than a claim with a code does.
  static const mostUnpaired = 16 * 1024;

  /// What a stop has written beside the calls under way, while all of the server
  /// still stands (S983); nothing without it.
  final Future<void> Function()? drains;

  @override
  Database createDatabase(Session session) => over.createDatabase(session);

  /// The streams open to it since it started, which a stop ends.
  var _streams = OpenStreams();

  /// Starts it on 127.0.0.1, or where [secure] says, in https.
  @override
  Future<bool> start({
    required AuthenticationHandler authenticationHandler,
  }) => onLoopbackOnly(
    () => super.start(authenticationHandler: authenticationHandler),
    secure: secure,
    // Serverpod may stop it for a while, and start it again.
    over: (_streams = OpenStreams()).keep,
  );

  /// How long a stop waits for the devices with a stream open here to answer its
  /// goodbye (S968): one there does at once.
  static const goodbyesWithin = Duration(seconds: 1);

  /// Serverpod wraps all it routes in what's used first, its own headers and
  /// its answer to an `OPTIONS` before ours ([addMiddleware]), so the door is
  /// used before them. What's used after them is inside its report of what a
  /// call throws.
  @override
  void injectIn(RelicRouter router) {
    router
      ..use('/', _door)
      ..use('/', _streamsKept);
    super.injectIn(router);
    router.use('/', _cutRead);
  }

  /// How long a stop waits for the calls and the streams under way, and for what
  /// it writes beside them ([drains]; S983).
  static const callsEndWithin = Duration(seconds: 6);

  /// Serverpod waits for each call under way for as long as it takes, and only
  /// then has the rest of the server end. One may wait for minutes, as an
  /// agent's compact, a fetch or a long read of a transcript does, so it's let
  /// go of after [callsEndWithin], and its caller asks again.
  ///
  /// It says goodbye on every open stream at once, and waits for each device to
  /// answer. One that lost its network, or sleeps, answers none: they have
  /// [goodbyesWithin] in all, and then the streams left are ended (S968). Relic,
  /// under Serverpod, has a limit to set, `grace`, but Serverpod gives it none,
  /// it would end the calls under way too, and dart:io would still hold a silent
  /// stream for its 5 s.
  @override
  Future<void> shutdown() {
    final streams = _streams;
    final goodbyes = Timer(goodbyesWithin, streams.end);
    return Future.wait<void>([
      super.shutdown().whenComplete(goodbyes.cancel),
      ?drains?.call(),
    ]).timeout(
      callsEndWithin,
      onTimeout: () {
        final calls = [...CallTiming.underWay]..sort();
        stderr.writeln(
          'server: its stop waits no longer for ${calls.isEmpty ? 'a stream, or a write' : calls.join(', ')}',
        );
        return const [];
      },
    );
  }

  /// Why it refused, each once, as its log says it: enough to see that it
  /// was one of ours, and never a page's to fill.
  final _said = <String>{};
  static const _saidAtMost = 50;

  /// Has each stream's connection known as its own ([OpenStreams.opens]).
  Handler _streamsKept(Handler next) => (request) {
    Result kept(Result result) =>
        result is WebSocketUpgrade ? _streams.opens(request, result) : result;
    final answer = next(request);
    return answer is Future<Result> ? answer.then(kept) : kept(answer);
  };

  /// Answers a call whose read the server's stop cut as Serverpod answers any
  /// error, but for its log ([endWithReads]; S968).
  Handler _cutRead(Handler next) => (request) async {
    try {
      return await next(request);
    } on ReadsOver {
      return Response.internalServerError();
    }
  };

  Handler _door(Handler next) => (request) {
    final why = refusalAtDoor(request, anyName: pinned);
    if (why != null) {
      _say(why);
      return Response.forbidden(
        body: Body.fromString('Ruddr answers its own apps, and no web page.'),
      );
    }
    final isPaired = this.isPaired;
    return isPaired == null || request.method != Method.post
        ? next(request)
        : _carried(request, next, isPaired);
  };

  /// [request], a call, as [next] answers it, where it carries no more than
  /// [mostUnpaired] bytes or a paired app's token comes with it; else refused,
  /// its body dropped as it comes, since Dart's server answers no call before
  /// its body ended. One that doesn't say how much it carries, as sent in
  /// parts, is kept no further than that ([_upTo]).
  Future<Result> _carried(
    Request request,
    Handler next,
    Future<bool> Function(String token) isPaired,
  ) async {
    final length = request.body.contentLength;
    if (length != null && length <= mostUnpaired) return next(request);
    final token = _tokenOf(request);
    if (token != null && await isPaired(token)) return next(request);
    if (length == null) {
      return next(
        request.copyWith(
          body: Body.fromDataStream(_upTo(mostUnpaired, request.read())),
        ),
      );
    }
    _say('a call of more than $mostUnpaired bytes with no paired app\'s token');
    return Response.unauthorized(
      body: Body.fromString('A paired app\'s token is needed for so much.'),
    );
  }

  /// [body], failing as too large once it ended, where it's of more than
  /// [most] bytes: what comes past them is dropped. One left before its end, as
  /// [Request.read]'s bound leaves it, has Dart's server end the connection, and
  /// whoever called never hears why.
  static Stream<Uint8List> _upTo(int most, Stream<Uint8List> body) async* {
    var length = 0;
    await for (final part in body) {
      length += part.length;
      if (length <= most) yield part;
    }
    if (length > most) throw MaxBodySizeExceeded(most);
  }

  /// The token that comes with [request], as Serverpod reads it; null for
  /// none, or one that can't be read.
  static String? _tokenOf(Request request) {
    try {
      return unwrapAuthHeaderValue(
        request.headers['authorization']?.firstOrNull,
      );
    } on FormatException {
      return null;
    }
  }

  void _say(String why) {
    if (_said.length < _saidAtMost && _said.add(why)) {
      stderr.writeln('door: refused $why');
    }
  }
}

/// Why [request] is none of Ruddr's own programs', as the log says it after
/// "refused"; null for one of theirs. They're dart:io's clients, which call
/// by POST and send neither of a browser's headers:
///
/// - **What a browser says of a page's request:** its `Origin`, or a
///   `Sec-Fetch-` header, whatever they say.
/// - **A call by anything but POST**, a picture's reading aside
///   ([_answersGet]). Serverpod takes a call from a `GET`'s own address too,
///   and there a browser may name neither: a page can send its tab to
///   `0.0.0.0`, or a browser from before 2023 load a picture. On a `POST` each
///   names the page.
/// - **A `Host` that isn't this machine's** ([isOwnHost]): a site's name can
///   be made to lead here (DNS rebinding), and its page's calls are then its
///   own site's, to the browser. With [anyName], every one is let in.
String? refusalAtDoor(Request request, {bool anyName = false}) {
  final headers = request.headers;
  if (headers['origin'] case final origin?) {
    return 'a web page\'s call, of ${_short(origin.join(', '))}';
  }
  if (headers.names.any((name) => name.lower.startsWith('sec-fetch-'))) {
    return 'a browser\'s call';
  }
  final path = request.url.path;
  if (request.method != Method.post &&
      !(request.method == Method.get && _answersGet.contains(path))) {
    final method = request.method.name.toUpperCase();
    return 'a $method of ${_short(path)}, where a call is a POST';
  }
  if (anyName) return null;
  if (headers['host'] case final hosts? when !hosts.every(isOwnHost)) {
    return 'a call to ${_short(hosts.join(', '))}, no name of this computer\'s';
  }
  return null;
}

/// What a `GET` asks for: whether the server is up, as a script does; the
/// streams' WebSocket; and a picture as its own bytes (S795), which changes
/// nothing and takes a paired app's token. A server from before that call
/// says it has none, and the app asks it the older way.
const _answersGet = {'/', '/readyz', '/v1/websocket', '/pictureBytes/read'};

/// [text], what a caller sent, no longer than a log's line takes.
String _short(String text) =>
    text.length <= 80 ? text : '${text.substring(0, 80)}…';

/// Whether [host], a request's `Host` on the API's port, its port with it or
/// not, is this machine's own, as Ruddr's programs write it and no other way:
///
/// - `localhost`, as your desktop's app and the agents' `ruddr` name it,
///   `127.0.0.1` and `[::1]`. Other figures lead here too, as `0.0.0.0`, for
///   which a browser doesn't say what it does for these;
/// - `10.0.2.2`, by which an Android emulator's app calls the computer it
///   runs on;
/// - this machine on your tailnet, as `tailscale serve` passes its name on, or
///   its address there, in 100.64.0.0/10: in WSL the server knows neither.
///   Tailscale alone answers for the names under `ts.net`, each with a machine
///   of a tailnet, so none can be made to lead here.
bool isOwnHost(String host) {
  final name = host.replaceFirst(_port, '').toLowerCase();
  return _own.contains(name) ||
      name.endsWith('.ts.net') ||
      _tailnetAddress.hasMatch(name);
}

const _own = {'localhost', '127.0.0.1', '[::1]', '10.0.2.2'};

/// The port that may end a `Host`.
final _port = RegExp(r':[0-9]+$');

/// An address in 100.64.0.0/10, a tailnet's, in its four figures.
final _tailnetAddress = RegExp(
  r'^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])(\.[0-9]{1,3}){2}$',
);
