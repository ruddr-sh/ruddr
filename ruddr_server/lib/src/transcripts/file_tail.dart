import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'pager.dart';

/// One whole line a [FileTail] read, at [offset] in its file. [text] is
/// null for a line longer than the tail keeps.
final class TailLine {
  const TailLine(this.offset, this.text);

  final int offset;
  final String? text;
}

/// Follows a transcript as its agent appends to it (SPEC §9.3): waits for
/// the file to appear, then reads what each modify event adds and hands on
/// whole lines, keeping a partial line until its newline arrives.
final class FileTail {
  /// Starts following [path] from [from], or from its last whole line when
  /// [from] is null. A file that does not exist yet is read from its start
  /// once it appears.
  FileTail(
    this.path, {
    this.from,
    this.existsPoll = const Duration(milliseconds: 500),
    this.safetyPoll = const Duration(seconds: 2),
    this.maxLine = 32 * 1024 * 1024,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {}) {
    _start();
  }

  final String path;

  /// How often to look for the file until it exists.
  final Duration existsPoll;

  /// How often to look at its length besides the modify events, in case a
  /// file system drops them.
  final Duration safetyPoll;

  /// A line longer than this is handed on as a [TailLine] without text.
  final int maxLine;

  /// Where it started; null for the last whole line at the start.
  final int? from;

  final void Function(String message) _log;
  final _lines = StreamController<List<TailLine>>(sync: true);
  StreamSubscription<FileSystemEvent>? _watch;
  Timer? _timer;
  var _offset = 0;
  var _partial = BytesBuilder(copy: false);
  var _partialStart = 0;
  var _oversized = false;
  var _closed = false;
  var _draining = false;
  var _again = false;

  /// The lines, in batches as they are read. Single-subscription.
  Stream<List<TailLine>> get lines => _lines.stream;

  /// The offset the next read starts at.
  int get offset => _offset;

  /// Where the whole lines it handed on end (S140): the start of the line
  /// it reads next, which a partial line waits at.
  int get wholeTo => _partialStart;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    await _watch?.cancel();
    await _lines.close();
  }

  Future<void> _start() async {
    try {
      await _follow();
    } on FileSystemException catch (error) {
      _log('could not follow $path: $error');
    }
  }

  Future<void> _follow() async {
    final file = File(path);
    var appeared = false;
    while (!_closed && !await file.exists()) {
      appeared = true;
      await Future<void>.delayed(existsPoll);
    }
    if (_closed) return;
    if (from case final int start) {
      _offset = start;
    } else if (appeared) {
      _offset = 0;
    } else {
      final raf = await file.open();
      try {
        _offset = await lastLineEnd(raf, await raf.length());
      } finally {
        await raf.close();
      }
    }
    _partialStart = _offset;
    if (_closed) return;
    _watch = file
        .watch(events: FileSystemEvent.modify)
        .listen((_) => _drain(), onError: (Object error) => _log('$error'));
    _timer = Timer.periodic(safetyPoll, (_) => _drain());
    await _drain();
  }

  /// Reads what the file gained since the last read. Runs one at a time;
  /// an event during a read runs it once more after.
  Future<void> _drain() async {
    if (_closed) return;
    if (_draining) {
      _again = true;
      return;
    }
    _draining = true;
    try {
      do {
        _again = false;
        await _readNew();
      } while (_again && !_closed);
    } on FileSystemException catch (error) {
      _log('could not read $path: $error');
    } finally {
      _draining = false;
    }
  }

  Future<void> _readNew() async {
    final raf = await File(path).open();
    final Uint8List bytes;
    try {
      final length = await raf.length();
      if (length < _offset) {
        _log('$path shrank to $length bytes; reading it again from its start');
        _offset = 0;
        _partial = BytesBuilder(copy: false);
        _partialStart = 0;
        _oversized = false;
      }
      if (length == _offset) return;
      await raf.setPosition(_offset);
      bytes = await raf.read(length - _offset);
    } finally {
      await raf.close();
    }
    final base = _offset;
    _offset += bytes.length;
    final lines = <TailLine>[];
    var start = 0;
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != 0x0a) continue;
      final lineStart = _partialStart;
      if (_oversized || _partial.length + i - start > maxLine) {
        lines.add(TailLine(lineStart, null));
      } else {
        _partial.add(Uint8List.sublistView(bytes, start, i));
        final line = _partial.takeBytes();
        if (line.isNotEmpty) {
          lines.add(
            TailLine(lineStart, utf8.decode(line, allowMalformed: true)),
          );
        }
      }
      _partial = BytesBuilder(copy: false);
      _oversized = false;
      start = i + 1;
      _partialStart = base + start;
    }
    if (start < bytes.length && !_oversized) {
      _partial.add(Uint8List.sublistView(bytes, start));
      if (_partial.length > maxLine) {
        _oversized = true;
        _partial = BytesBuilder(copy: false);
      }
    }
    if (lines.isNotEmpty && !_closed) _lines.add(lines);
  }
}
