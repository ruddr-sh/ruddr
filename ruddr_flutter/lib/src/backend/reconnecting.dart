import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;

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
/// opening it again would bring them again. With [dropped], each drop, and
/// each opening that fails after it, says so with its event, ahead of the
/// wait.
Stream<T> reconnecting<T>(
  Stream<T> Function() open, {
  Duration Function(int attempt) wait = backoff,
  T Function()? dropped,
}) => Stream.multi((listener) {
  StreamSubscription<T>? current;
  Timer? waiting;
  var attempt = 0;
  var over = false;
  late final void Function() connect;

  void again() {
    if (over) return;
    if (dropped != null) listener.add(dropped());
    waiting = Timer(wait(attempt++), connect);
  }

  void end([Object? error, StackTrace? stack]) {
    over = true;
    unawaited(current?.cancel());
    if (error != null) listener.addError(error, stack);
    listener.close();
  }

  connect = () {
    if (over) return;
    final Stream<T> stream;
    try {
      stream = open();
    } on wire.AgentException catch (error, stack) {
      return end(error, stack);
    } catch (_) {
      return again();
    }
    current = stream.listen(
      (event) {
        attempt = 0;
        listener.add(event);
      },
      onError: (Object error, StackTrace stack) {
        if (error is wire.AgentException) end(error, stack);
      },
      onDone: () {
        if (!over) again();
      },
    );
  };

  connect();
  listener.onCancel = () {
    over = true;
    waiting?.cancel();
    return current?.cancel();
  };
});
