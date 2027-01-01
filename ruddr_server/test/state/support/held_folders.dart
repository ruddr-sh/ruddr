import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Folders whose looks wait while a gate is shut (S349): what [run]
/// starts finds out whether each folder [holds] takes is there only once
/// [open] is called, or fails to once [fail] is, the others as they are. So do
/// the reads of the versions' records right in it, unless [records] is false:
/// a block's state reads its newest by the version its row names (S1040), and
/// others after a look at its folder.
final class HeldFolders {
  HeldFolders(this.holds, {this.records = true});

  /// Whether a look at the folder at a path waits, asked as what [run]
  /// starts names it.
  final bool Function(String path) holds;

  /// Whether the reads of its versions' records wait too.
  final bool records;

  static final _record = RegExp(r'^(.*)/v[0-9]+\.json$');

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
      createFile: (path) {
        final file = outside.run(() => File(path));
        final folder = records ? _record.firstMatch(path)?.group(1) : null;
        return folder != null && outside.run(() => holds(folder))
            ? _HeldRecord(this, file)
            : file;
      },
    );
  }

  Future<void> _wait() {
    if (!_reached.isCompleted) _reached.complete();
    return _gate.future;
  }
}

/// A version's record, whose read alone waits.
final class _HeldRecord implements File {
  _HeldRecord(this._held, this._file);

  final HeldFolders _held;
  final File _file;

  @override
  String get path => _file.path;

  @override
  Directory get parent => _file.parent;

  @override
  Future<bool> exists() => _file.exists();

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    await _held._wait();
    return _file.readAsString(encoding: encoding);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _HeldFolder implements Directory {
  _HeldFolder(this._held, this._folder);

  final HeldFolders _held;
  final Directory _folder;

  @override
  String get path => _folder.path;

  @override
  Future<bool> exists() async {
    await _held._wait();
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
/// file [holds] takes is there, reads it whole, opens it or copies it, only
/// once [open] is called, the others as they are. A decision's or a page's
/// thread is read after such a look at its file, a decision's version so
/// read, and a page's version copied after one at each of its files.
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
        return !_gate.isCompleted && holds(path) ? _HeldFile(this, file) : file;
      },
      // Dart's own look at what a path is finds nothing under overrides.
      fseGetType: (path, followLinks) => outside.run(
        () => FileSystemEntity.type(path, followLinks: followLinks),
      ),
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

  /// How a file stands is a look, never held.
  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<FileStat> stat() => _file.stat();

  @override
  FileStat statSync() => _file.statSync();

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    await _held._wait();
    return _file.readAsString(encoding: encoding);
  }

  @override
  Future<Uint8List> readAsBytes() async {
    await _held._wait();
    return _file.readAsBytes();
  }

  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) =>
      _file.readAsLines(encoding: encoding);

  @override
  Stream<List<int>> openRead([int? start, int? end]) =>
      _file.openRead(start, end);

  @override
  Future<String> resolveSymbolicLinks() => _file.resolveSymbolicLinks();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    await _held._wait();
    return _file.open(mode: mode);
  }

  @override
  Future<File> copy(String newPath) async {
    await _held._wait();
    return _file.copy(newPath);
  }

  @override
  Directory get parent => _file.parent;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
