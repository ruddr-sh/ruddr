import 'dart:async';
import 'dart:io';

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
  /// that fails says so to [failed], and reads every [every] from then on.
  static Future<RefFollow> start({
    required String gitDir,
    required String ref,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
  }) async {
    final follow = RefFollow._();
    final at = ref.lastIndexOf('/');
    final folder = Directory('$gitDir/${ref.substring(0, at)}');
    final name = ref.substring(at + 1);
    void poll() {
      if (!follow._stopped) {
        follow._timer ??= Timer.periodic(every, (_) => moved());
      }
    }

    if (await folder.exists()) {
      follow._watch = folder
          .watch()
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
