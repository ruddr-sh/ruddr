/// The connections an app's calls go on (A638), Serverpod's own calls and the
/// pictures' ([PictureCalls]) alike, and how a call ends whose connection is
/// gone. Apart from the client's main library, as it reads `dart:io` and only
/// the app keeps its connections.
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'ruddr_client.dart';

/// How a call ends that its connection left behind: interrupted, and nothing
/// says whether the server took it. It reads as Serverpod's own for a
/// connection that dropped.
final class CallCut extends ServerpodClientNetworkException {
  const CallCut([this.cause])
    : super('The connection it went on is gone, its answer unknown');

  /// What broke the connection; null for one that went quiet.
  final Object? cause;

  @override
  String toString() => cause == null ? message : '$message: $cause';
}

/// A call that finds out by itself whether its connection is gone, as a
/// picture's on its way up does, whose bytes a slow line can hold for longer
/// than any answer takes.
abstract interface class JudgesItself {
  /// The server was heard again on another connection: whether it finds out,
  /// and ends by itself where its own is gone. Else it's cut, as any is.
  bool judges();
}

/// The connections the app's calls go on, whatever each carries and wherever
/// the server is.
///
/// A connection that breaks ends its call by itself, and one that goes quiet,
/// as the network under it changes, says nothing: its call waits out
/// Serverpod's 20 s, and so does the next, which goes on the same one. So who
/// hears the server by itself, as the app's streams do, says when the
/// connections there are may be gone ([leaves]), from where on each call goes
/// on a new one; and once the server is heard again ([endsLeft]), each call
/// still on one from before ends, as [CallCut]. Those that stand by then go on:
/// one on a connection opened since, or whose answer brought bytes since. One
/// that never had its connection opens another, as nothing of it went.
///
/// As the server is found nearer ([moves]), the way there was may work still,
/// which nothing says. So what goes again by itself ([goesAgain]) goes there at
/// once, and what doesn't has its own answer, or its own time.
final class CallConnections extends http.BaseClient {
  CallConnections({HttpClient Function() connect = _plain})
    : _connect = connect;

  static HttpClient _plain() => HttpClient()..connectionTimeout = callWithin;

  /// How long Serverpod gives a call.
  static const callWithin = Duration(seconds: 20);

  /// How long a read that was cut asks again: as long as the app hears nothing
  /// of its server before it says so.
  static const readWithin = Duration(seconds: 10);

  final HttpClient Function() _connect;

  /// The connections opened since the last were left.
  late var _now = _Stretch(_connect);

  /// The calls on their way.
  final _going = <_Going>{};

  /// How many times the connections there were have been left.
  var _lefts = 0;

  /// How many times the server was heard again ([endsLeft]), and what the
  /// next one completes.
  var _backs = 0;
  var _back = Completer<void>();

  /// Whether it was [close]d: nothing goes any more.
  var _closed = false;

  /// The same connections for a client that closes its own once it's done with
  /// them: they stay.
  late final http.Client shared = _Shared(this);

  /// The connections there are may be gone: each call goes on a new one from
  /// now on, and those on their way stay on theirs.
  void leaves() {
    _lefts++;
    for (final way in _going) {
      way.heard = false;
    }
    if (!_now.used) return;
    final before = _now;
    _now = _Stretch(_connect);
    before.leave();
  }

  /// The server is heard again on another connection: each call on one that was
  /// left ends, but for one that stands.
  void endsLeft() {
    for (final way in [..._going]) {
      way.judged();
    }
    _backs++;
    final was = _back;
    _back = Completer<void>();
    was.complete();
  }

  /// The server is found nearer, by a way of its own: each call on its way that
  /// goes again by itself ends, to go by that one, and no other is ended from
  /// here on.
  void moves() {
    leaves();
    for (final way in [..._going]) {
      way.again ? way.cut() : way.stays = true;
    }
  }

  /// The server is found elsewhere, nothing answering where it was: each call
  /// on its way ends, but for one that stays where it went ([moves]).
  void cutsAll() {
    leaves();
    for (final way in [..._going]) {
      if (!way.stays) way.cut();
    }
  }

  /// Gives [call], whose connection ends with it, however it does: one given up
  /// on, as after Serverpod's 20 s, would hold it for as long as the server says
  /// nothing.
  static Future<T> whileAwaited<T>(Future<T> Function() call) async {
    final wait = _Wait();
    try {
      return await runZoned(call, zoneValues: {_Wait: wait});
    } finally {
      wait.ends();
    }
  }

