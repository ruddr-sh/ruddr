import 'dart:async';

/// What a project's watchers are told of something the server keeps for
/// it (S159's work, S171's artifacts, S173's pages): each watch gets the
/// snapshot of what's kept first, at once, then each event told for its
/// project after it, in order.
final class ProjectFeed<E> {
  final _told = StreamController<({int projectId, E event})>.broadcast(
    sync: true,
  );

  /// Tells [event] to project [projectId]'s watchers.
  void tell(int projectId, E event) {
    if (!_told.isClosed) _told.add((projectId: projectId, event: event));
  }

  /// Project [projectId]'s events: once [before] is done, what [snapshot]
  /// gives, then each event told for the project from that moment, this
  /// feed's and [beside]'s, as one stream, and what [after] gives once it's
  /// done, when it gives one. [left] runs as the stream is cancelled. An
  /// error of [before] or [snapshot] goes on the stream, which ends; so
  /// does it once either feed closes.
  Stream<E> watch(
    int projectId, {
    Future<void> Function()? before,
    required E Function() snapshot,
    ProjectFeed<E>? beside,
    Future<E?> Function()? after,
    Future<void> Function()? left,
  }) {
    final changes = <StreamSubscription<E>>[];
    var cancelled = false;
    late final StreamController<E> controller;
    controller = StreamController<E>(
      onListen: () async {
        try {
          await before?.call();
          if (cancelled) return;
          // What's kept and what's told after it, with no gap between.
          controller.add(snapshot());
          for (final feed in [this, ?beside]) {
            changes.add(
              feed._told.stream
                  .where((told) => told.projectId == projectId)
                  .map((told) => told.event)
                  .listen(controller.add, onDone: controller.close),
            );
          }
          final last = await after?.call();
          if (last != null && !cancelled && !controller.isClosed) {
            controller.add(last);
          }
        } on Object catch (error, stack) {
          if (cancelled || controller.isClosed) return;
          controller.addError(error, stack);
          await controller.close();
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

  /// Ends every watch.
  Future<void> close() => _told.close();
}
