import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What the files that what [run] starts makes read (S194): each read of
/// a file's bytes, where it starts and where it ends, in order, through a
/// handle or a stream. Its looks at a file, its length, when it was
/// written and its watch, aren't reads; [looks] has those of its stat. With
/// [only], the files whose path it takes alone are counted, the others as
/// they are. With [listed], the files a folder's list gives are counted too,
/// as those of the agents' homes.
final class CountedReads {
  CountedReads({this.only, this.listed = false, this.onClosed});

  /// Whether the file at a path is counted; every one when null.
  final bool Function(String path)? only;

  /// Whether the files a folder's list gives are counted.
  final bool listed;

  /// Each read, the file it read, and from where to where.
  final ranges = <({String path, int start, int end})>[];

  /// Told the file of each handle once it's closed (S983): what read it has
  /// what it read, or failed.
  final void Function(String path)? onClosed;

  /// The file each look at one's stat was at, in order (S922).
  final looks = <String>[];

  /// Each file opened, in order, whatever was read of it (S1018).
  final opened = <String>[];

  /// Every byte read, the same ones read twice counted twice.
  int get bytes =>
      ranges.fold(0, (bytes, range) => bytes + range.end - range.start);

  /// Runs [body], each file it, or what it starts, makes counted.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (name) {
        final file = outside.run(() => File(name));
        return _counted(file);
      },
      createDirectory: listed
          ? (path) =>
                _CountedDirectory(this, outside.run(() => Directory(path)))
          : null,
    );
  }

  /// [file], its reads counted, unless [only] leaves it out.
  File _counted(File file) =>
      only?.call(file.path) ?? true ? _CountedFile(this, file) : file;
}

final class _CountedDirectory implements Directory {
  _CountedDirectory(this._reads, this._directory);

  final CountedReads _reads;
  final Directory _directory;

  @override
  String get path => _directory.path;

  @override
  Uri get uri => _directory.uri;

  @override
  Future<bool> exists() => _directory.exists();

  @override
  bool existsSync() => _directory.existsSync();

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) => _directory
      .list(recursive: recursive, followLinks: followLinks)
      .map(
        (entry) => switch (entry) {
          final File file => _reads._counted(file),
          final Directory directory => _CountedDirectory(_reads, directory),
          _ => entry,
        },
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _CountedFile implements File {
  _CountedFile(this._reads, this._file);

  final CountedReads _reads;
  final File _file;

  @override
  String get path => _file.path;

  @override
  Uri get uri => _file.uri;

  @override
  Future<bool> exists() => _file.exists();

  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<int> length() => _file.length();

  @override
  Future<DateTime> lastModified() => _file.lastModified();

  @override
  DateTime lastModifiedSync() => _file.lastModifiedSync();

  @override
  int lengthSync() => _file.lengthSync();

  @override
  Future<FileStat> stat() {
    _reads.looks.add(path);
    return _file.stat();
  }

  @override
  FileStat statSync() {
    _reads.looks.add(path);
    return _file.statSync();
  }

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) =>
      _file.create(recursive: recursive, exclusive: exclusive);

  /// Its lines, every byte of it read.
  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) async {
    _reads.ranges.add((path: path, start: 0, end: await _file.length()));
    return _file.readAsLines(encoding: encoding);
  }

  /// What a scenario writes in it: no read.
  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) => _file.writeAsString(
    contents,
    mode: mode,
    encoding: encoding,
    flush: flush,
  );

  /// Its changes, as a tail follows them: no read either.
  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => _file.watch(events: events, recursive: recursive);

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    final handle = await _file.open(mode: mode);
    _reads.opened.add(path);
    return _CountedHandle(_reads, path, handle);
  }

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) {
    final handle = _file.openSync(mode: mode);
    _reads.opened.add(path);
    return _CountedHandle(_reads, path, handle);
  }

  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    _reads.opened.add(path);
    var at = start ?? 0;
    await for (final chunk in _file.openRead(start, end)) {
      _reads.ranges.add((path: path, start: at, end: at + chunk.length));
      at += chunk.length;
      yield chunk;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _CountedHandle implements RandomAccessFile {
  _CountedHandle(this._reads, this.path, this._handle);

  final CountedReads _reads;
  @override
  final String path;
  final RandomAccessFile _handle;
  var _at = 0;

  @override
  Future<int> length() => _handle.length();

  @override
  Future<int> position() => _handle.position();

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await _handle.setPosition(position);
    _at = position;
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    final bytes = await _handle.read(count);
    _reads.ranges.add((path: path, start: _at, end: _at + bytes.length));
    _at += bytes.length;
    return bytes;
  }

  @override
  void setPositionSync(int position) {
    _handle.setPositionSync(position);
    _at = position;
  }

  @override
  int readIntoSync(List<int> buffer, [int start = 0, int? end]) {
    final read = _handle.readIntoSync(buffer, start, end);
    _reads.ranges.add((path: path, start: _at, end: _at + read));
    _at += read;
    return read;
  }

  @override
  Future<int> readByte() async {
    final byte = await _handle.readByte();
    _reads.ranges.add((path: path, start: _at, end: _at + 1));
    _at++;
    return byte;
  }

  @override
  Future<void> close() async {
    await _handle.close();
    _reads.onClosed?.call(path);
  }

  @override
  Uint8List readSync(int count) {
    final bytes = _handle.readSync(count);
    _reads.ranges.add((path: path, start: _at, end: _at + bytes.length));
    _at += bytes.length;
    return bytes;
  }

  @override
  void closeSync() {
    _handle.closeSync();
    _reads.onClosed?.call(path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
