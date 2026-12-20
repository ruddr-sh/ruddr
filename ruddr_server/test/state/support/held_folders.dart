import 'dart:async';
import 'dart:convert';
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

/// Files whose looks and reads wait while a gate is shut (S352), as
/// [HeldFolders] holds folders': what [run] starts finds out whether each
/// file [holds] takes is there, or reads it whole, only once [open] is
/// called, the others as they are. A decision's or a page's thread is read
/// after such a look at its file, a decision's version so read.
final class HeldFiles {
  HeldFiles(this.holds);

  /// Whether a look at the file at a path waits, asked as what [run]
  /// starts names it.
  final bool Function(String path) holds;

  final _reached = Completer<void>();
  final _gate = Completer<void>();

  /// How many looks and reads waited at the gate while it was shut.
  var waited = 0;

  /// Completes once a look waits.
  Future<void> get reached => _reached.future;

  Future<void> _wait() async {
    if (_gate.isCompleted) return;
    waited++;
    if (!_reached.isCompleted) _reached.complete();
    await _gate.future;
  }

  /// Lets every look go on, those waiting and those to come.
  void open() {
    if (!_gate.isCompleted) _gate.complete();
  }

  /// Runs [body], each file it, or what it starts, names held.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (path) {
        final file = outside.run(() => File(path));
        return holds(path) ? _HeldFile(this, file) : file;
      },
    );
  }
}

final class _HeldFile implements File {
  _HeldFile(this._held, this._file);

  final HeldFiles _held;
  final File _file;

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() async {
    await _held._wait();
    return _file.exists();
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    await _held._wait();
    return _file.readAsString(encoding: encoding);
  }

  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) =>
      _file.readAsLines(encoding: encoding);

  @override
  Directory get parent => _file.parent;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