  /// Gives [call], which who makes it makes again by itself once it's cut, as a
  /// read, a box's save, a picture or a send that the server takes once: so it
  /// ends as the server is found nearer ([moves]).
  static Future<T> goesAgain<T>(Future<T> Function() call) async {
    final again = _Again();
    try {
      return await runZoned(call, zoneValues: {_Again: again});
    } finally {
      again.ended = true;
    }
  }

  /// What [ask] gives, a call that changes nothing: cut on its way, it asks
  /// again, at once, and where that fails too, as when the server restarts,
  /// each time it's heard again or a while passed, for [readWithin]. One that
  /// never reached the server fails as it does.
  Future<T> reads<T>(Future<T> Function() ask) async {
    Stopwatch? cut;
    var pause = Duration.zero;
    while (true) {
      final (backs, back) = (_backs, _back.future);
      try {
        return await goesAgain(ask);
      } on ServerpodClientNetworkException catch (error) {
        if (_closed || cut == null && error is! CallCut) rethrow;
        if (backs != _backs) {
          (cut, pause) = (Stopwatch()..start(), Duration.zero);
          continue;
        }
        cut ??= Stopwatch()..start();
        if (cut.elapsed + pause > readWithin) rethrow;
      }
      if (pause > Duration.zero) {
        await Future.any([back, Future<void>.delayed(pause)]);
        if (_closed) throw const CallCut();
      }
      pause = pause == Duration.zero
          ? const Duration(milliseconds: 250)
          : pause < const Duration(seconds: 4)
          ? pause * 2
          : pause;
    }
  }

  /// What [call] gives, which goes on a connection of its own, as on another
  /// thread, and ends as those here do once it's left.
  Future<T> apart<T>(Future<T> Function() call) async {
    final going = _Apart(this);
    _going.add(going);
    try {
      return await Future.any([call(), going._cut.future]);
    } finally {
      _going.remove(going);
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (_closed) {
      return Future.error(
        http.ClientException('The connections are closed', request.url),
      );
    }
    final way = _Way(this, request);
    _going.add(way);
    return way.goes();
  }

  /// Ends the connections, and each call on its way with them.
  @override
  void close() {
    if (_closed) return;
    _closed = true;
    for (final way in [..._going]) {
      way.cut();
    }
    _now.leave();
  }
}

/// [CallConnections.shared].
final class _Shared extends http.BaseClient {
  _Shared(this._connections);

  final CallConnections _connections;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _connections.send(request);

  @override
  void close() {}
}

/// The connections opened from one time they may have gone to the next, which
/// one HttpClient keeps, and closes once they were left and the last call on
/// them has ended.
final class _Stretch {
  _Stretch(this._connect);

  final HttpClient Function() _connect;
  HttpClient? _client;
  var _going = 0;
  var _left = false;

  bool get used => _client != null;

  /// A call opens its connection here.
  Future<HttpClientRequest> opens(String verb, Uri url) {
    _going++;
    return (_client ??= _connect()).openUrl(verb, url);
  }

  /// A call that opened here has ended, or opens elsewhere.
  void ended() {
    _going--;
    _closeOnceDone();
  }

  void leave() {
    _left = true;
    _closeOnceDone();
  }

  void _closeOnceDone() {
    if (_left && _going == 0) _client?.close(force: true);
  }
}

/// What says that the calls made while it hasn't ended go again by themselves
/// ([CallConnections.goesAgain]).
final class _Again {
  var ended = false;

  static bool get _here => switch (Zone.current[_Again]) {
    final _Again again => !again.ended,
    _ => false,
  };
}

/// The calls that one wait is for ([CallConnections.whileAwaited]).
final class _Wait {
  final _calls = <_Going>[];

  /// Nobody waits any more: one still on its way ends.
  void ends() {
    for (final call in _calls) {
      if (call._all._going.contains(call)) call.cut();
    }
  }
}

/// A call on its way.
abstract base class _Going {
  _Going(this._all) {
    if (Zone.current[_Wait] case final _Wait wait) wait._calls.add(this);
    // Nobody may wait for it by the time it comes.
    _cut.future.ignore();
  }

  final CallConnections _all;

  /// Whether who makes it makes it again by itself ([CallConnections.goesAgain]).
  final bool again = _Again._here;

  /// Whether it has its own answer or its own time, whatever becomes of the
  /// other connections ([CallConnections.moves]).
  var stays = false;

  /// Whether any of its answer came since the connections were last left.
  var heard = false;

  /// What ends it.
  final _cut = Completer<Never>();

  /// The server is heard again: it ends where its connection was left, unless
  /// it stands.
  void judged();

  /// It ends now.
  void cut() {
    if (_cut.isCompleted) return;
    _cut.completeError(const CallCut(), StackTrace.current);
  }
}

/// One on a connection of its own ([CallConnections.apart]).
final class _Apart extends _Going {
  _Apart(super._all) : _began = _all._lefts;

