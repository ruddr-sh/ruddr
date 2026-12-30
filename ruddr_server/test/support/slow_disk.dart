import 'dart:async';
import 'dart:io';

/// A disk that answers nothing of the files at [paths] to what [run]
/// starts, until [answer]; to anything else it answers at once.
final class SlowDisk {
  SlowDisk(this.paths);

  final Set<String> paths;

  /// Those of [paths] it was asked after, and hasn't answered of.
  final asked = <String>{};

  final _answered = Completer<void>();

  void answer() {
    asked.clear();
    if (!_answered.isCompleted) _answered.complete();
  }

  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (path) {
        final file = outside.run(() => File(path));
        return paths.contains(path) ? _SlowFile(file, this) : file;
      },
    );
  }

  Future<void> _answersOf(String path) {
    if (!_answered.isCompleted) asked.add(path);
    return _answered.future;
  }
}

final class _SlowFile implements File {
  _SlowFile(this._file, this._disk);

  final File _file;
  final SlowDisk _disk;

  Future<T> _once<T>(Future<T> Function() ask) =>
      _disk._answersOf(path).then((_) => ask());

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _once(_file.exists);

  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<int> length() => _once(_file.length);

  @override
  Future<FileStat> stat() => _once(_file.stat);

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      _once(() => _file.open(mode: mode));

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) => _once(() => _file.writeAsBytes(bytes, mode: mode, flush: flush));

  @override
  Future<File> rename(String newPath) => _once(() => _file.rename(newPath));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
