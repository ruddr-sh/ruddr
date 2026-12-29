import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Runs [body], the thread file at [path] taking its first save alone, as
/// a disk that fills after it would: each save after it fails, the file
/// left as the first wrote it. Its other files, and the file's reads, go
/// on as they are.
Future<T> savedOnce<T>(String path, Future<T> Function() body) {
  final outside = Zone.current;
  var saves = 0;
  return IOOverrides.runZoned(
    body,
    createFile: (name) {
      final file = outside.run(() => File(name));
      // A thread file is saved whole: written beside it, then moved over it.
      if (name != '$path.part') return file;
      return _SavedOnce(file, () => ++saves > 1);
    },
  );
}

/// Runs [body] on a disk that can only be read, as far as a thread file's
/// saves go: each fails as such a disk's does, the file left as it was. Its
/// other files, and the file's reads, go on as they are.
Future<T> savedNever<T>(Future<T> Function() body) {
  final outside = Zone.current;
  return IOOverrides.runZoned(
    body,
    createFile: (name) {
      final file = outside.run(() => File(name));
      return name.endsWith('.part') ? _SavedNever(file) : file;
    },
  );
}

/// The copy a thread file's save writes beside it, on a disk that can only
/// be read ([savedNever]).
final class _SavedNever implements File {
  _SavedNever(this._file);

  final File _file;

  @override
  String get path => _file.path;

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) => throw FileSystemException(
    'Cannot open file',
    path,
    const OSError('Read-only file system', 30),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'unexpected filesystem access: ${invocation.memberName}',
  );
}

/// The copy [savedOnce] watches: its move over the thread file fails once
/// one went.
final class _SavedOnce implements File {
  _SavedOnce(this._file, this._refused);

  final File _file;

  /// Whether this save is refused, asked as each is made.
  final bool Function() _refused;

  @override
  String get path => _file.path;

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

  @override
  Future<File> rename(String newPath) async {
    if (_refused()) {
      throw FileSystemException('the disk took no second save', newPath);
    }
    return _file.rename(newPath);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'unexpected filesystem access: ${invocation.memberName}',
  );
}
