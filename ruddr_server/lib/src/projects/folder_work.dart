import 'dart:async';

import '../generated/protocol.dart';

/// The server's own work in its projects' folders (S129; agents.md,
/// Rename): each land, from its call to its end, and git's work on the
/// review and land worktrees, `.ruddr/`, each counted by the folder it
/// runs in, and each saying what it is (L199). A project's rename waits
/// until none runs in its folder before its agents pause, and again once
/// they have, before the folder moves, naming the work it waits for.
final class FolderWork {
  /// The server's: every land and every worktree's git work tells it,
  /// unless given another.
  static final server = FolderWork();

  /// What runs now, the one called first first.
  final _running = <FolderRun>[];

  /// Runs [work], counted in [folder] as [what] until it ends, however it
  /// ends.
  Future<T> run<T>(
    String folder,
    FolderWorkView what,
    Future<T> Function() work,
  ) async {
    final running = FolderRun._(folder, what);
    _running.add(running);
    try {
      return await work();
    } finally {
      _running.remove(running);
      running._ended.complete();
    }
  }

  /// Whether any work runs in [folder] or a folder inside it.
  bool busyIn(String folder) => oldestIn([folder]) != null;

  /// The work running longest in any of [folders] or a folder inside one;
  /// null when none runs there.
  FolderRun? oldestIn(Iterable<String> folders) => _running
      .where((running) => folders.any((each) => _holds(each, running.folder)))
      .firstOrNull;

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}

/// One of the server's works in a folder while it runs ([FolderWork.run]).
final class FolderRun {
  FolderRun._(this.folder, this.what);

  /// The folder it runs in.
  final String folder;

  /// What it is: a land and its units, or a unit's review.
  final FolderWorkView what;

  final _ended = Completer<void>();

  /// Completes once it ends, however it ends.
  Future<void> get ended => _ended.future;
}