  final int _began;

  @override
  void judged() {
    if (_began != _all._lefts && !stays) cut();
  }
}

/// One here: the HttpClient its own IOClient opens it on, so that it knows when
/// it has its connection, and can open another until then.
final class _Way extends _Going implements HttpClient {
  _Way(super._all, this._request);

  final http.BaseRequest _request;

  /// Where it opened its connection, or does; and the call on it, once it's
  /// open.
  _Stretch? _on;
  HttpClientRequest? _opened;

  /// Has it open another connection, until it's open.
  var _anew = Completer<void>();

  Future<http.StreamedResponse> goes() async {
    final asked = IOClient(this).send(_request);
    final http.StreamedResponse answer;
    try {
      answer = await Future.any([asked, _cut.future]);
    } on Object catch (error, stack) {
      _ends();
      // An answer that comes after all is nobody's.
      asked
          .then((late) => late.stream.listen(null).cancel(), onError: (_) {})
          .ignore();
      // One that ended in its handshake, as the network went or the server
      // stopped, never got there, as one refused, which alone Serverpod knows.
      if (_opened == null && error is TlsException) {
        Error.throwWithStackTrace(
          ServerpodClientNetworkException('$error'),
          stack,
        );
      }
      // What cut it once it had its connection leaves its answer unknown.
      if (error is CallCut ||
          _opened == null ||
          error is http.RequestAbortedException) {
        rethrow;
      }
      Error.throwWithStackTrace(CallCut(error), stack);
    }
    heard = true;
    return http.StreamedResponse(
      _brings(answer.stream),
      answer.statusCode,
      contentLength: answer.contentLength,
      request: answer.request,
      headers: answer.headers,
      isRedirect: answer.isRedirect,
      persistentConnection: answer.persistentConnection,
      reasonPhrase: answer.reasonPhrase,
    );
  }

  /// What its [answer] brings, until it's cut.
  Stream<List<int>> _brings(Stream<List<int>> answer) {
    late final StreamSubscription<List<int>> coming;
    final body = StreamController<List<int>>(sync: true);
    void fails(Object error, StackTrace stack) {
      if (body.isClosed) return;
      _ends();
      body
        ..addError(error, stack)
        ..close();
      unawaited(coming.cancel());
    }

    body
      ..onListen = () {
        coming = answer.listen(
          (bytes) {
            heard = true;
            body.add(bytes);
          },
          onError: (Object error, StackTrace stack) => fails(
            error is http.RequestAbortedException ? error : CallCut(error),
            stack,
          ),
          onDone: () {
            _ends();
            if (!body.isClosed) body.close();
          },
        );
        _cut.future.then<void>((_) {}, onError: fails);
      }
      ..onPause = (() => coming.pause())
      ..onResume = (() => coming.resume())
      ..onCancel = () {
        _ends();
        return coming.cancel();
      };
    return body.stream;
  }

  @override
  void judged() {
    if (identical(_on, _all._now) || heard || stays) return;
    if (_opened == null) {
      if (!_anew.isCompleted) _anew.complete();
      return;
    }
    if (_request case final JudgesItself request when request.judges()) return;
    cut();
  }

  /// It ends now, its connection with it.
  @override
  void cut() {
    super.cut();
    _opened?.abort();
  }

  var _ended = false;

  void _ends() {
    if (_ended) return;
    _ended = true;
    _all._going.remove(this);
    _on?.ended();
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    while (true) {
      _anew = Completer<void>();
      final on = _on = _all._now;
      final opening = on.opens(method, url);
      HttpClientRequest? opened;
      try {
        opened = await Future.any([
          opening,
          _anew.future.then((_) => null),
          _cut.future,
        ]);
      } finally {
        // What comes of one let go of is nobody's.
        if (opened == null) {
          opening.then((late) => late.abort(), onError: (_) {}).ignore();
        }
      }
      if (opened != null) return _opened = opened;
      _on = null;
      on.ended();
    }
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
