import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/credential_files.dart';

/// Holds each removal of a token's file ([CredentialFiles.drop]) by what
/// [run]'s body starts, until [release], through [IOOverrides]: a look at a
/// subscription that's ending, not yet over (L576; mechanics only).
final class HeldDrop {
  final _outside = Zone.current;
  final _release = Completer<void>();

  /// Whether a removal waits, or waited.
  bool reached = false;

  /// Lets every removal go, those waiting and those after.
  void release() {
    if (!_release.isCompleted) _release.complete();
  }

  /// Runs [body] with the removals of the files in a folder named
  /// `credentials`, a world's, held.
  Future<T> run<T>(Future<T> Function() body) => IOOverrides.runZoned(
    body,
    createFile: (name) {
      final file = _outside.run(() => File(name));
      return file.parent.path.endsWith('/credentials')
          ? _HeldFile(file, _hold)
          : file;
    },
  );

  Future<void> _hold() {
    reached = true;
    return _release.future;
  }
}

/// A token's file whose removal waits for [_hold]: its other uses, all
/// [CredentialFiles] makes of it, go on at once.
final class _HeldFile implements File {
  _HeldFile(this._file, this._hold);

  final File _file;
  final Future<void> Function() _hold;

  @override
  String get path => _file.path;

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) =>
      _file.create(recursive: recursive, exclusive: exclusive);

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
  Future<bool> exists() => _file.exists();

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    await _hold();
    return _file.delete(recursive: recursive);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
