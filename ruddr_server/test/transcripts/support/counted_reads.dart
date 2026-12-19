import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// What the files that what [run] starts makes read (S194): each read of
/// a file's bytes, where it starts and where it ends, in order, through a
/// handle or a stream. Its looks at a file, its length, when it was
/// written and its watch, aren't reads. With [only], the files whose path it takes
/// alone are counted, the others as they are.
final class CountedReads {
  CountedReads({this.only});

  /// Whether the file at a path is counted; every one when null.
  final bool Function(String path)? only;

  /// Each read, the file it read, and from where to where.
  final ranges = <({String path, int start, int end})>[];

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
        return only?.call(name) ?? true ? _CountedFile(this, file) : file;
      },
    );
  }
}

final class _CountedFile implements File {
  _CountedFile(this._reads, this._file);

  final CountedReads _reads;
  final File _file;

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _file.exists();

  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<int> length() => _file.length();

  @override
  Future<DateTime> lastModified() => _file.lastModified();

  @override
  Future<FileStat> stat() => _file.stat();

  /// Its changes, as a tail follows them: no read either.
  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => _file.watch(events: events, recursive: recursive);

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _CountedHandle(_reads, path, await _file.open(mode: mode));

  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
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
  Future<void> close() => _handle.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
