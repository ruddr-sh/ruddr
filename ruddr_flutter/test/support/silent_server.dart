import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;

/// A server on the test's fake time, over a network that can take all and
/// answer nothing ([goesSilent]), and the app's stream of it, reconnecting as
/// the app's do, with its [reach] (mechanics only). Each opening brings one
/// event at once, then one each [tellsEvery], when it's given. What it sends
/// over a silent network comes once the network is back, as TCP brings it.
final class SilentServer {
  SilentServer(this.clock, {required this.tellsEvery});

  final Clock clock;
  final Duration? tellsEvery;

  late final reach = Reach(clock: clock, asks: _answers, cuts: _cuts);

  /// Whether it takes the app's stream and brings nothing on it, not even
  /// its first event.
  var mute = false;

  /// How many times the app asked it whether it's there.
  var asked = 0;

  /// How many times the app's stream of it opened, or tried to.
  var openings = 0;

  /// When the app's stream last heard it.
  late DateTime heard;

  /// When the app read it as lost, each time.
  final losses = <DateTime>[];

  Completer<void>? _signal;
  StreamController<int>? _open;
  Timer? _replyTimeout;
  Completer<bool>? _reply;
  late final StreamSubscription<int> _watch;

  /// The app opens its stream of it.
  void watched() {
    reach.addListener(() {
      if (reach.value.lost && _wasReached) losses.add(clock.now());
      _wasReached = !reach.value.lost;
    });
    _watch = reconnecting(_opens, reach: reach).listen((_) {
      heard = clock.now();
    });
  }

  var _wasReached = true;

  /// The app closes, and its stream with it.
  Future<void> close(WidgetTester tester) async {
    // Awaited, it would go on in real time, where the test's pumps never end.
    unawaited(_watch.cancel());
    reach.dispose();
    _finishReply();
    await tester.pump();
  }

  void goesSilent() => _signal = Completer();

  void returns() {
    _signal?.complete();
    _signal = null;
  }

  /// The connection to it ends, as a phone's does once it's put away.
  void connectionEnds() => _cuts();

  Stream<int> _opens() {
    openings++;
    final opened = StreamController<int>();
    _open = opened;
    if (mute) return opened.stream;
    if (_signal != null) {
      final gives = Timer(ClientApi.streamConnectTimeout, () {
        opened.addError(const wire.ConnectionAttemptTimedOutException());
        unawaited(opened.close());
      });
      opened.onCancel = gives.cancel;
      return opened.stream;
    }
    opened.add(0);
    if (tellsEvery case final every?) {
      final telling = Timer.periodic(every, (_) async {
        await _signal?.future;
        if (!opened.isClosed) opened.add(0);
      });
      opened.onCancel = telling.cancel;
    }
    return opened.stream;
  }

  Future<bool> _answers(Duration within) async {
    asked++;
    if (_signal == null) return true;
    final reply = _reply = Completer<bool>();
    _replyTimeout = Timer(within, _finishReply);
    return reply.future;
  }

  void _finishReply() {
    _replyTimeout?.cancel();
    _replyTimeout = null;
    _reply?.complete(false);
    _reply = null;
  }

  void _cuts() {
    _open?.addError(const wire.WebSocketClosedException());
    unawaited(_open?.close());
  }
}
