import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpException;
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:http/http.dart' as http;
import 'package:ruddr_client/ruddr_client.dart' as api;
import 'package:ruddr_server/src/chats/pictures.dart';
import 'package:serverpod/serverpod.dart' show SerializationManager;

/// A phone's slow connection to a server that keeps [pictures]: it takes
/// what's sent at once, as a phone's buffers and a relay's do, until it
/// [holds] that many bytes, and brings [perSecond] of them each second. Its
/// seconds are the clock's it's used on ([onItsClock]).
final class SlowWay extends http.BaseClient {
  SlowWay(this.pictures, {required this.perSecond, required this.holds});

  final Pictures pictures;
  final int perSecond;
  final int holds;

  /// The bytes of pictures it brought so far.
  int brought = 0;

  /// The pictures whose bytes all came, and that the server is reading.
  int _reading = 0;

  /// Whether it brings nothing any more, and says nothing of it.
  var _dead = false;

  final _cuts = <void Function()>[];

  /// Ends its connections, with what they still held.
  void cut() {
    for (final end in [..._cuts]) {
      end();
    }
  }

  void goDead() => _dead = true;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('/send')) return _bring(request);
    final asked =
        jsonDecode(await request.finalize().bytesToString())
            as Map<String, dynamic>;
    if (_dead) return Completer<http.StreamedResponse>().future;
    return _said(
      pictures.begin(
        asked['name'] as String,
        asked['key'] as String,
        asked['size'] as int,
      ),
    );
  }

  Future<http.StreamedResponse> _bring(http.BaseRequest request) {
    final query = request.url.queryParameters;
    final answer = Completer<http.StreamedResponse>();
    final there = StreamController<List<int>>();
    final held = <int>[];
    var sentAll = false;
    late final Timer seconds;

    final body = request.finalize().listen(null, onDone: () => sentAll = true);
    body.onData((part) {
      held.addAll(part);
      if (held.length >= holds) body.pause();
    });

    late final void Function() cut;
    void end(Exception error) {
      if (answer.isCompleted) return;
      answer.completeError(error);
      seconds.cancel();
      _cuts.remove(cut);
      unawaited(body.cancel());
      there.addError(const HttpException('Connection closed'));
      unawaited(there.close());
    }

    _cuts.add(cut = () => end(http.ClientException('Connection reset')));
    if (request case http.Abortable(:final abortTrigger?)) {
      abortTrigger.then((_) => end(http.RequestAbortedException()));
    }

    seconds = Timer.periodic(const Duration(seconds: 1), (seconds) {
      if (_dead) return;
      final some = held.sublist(0, min(perSecond, held.length));
      held.removeRange(0, some.length);
      brought += some.length;
      there.add(some);
      if (body.isPaused && held.length < holds) body.resume();
      if (!sentAll || held.isNotEmpty) return;
      seconds.cancel();
      _reading++;
      unawaited(there.close());
    });

    pictures
        .take(
          query['name']!,
          query['key']!,
          int.parse(query['size']!),
          int.parse(query['from']!),
          there.stream,
        )
        .then((up) {
          if (answer.isCompleted) return;
          _reading--;
          _cuts.remove(cut);
          answer.complete(_said(up));
        });
    return answer.future;
  }

  static http.StreamedResponse _said(Object up) => http.StreamedResponse(
    Stream.value(utf8.encode(SerializationManager.encodeForProtocol(up))),
    200,
  );

  /// What [call], made over this way, ends with, on a clock of its own
  /// ([onAClock]), which stands while the server reads a picture that came,
  /// aside, in time of its own. [at] a time, something may happen to the way.
  Future<Ended> onItsClock(
    Future<Object> Function() call, {
    (Duration, void Function())? at,
  }) => onAClock(call, at: at, stands: () => _reading > 0);
}

/// What a call ended with, its answer or its error, and how long it took.
typedef Ended = ({Object end, Duration took});

/// What [call] ends with, on a clock that takes no time, a second at a time,
/// but for while it [stands]. [at] a time, something may happen.
Future<Ended> onAClock(
  Future<Object> Function() call, {
  (Duration, void Function())? at,
  bool Function()? stands,
}) async {
  final clock = FakeAsync();
  Object? end;
  clock.run((_) {
    if (at case (final after, final happens)) Timer(after, happens);
    call().then<void>(
      (answer) => end = answer,
      onError: (Object error) => end = error,
    );
  });
  while (end == null) {
    stands?.call() ?? false
        ? clock.flushMicrotasks()
        : clock.elapse(const Duration(seconds: 1));
    if (clock.elapsed > const Duration(hours: 1)) {
      throw StateError('an hour passed, and the call never ended');
    }
    await Future<void>.delayed(Duration.zero);
  }
  return (end: end!, took: clock.elapsed);
}

/// The calls of a phone over [way].
api.Client phoneOn(SlowWay way) =>
    api.Client('http://pc.test/', httpClientOverride: way);
