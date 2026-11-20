import 'dart:async';

/// The server's own work in its projects' folders (S129; agents.md,
/// Rename): each land, from its call to its end, and git's work on the
/// review and land worktrees, `.ruddr/`, each counted by the folder it
/// runs in. A project's rename waits until none runs in its folder before
/// its agents pause, and again once they have, before the folder moves.
final class FolderWork {
  /// The server's: every land and every worktree's git work tells it,
  /// unless given another.
  static final server = FolderWork();

  /// What runs now, by its folder: how many in each.
  final _running = <String, int>{};

  /// Tells the waits each end.
  final _ended = StreamController<void>.broadcast(sync: true);

  /// Runs [work], counted in [folder] until it ends, however it ends.
  Future<T> run<T>(String folder, Future<T> Function() work) async {
    _running[folder] = (_running[folder] ?? 0) + 1;
    try {
      return await work();
    } finally {
      final left = _running[folder]! - 1;
      if (left == 0) {
        _running.remove(folder);
      } else {
        _running[folder] = left;
      }
      _ended.add(null);
    }
  }

  /// Whether any work runs in [folder] or a folder inside it.
  bool busyIn(String folder) =>
      _running.keys.any((each) => _holds(folder, each));

  /// Completes once no work runs in [folder] or inside it: at once when
  /// none does.
  Future<void> untilIdleIn(String folder) async {
    if (!busyIn(folder)) return;
    await _ended.stream.firstWhere((_) => !busyIn(folder));
  }

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}
