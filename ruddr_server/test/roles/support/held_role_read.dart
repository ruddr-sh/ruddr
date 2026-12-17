import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Holds a read of one role's file, the next once [arm]ed with its path
/// unless told to let some go by, until [release]: a read by what [run]'s body starts, a server's too,
/// through [IOOverrides] (mechanics only).
final class HeldRoleRead {
  final _outside = Zone.current;
  final _release = Completer<void>();
  String? _path;
  int _passing = 0;

  /// Whether the held read has begun, its file's text read and not yet
  /// given back.
  bool reached = false;

  /// How many reads of the armed path went by since [arm], each let pass
  /// as it told ([arm]'s `passing`).
  int passed = 0;

  /// Holds the next read of the file at [path], once [passing] reads of
  /// it have gone by.
  void arm(String path, {int passing = 0}) {
    _path = path;
    _passing = passing;
    passed = 0;
  }

  /// Gives the held read its text: it, and every read after it, goes on.
  void release() {
    if (!_release.isCompleted) _release.complete();
  }

  /// Runs [body] with the file at the armed path's next read held.
  Future<T> run<T>(Future<T> Function() body) => IOOverrides.runZoned(
    body,
    createFile: (name) {
      final file = _outside.run(() => File(name));
      return name == _path ? _HeldFile(file, _hold) : file;
    },
  );

  Future<void> _hold() async {
    if (_path == null) return;
    if (_passing > 0) {
      _passing--;
      passed++;
      return;
    }
    _path = null;
    reached = true;
    await _release.future;
  }
}

/// A role's file whose read waits for [hold] once its text is read: the
/// only use a role's read makes of it.
final class _HeldFile implements File {
  _HeldFile(this._file, this._hold);

  final File _file;
  final Future<void> Function() _hold;

  @override
  String get path => _file.path;

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    final text = await _file.readAsString(encoding: encoding);
    await _hold();
    return text;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('a held role file only reads its text');
}
