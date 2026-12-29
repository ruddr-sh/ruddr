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
/// moved since it was last read. A folder followed as it comes and goes
/// ([folder]) needs no such reads while it isn't there.
final class RefFollow {
  RefFollow._({
    required this._folder,
    required this._takes,
    required this._comes,
    required this._hears,
    required this._every,
    required this._moved,
    required this._failed,
    FolderWatch? watch,
  }) : _watching = watch ?? _watchOf;

  /// The folder it watches.
  final String _folder;

  /// Whether an event in it is of what's followed.
  final bool Function(FileSystemEvent event) _takes;

  /// Whether, while [_folder] isn't there, it's followed as it comes.
  final bool _comes;

  /// Whether a watch of a folder hears every write there; each does without
  /// it ([hearsAll]).
  final Future<bool> Function(String folder)? _hears;
  final Duration _every;
  final void Function() _moved;
  final void Function(Object error) _failed;
  final FolderWatch _watching;

  StreamSubscription<FileSystemEvent>? _watch;
  Timer? _timer;

  /// Whether it watches [_folder] itself, not one above it.
  var _there = false;
  var _hearsAll = false;
  var _stopped = false;

  /// Whether it's told of every write to what it follows (S808): its folder
  /// is there, and no other system writes in it, as Windows on its own
  /// drive. What's read of a file stands until it's told of one only then.
  bool get hearsAll => _hearsAll;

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
  /// or a checkout moves. With [comes], its folder is followed as it comes
  /// and goes, as [folder]'s is. [hears] says of a folder whether a watch
  /// there hears every write, for [hearsAll].
  static Future<RefFollow> file({
    required String path,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
    bool comes = false,
    Future<bool> Function(String folder)? hears,
    FolderWatch? watch,
  }) => RefFollow._(
    folder: _parentOf(path),
    takes: (event) => _names(event, _nameOf(path)),
    comes: comes,
    hears: hears,
    every: every,
    moved: moved,
    failed: failed,
    watch: watch,
  )._started();

  /// Follows what the folder at [path] holds, as [file] follows one file:
  /// [moved] is called as anything in it is written, comes or goes, and as
  /// the folder itself does (A569; Roles.watch): while it isn't there, the
  /// nearest folder above it that is tells it coming (S808). [hears] is
  /// [file]'s.
  static Future<RefFollow> folder({
    required String path,
    required Duration every,
    required void Function() moved,
    required void Function(Object error) failed,
    Future<bool> Function(String folder)? hears,
    FolderWatch? watch,
  }) => RefFollow._(
    folder: path,
    takes: (_) => true,
    comes: true,
    hears: hears,
    every: every,
    moved: moved,
    failed: failed,
    watch: watch,
  )._started();

  Future<RefFollow> _started() async {
    try {
      await _follow();
    } on Object {
      await stop();
      rethrow;
    }
    _moved();
    return this;
  }

  /// Watches [_folder], or while it isn't there, the nearest above it that
  /// is, for the next one towards it; reads at intervals where neither can
  /// be.
  Future<void> _follow() async {
    _there = _hearsAll = false;
    var at = _folder;
    String? next;
    while (!await Directory(at).exists()) {
      if (!_comes || _parentOf(at) == at) return _poll();
      next = _nameOf(at);
      at = _parentOf(at);
    }
    final hearsAll = next == null && (await _hears?.call(at) ?? true);
    if (_stopped) return;
    _there = next == null;
    _hearsAll = hearsAll;
    late final StreamSubscription<FileSystemEvent> watch;
    watch = _watch = watched(() => _watching(Directory(at))).listen(
      (event) {
        if (next == null) {
          if (_takes(event)) _moved();
        } else if (_names(event, next)) {
          unawaited(_again(watch));
        }
      },
      onError: (Object error) {
        _failed(error);
        _poll();
      },
      // The folder it watched went.
      onDone: () {
        if (_comes) unawaited(_again(watch));
      },
    );
    // Come as its watch began, which tells it no more.
    if (next != null && await Directory('$at/$next').exists()) {
      await _again(watch);
    }
  }

  /// Follows from where the folders stand now, in place of [watch], and
  /// tells it, as they came or went.
  Future<void> _again(StreamSubscription<FileSystemEvent> watch) async {
    if (_stopped || _timer != null || !identical(_watch, watch)) return;
    _watch = null;
    unawaited(watch.cancel());
    try {
      await _follow();
    } on FileSystemException catch (error) {
      // One above it that nobody may enter now, say.
      _failed(error);
      _poll();
    }
    if (!_stopped) _moved();
  }

  /// Watches [_folder] itself once it's there though the one above it told
  /// nothing of it, as a drive put over that one (S808): who reads what it
  /// follows for want of a watch asks this of it.
  Future<void> looks() async {
    final watch = _watch;
    if (_there || watch == null) return;
    try {
      if (await Directory(_folder).exists()) await _again(watch);
    } on FileSystemException {
      // It can't be looked for now: what's read of it says so.
    }
  }

  void _poll() {
    if (!_stopped) _timer ??= Timer.periodic(_every, (_) => _moved());
  }

  static Stream<FileSystemEvent> _watchOf(Directory folder) => folder.watch();

  /// Whether [event], in the ref's folder, is of the ref named [name].
  static bool _names(FileSystemEvent event, String name) =>
      _nameOf(event.path) == name ||
      (event is FileSystemMoveEvent &&
          _nameOf(event.destination ?? '') == name);

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// The folder [path] is in; `/`'s own is itself.
  static String _parentOf(String path) => switch (path.lastIndexOf('/')) {
    <= 0 => '/',
    final at => path.substring(0, at),
  };

  /// Stops following it: [moved] is called no more.
  Future<void> stop() async {
    _stopped = true;
    _timer?.cancel();
    await _watch?.cancel();
  }
}
