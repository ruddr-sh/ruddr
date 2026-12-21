import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Observes the settings reader's filesystem boundary. Files and metadata
/// remain real; a test can hold a completed read or deliver a watch event.
final class SettingsIo {
  final _outside = Zone.current;
  final reads = <String>[];
  final stats = <String>[];
  final watches = <({String path, bool recursive})>[];
  Future<String> Function(String text)? afterRead;
  Stream<FileSystemEvent>? events;

  /// What a stat waits for, given its path, as a test holds one of a
  /// transcript's.
  Future<void> Function(String path)? beforeStat;

  T run<T>(T Function() body) => IOOverrides.runZoned(
    body,
    createFile: (path) => _SettingsFile(
      _outside.run(() => File(path)),
      () => reads.add(path),
      (text) async => await afterRead?.call(text) ?? text,
    ),
    stat: (path) async {
      stats.add(path);
      await beforeStat?.call(path);
      return _outside.run(() => FileStat.statSync(path));
    },
    fsWatch: (path, flags, recursive) {
      watches.add((path: path, recursive: recursive));
      return events ??
          _outside.run(
            () => Directory(path).watch(events: flags, recursive: recursive),
          );
    },
  );
}

final class _SettingsFile implements File {
  _SettingsFile(this.file, this.onRead, this.afterRead);

  final File file;
  final void Function() onRead;
  final Future<String> Function(String) afterRead;

  @override
  String get path => file.path;

  @override
  Directory get parent => file.parent;

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    onRead();
    return afterRead(file.readAsStringSync(encoding: encoding));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'unexpected filesystem access: ${invocation.memberName}',
  );
}
