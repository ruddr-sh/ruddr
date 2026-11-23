import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;

import 'reach.dart';

/// How long the app waits before it opens a dropped stream again, after
/// [attempt] tries in a row that brought nothing: half a second, doubling to
/// 4 s, where it stays, so that a stream is back within 4 s of the server
/// listening again, however long it was away (SPEC §12.4).
Duration backoff(int attempt) {
  const first = Duration(milliseconds: 500);
  const longest = Duration(seconds: 4);
  if (attempt >= 3) return longest;
  return first * (1 << attempt);
}

/// The events of what [open] opens, opened again each time it ends, as when
/// the server's WebSocket drops (SPEC §12.4): after a wait that grows with
/// each try that brings nothing, from [backoff]. Each opening starts with
/// what the server sends a new watcher, such as its snapshot or `resync`.
///
/// The server's own errors, such as a chat it doesn't have, end the stream:
/// opening it again would bring them again. One [transient] names, as hc's
/// connection gone, passes, and is a drop. With [dropped], each drop, and
/// each opening that fails after it, says so with its event, ahead of the
/// wait. An event [last] says is the last, as a terminal's end, ends the
/// stream after it: there's nothing to open again.
///
/// It tells [reach] each wait, and each event, as the server heard
/// (loading.md, *Out of reach*); [Reach.tryNow] ends its wait at once.
Stream<T> reconnecting<T>(
  Stream<T> Function() open, {
  Duration Function(int attempt) wait = backoff,
  T Function()? dropped,
  bool Function(T event)? last,
  bool Function(wire.AgentException error)? transient,
  Reach? reach,
}) => Stream.multi((listener) {
  StreamSubscription<T>? current;
  Timer? waiting;
  var attempt = 0;
  var over = false;
  late final void Function() connect;

  bool ends(Object error) =>
      error is wire.AgentException && !(transient?.call(error) ?? false);

  void again() {
    if (over) return;
    if (dropped != null) listener.add(dropped());
    final after = wait(attempt);
    // A drop alone may be the server's own end of a watch; a second in a
    // row, an opening that brought nothing, is the server out of reach.
    reach?.waits(
      listener,
      after: after,
      again: attempt > 0,
      now: () {
        if (!(waiting?.isActive ?? false)) return;
        waiting?.cancel();
        connect();
      },
    );
    attempt++;
    waiting = Timer(after, connect);
  }

  void end([Object? error, StackTrace? stack]) {
    over = true;
    reach?.forget(listener);
    unawaited(current?.cancel());
    if (error != null) listener.addError(error, stack);
    listener.close();
  }

  connect = () {
    if (over) return;
    reach?.connects(listener);
    final Stream<T> stream;
    try {
      stream = open();
    } catch (error, stack) {
      return ends(error) ? end(error, stack) : again();
    }
    current = stream.listen(
      (event) {
        attempt = 0;
        reach?.answered(listener);
        listener.add(event);
        if (last?.call(event) ?? false) end();
      },
      onError: (Object error, StackTrace stack) {
        if (ends(error)) end(error, stack);
      },
      onDone: () {
        if (!over) again();
      },
    );
  };

  connect();
  listener.onCancel = () {
    over = true;
    reach?.forget(listener);
    waiting?.cancel();
    return current?.cancel();
  };
});
