import 'dart:async';

import '../kept_then_told.dart';

/// What a project's watchers are told of something the server keeps for
/// it (S159's work, S171's artifacts, S173's pages): each watch gets the
/// snapshot of what's kept first, at once, then each event told for its
/// project after it, in order ([keptThenTold]).
final class ProjectFeed<E> {
  final _told = StreamController<({int projectId, E event})>.broadcast(
    sync: true,
  );

  final _refused =
      StreamController<
        ({int projectId, Object error, StackTrace stack})
      >.broadcast(sync: true);

  /// Tells [event] to project [projectId]'s watchers.
  void tell(int projectId, E event) {
    if (!_told.isClosed) _told.add((projectId: projectId, event: event));
  }

  /// Ends project [projectId]'s watches open now with [error], as what they
  /// wait for failed for good (S673).
  void refuse(int projectId, Object error, StackTrace stack) {
    if (_refused.isClosed) return;
    _refused.add((projectId: projectId, error: error, stack: stack));
  }

  /// Project [projectId]'s events: once [before] is done, what [snapshot]
  /// gives, then each event told for the project from that moment, this
  /// feed's and [beside]'s, as one stream, and what [after] gives once it's
  /// done, when it gives one. [left] runs as the stream is cancelled. An
  /// error of [before] or [snapshot], or one it's refused with ([refuse]),
  /// goes on the stream, which ends; so does it once either feed closes.
  Stream<E> watch(
    int projectId, {
    Future<void> Function()? before,
    required E Function() snapshot,
    ProjectFeed<E>? beside,
    Future<E?> Function()? after,
    Future<void> Function()? left,
  }) => keptThenTold(
    before: before,
    snapshot: snapshot,
    told: [
      for (final feed in [this, ?beside]) ...[
        feed._told.stream
            .where((told) => told.projectId == projectId)
            .map((told) => told.event),
        feed._refused.stream
            .where((refused) => refused.projectId == projectId)
            .map(
              (refused) =>
                  Error.throwWithStackTrace(refused.error, refused.stack),
            ),
      ],
    ],
    after: after,
    left: left,
  );

  /// Ends every watch.
  Future<void> close() async {
    await _told.close();
    await _refused.close();
  }
}
