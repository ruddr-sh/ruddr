import 'dart:async';
import 'dart:io';

import '../file_watch.dart';

/// What a follow watches a folder with: [Directory.watch]'s events, unless
/// a test gives its own (S130), as one that holds a watch's end.
typedef FolderWatch = Stream<FileSystemEvent> Function(Directory folder);

/// Follows a ref of a repository as it moves: the decisions' project's
/// main, and a review's branch (S115). A watch on the folder its loose
/// file is in, as `refs/heads` for `refs/heads/main`, takes each event that
/// names it; else, as in a repository that keeps its refs in a reftable, or
/// one whose folder for it isn't there, a read every [every]. [moved] is
/// called for each, and once as the following starts, as the ref may have
/// moved since it was last read.
final class RefFollow {
  RefFollow._();

  StreamSubscription<FileSystemEvent>? _watch;
  Timer? _timer;
  var _stopped = false;

  /// Follows [ref], as `refs/heads/main`, of the repository whose common
  /// git folder is [gitDir], calling [moved] as it may have moved; a watch
  /// that fails, one that can't start too ([watched]), says so to [failed],
  /// and reads every [every] from then on.
  /// Its folder is watched by [watch], [Directory.watch] unless given.
  static Future<RefFollow> start({
    required String gitDir,
    required String ref,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
    FolderWatch? watch,
  }) => file(
    path: '$gitDir/$ref',
    every: every,
    moved: moved,
    failed: failed,
    watch: watch,
  );

  /// Follows the file at [path] as a ref is followed ([start]): a
  /// worktree's index (S130), as `.git/index`, which a commit, an add
  /// or a checkout moves.
  static Future<RefFollow> file({
    required String path,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
    FolderWatch? watch,
  }) async {
    final follow = RefFollow._();
    final at = path.lastIndexOf('/');
    final folder = Directory(path.substring(0, at));
    final name = path.substring(at + 1);
    void poll() {
      if (!follow._stopped) {
        follow._timer ??= Timer.periodic(every, (_) => moved());
      }
    }

    if (await folder.exists()) {
      follow._watch = watched(() => (watch ?? _watchOf)(folder))
          .where((event) => _names(event, name))
          .listen(
            (_) => moved(),
            onError: (Object error) {
              failed(error);
              poll();
            },
          );
    } else {
      poll();
    }
    moved();
    return follow;
  }

  /// Follows what the folder at [path] holds, as [file] follows one file:
  /// [moved] is called as anything in it is written, comes or goes, and
  /// every [every] while it isn't there, from when it went too (A569;
  /// Roles.watch).
  static Future<RefFollow> folder({
    required String path,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
    FolderWatch? watch,
  }) async {
    final follow = RefFollow._();
    final folder = Directory(path);
    void poll() {
      if (!follow._stopped) {
        follow._timer ??= Timer.periodic(every, (_) => moved());
      }
    }

    if (await folder.exists()) {
      follow._watch = watched(() => (watch ?? _watchOf)(folder)).listen(
        (_) => moved(),
        onError: (Object error) {
          failed(error);
          poll();
        },
        onDone: poll,
      );
    } else {
      poll();
    }
    moved();
    return follow;
  }

  static Stream<FileSystemEvent> _watchOf(Directory folder) => folder.watch();

  /// Whether [event], in the ref's folder, is of the ref named [name].
  static bool _names(FileSystemEvent event, String name) =>
      _nameOf(event.path) == name ||
      (event is FileSystemMoveEvent &&
          _nameOf(event.destination ?? '') == name);

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// Stops following it: [moved] is called no more.
  Future<void> stop() async {
    _stopped = true;
    _timer?.cancel();
    await _watch?.cancel();
  }
}
