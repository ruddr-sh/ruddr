import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Runs [body], the file at [path] saved anew as [saved], whole, as an
/// editor saves it, the moment what [body] starts comes to keep that file,
/// as its size is asked first, or it's copied: as a save lands while a
/// version is written from it. Its other files, and the file's other reads,
/// go on as they are.
Future<T> savedOnCopy<T>(
  String path,
  String saved,
  Future<T> Function() body,
) {
  final outside = Zone.current;
  var isSaved = false;
  return IOOverrides.runZoned(
    body,
    createFile: (name) {
      final file = outside.run(() => File(name));
      if (name != path) return file;
      return _SavedOnCopy(file, () async {
        if (isSaved) return;
        isSaved = true;
        final next = outside.run(() => File('$path.save'));
        await next.writeAsString(saved, flush: true);
        await next.rename(path);
      });
    },
  );
}

/// The file [savedOnCopy] watches: its size, asked as it's to be kept, and
/// its copy wait for the save first.
final class _SavedOnCopy implements File {
  _SavedOnCopy(this._file, this._beforeCopy);

  final File _file;
  final Future<void> Function() _beforeCopy;

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _file.exists();

  @override
  Future<String> resolveSymbolicLinks() => _file.resolveSymbolicLinks();

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      _file.readAsString(encoding: encoding);

  @override
  Future<int> length() async {
    await _beforeCopy();
    return _file.length();
  }

  @override
  Future<File> copy(String newPath) async {
    await _beforeCopy();
    return _file.copy(newPath);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'unexpected filesystem access: ${invocation.memberName}',
  );
}
