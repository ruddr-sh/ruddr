import 'dart:async';

/// What a watch of something the server keeps sends (S159's work, S171's
/// artifacts, S173's pages, S174's Bring in): once [before] is done, what
/// [snapshot] gives, at once, then each event [told] tells from that
/// moment, all of them as one stream, in order, and what [after] gives once
/// it's done, when it gives one. The snapshot is taken as the stream starts
/// listening to [told], so it and the events after it miss nothing and
/// repeat nothing. [left] runs as the stream is cancelled. An error of
/// [before], [snapshot] or [after], or on one of [told], goes on the
/// stream, which ends; so does it once one of [told] ends.
Stream<E> keptThenTold<E>({
  Future<void> Function()? before,
  required E Function() snapshot,
  required List<Stream<E>> told,
  Future<E?> Function()? after,
  Future<void> Function()? left,
}) {
  final changes = <StreamSubscription<E>>[];
  var cancelled = false;
  late final StreamController<E> controller;
  void refuse(Object error, StackTrace stack) {
    if (cancelled || controller.isClosed) return;
    controller.addError(error, stack);
    unawaited(controller.close());
  }

  controller = StreamController<E>(
    onListen: () async {
      try {
        await before?.call();
        if (cancelled) return;
        // What's kept and what's told after it, with no gap between.
        controller.add(snapshot());
        for (final stream in told) {
          changes.add(
            stream.listen(
              controller.add,
              onError: refuse,
              onDone: controller.close,
            ),
          );
        }
        final last = await after?.call();
        if (last != null && !cancelled && !controller.isClosed) {
          controller.add(last);
        }
      } on Object catch (error, stack) {
        refuse(error, stack);
      }
    },
    onCancel: () async {
      cancelled = true;
      for (final change in changes) {
        await change.cancel();
      }
      await left?.call();
    },
  );
  return controller.stream;
}
