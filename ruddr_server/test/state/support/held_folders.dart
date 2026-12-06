import 'dart:async';
import 'dart:io';

/// Folders whose looks wait while a gate is shut (S349): what [run]
/// starts finds out whether each folder [holds] takes is there only once
/// [open] is called, or fails to once [fail] is, the others as they are. A
/// block's state reads its versions after such a look at its folder.
final class HeldFolders {
  HeldFolders(this.holds);

  /// Whether a look at the folder at a path waits, asked as what [run]
  /// starts names it.
  final bool Function(String path) holds;

  final _reached = Completer<void>();
  final _gate = Completer<void>();

  /// Completes once a look waits.
  Future<void> get reached => _reached.future;

  /// Lets every look go on, those waiting and those to come.
  void open() {
    if (!_gate.isCompleted) _gate.complete();
  }

  /// Fails every look with [error], those waiting and those to come.
  void fail(Object error) {
    if (_gate.isCompleted) return;
    _gate.completeError(error);
    // Each look takes it; none may.
    _gate.future.ignore();
  }

  /// Runs [body], each folder it, or what it starts, names held.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createDirectory: (path) {
        final folder = outside.run(() => Directory(path));
        return holds(path) ? _HeldFolder(this, folder) : folder;
      },
    );
  }
}

final class _HeldFolder implements Directory {
  _HeldFolder(this._held, this._folder);

  final HeldFolders _held;
  final Directory _folder;

  @override
  String get path => _folder.path;

  @override
  Future<bool> exists() async {
    if (!_held._reached.isCompleted) _held._reached.complete();
    await _held._gate.future;
    return _folder.exists();
  }

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) => _folder.list(recursive: recursive, followLinks: followLinks);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
