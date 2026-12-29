import 'dart:io';

/// The files and folders looked at by what runs in [during]: their marks,
/// their kinds, what they hold and what's in them.
final class Looks extends IOOverrides {
  final paths = <String>[];

  /// Those of them opened as files, once for each time.
  final files = <String>[];

  Future<T> during<T>(Future<T> Function() body) =>
      IOOverrides.runWithIOOverrides(body, this);

  T _look<T>(String path, T Function() look) {
    paths.add(path);
    return look();
  }

  @override
  Future<FileStat> stat(String path) => _look(path, () => super.stat(path));

  @override
  FileStat statSync(String path) => _look(path, () => super.statSync(path));

  @override
  Future<FileSystemEntityType> fseGetType(String path, bool followLinks) =>
      _look(path, () => super.fseGetType(path, followLinks));

  @override
  File createFile(String path) {
    files.add(path);
    return _look(path, () => super.createFile(path));
  }

  @override
  Directory createDirectory(String path) =>
      _look(path, () => super.createDirectory(path));
}
