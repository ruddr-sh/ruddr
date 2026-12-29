import 'dart:io';
import 'dart:typed_data';

/// A file on the disk that notes in [reads] how many bytes each read of it
/// asks for: what the server's loop takes of it, as an isolate opens the file
/// by its path instead.
final class MeasuredFile implements File {
  MeasuredFile(this._file);

  final File _file;

  final reads = <int>[];

  @override
  String get path => _file.path;

  @override
  Future<int> length() => _file.length();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _MeasuredRead(await _file.open(mode: mode), reads);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _MeasuredRead implements RandomAccessFile {
  _MeasuredRead(this._file, this._reads);

  final RandomAccessFile _file;

  final List<int> _reads;

  @override
  Future<RandomAccessFile> setPosition(int position) =>
      _file.setPosition(position);

  @override
  Future<Uint8List> read(int count) {
    _reads.add(count);
    return _file.read(count);
  }

  @override
  Future<void> close() => _file.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
