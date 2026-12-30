import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../reads_aside.dart' show readUntilStop;
import 'review_generated.dart';

/// The longest text the server holds as it reads its lines, in bytes: to
/// find them in one, or to decode it, holds its one loop for some 3 ms on a
/// busy PC. A longer one's stays on the disk ([BlobText.on]).
const longText = 256 << 10;

/// The text of [bytes], as UTF-8, a malformed byte as U+FFFD: decoded aside
/// where they're more than [longText].
Future<String> textIn(Uint8List bytes) =>
    _DiskText._taken(bytes, _DiskText._whole);

/// A file's text as a review reads it: its lines by their numbers, or the
/// whole of it (S835).
abstract interface class BlobText {
  /// One in hand already.
  factory BlobText(String text) = _HeldText;

  /// The text of [file], as UTF-8. One past [longText] is never read whole:
  /// an isolate goes through it once, for where its lines are, and each ask
  /// for some of them reads those, and at most some 128 KB beside them,
  /// however long the lines around them are. The server's isolates share one
  /// heap, so a long file read whole in any of them holds them all while
  /// room is made for it, by 30 to 60 ms for 50 MB.
  ///
  /// [file] is held open: its text is read still once it's deleted.
  ///
  /// Throws [FileSystemException] when it can't be read.
  static Future<BlobText> on(File file) async => await file.length() > longText
      ? await _DiskText.open(file)
      : BlobText(await file.readAsString());

  /// How much of it is kept: the characters of one in hand, the bytes of
  /// one on the disk.
  int get length;

  /// The whole of it.
  Future<String> text();

  /// Where a generator writes its header (`GeneratedCode.headed`): its first
  /// lines, as far as [longText] of them, so a long one among them isn't read
  /// whole for it.
  Future<String> top();

  /// Its lines [from] to [to], from 1, those it has: none past its end, and
  /// none for an empty text, which has no line. Its last newline ends its
  /// last line, as `linesIn` has it.
  Future<List<String>> lines(int from, int to);
}

final class _HeldText implements BlobText {
  _HeldText(this._text);

  final String _text;

  /// Where each of its lines starts, found once, at the first ask.
  late final Uint32List _starts = _startsOf(_text);

  @override
  int get length => _text.length;

  @override
  Future<String> text() async => _text;

  @override
  Future<String> top() async => _text;

  @override
  Future<List<String>> lines(int from, int to) async => linesNow(from, to);

  List<String> linesNow(int from, int to) => [
    for (var line = from; line <= to && line <= _starts.length; line++)
      _text.substring(
        _starts[line - 1],
        line < _starts.length
            ? _starts[line] - 1
            : _text.endsWith('\n')
            ? _text.length - 1
            : _text.length,
      ),
  ];

  static Uint32List _startsOf(String text) {
    final starts = <int>[];
    for (var at = 0; at < text.length;) {
      starts.add(at);
      final end = text.indexOf('\n', at);
      at = end < 0 ? text.length : end + 1;
    }
    return Uint32List.fromList(starts);
  }
}

/// A text left on the disk, in a file held open.
final class _DiskText implements BlobText {
  _DiskText._(this._file, this._found);

  static Future<_DiskText> open(File file) async {
    final open = await file.open();
    try {
      return _DiskText._(open, await _aside(file.path));
    } on Object {
      await open.close();
      rethrow;
    }
  }

  /// Closed by dart:io once nothing holds this.
  final RandomAccessFile _file;

  final _Lines _found;

  /// The read under way, each waiting for the one before, as the file is
  /// read at one place at a time.
  Future<void> _last = Future.value();

  static const _utf8 = Utf8Codec(allowMalformed: true);

  @override
  int get length => _found.length;

  @override
  Future<String> text() => _read(0, length, _whole);

  @override
  Future<String> top() =>
      _read(0, min(_after(GeneratedCode.headerLines), longText), _whole);

  static String _whole(String text) => text;

  @override
  Future<List<String>> lines(int from, int to) async {
    final last = min(to, _found.count);
    if (from > last) return const [];
    final mark = _before(from);
    final before = _found.lines[mark];
    return _read(
      _found.starts[mark],
      _after(last),
      (text) => _HeldText(text).linesNow(from - before, last - before),
    );
  }

  /// The last mark before line [line].
  int _before(int line) => _firstAfter(line) - 1;

  /// Where the first mark after line [line] is; the file's end for none.
  int _after(int line) {
    final mark = _firstAfter(line);
    return mark < _found.starts.length ? _found.starts[mark] : length;
  }

  /// The first mark with line [line] before it; how many there are for none.
  int _firstAfter(int line) {
    var low = 0;
    var high = _found.lines.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_found.lines[middle] < line) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// What [take] makes of the text of its bytes [from] to [to].
  Future<R> _read<R>(int from, int to, R Function(String text) take) {
    final read = _last.then((_) async {
      await _file.setPosition(from);
      return _taken(await _file.read(to - from), take);
    });
    _last = read.then<void>((_) {}, onError: (Object _) {});
    return read;
  }

  /// What [take] makes of the text of [bytes]: in an isolate of its own for
  /// more than [longText] of them, as for a long line asked for, which are
  /// copied there once.
  static Future<R> _taken<R>(Uint8List bytes, R Function(String text) take) {
    R taken() => take(_utf8.decode(bytes));
    return bytes.length > longText
        ? readUntilStop(taken)
        : Future.value(taken());
  }

  /// At most how many lines are between two marks, and how many bytes, but
  /// for a line longer than that, which is alone between its own two.
  static const _linesApart = 64;
  static const _bytesApart = 64 << 10;

  /// However long the file, the server's stop ends it (S983).
  static Future<_Lines> _aside(String path) =>
      readUntilStop(() => _linesOf(path));

  /// Where the lines of the file at [path] are, read through one buffer.
  static _Lines _linesOf(String path) {
    final lines = [0];
    final starts = [0];
    // The lines ended so far, and where the one after them starts.
    var count = 0;
    var start = 0;
    void mark() {
      lines.add(count);
      starts.add(start);
    }

    // The line that starts there ends at [end].
    void ends(int end) {
      if (end - starts.last > _bytesApart && start > starts.last) mark();
      count++;
      start = end;
      if (end - starts.last > _bytesApart ||
          count - lines.last == _linesApart) {
        mark();
      }
    }

    final file = File(path).openSync();
    try {
      final part = Uint8List(longText);
      var length = 0;
      for (int read; (read = file.readIntoSync(part)) > 0; length += read) {
        for (var at = 0; at < read; at++) {
          if (part[at] == _newline) ends(length + at + 1);
        }
      }
      if (start < length) ends(length);
      return (length: length, count: count, lines: lines, starts: starts);
    } finally {
      file.closeSync();
    }
  }

  static const _newline = 0x0A;
}

/// A file's bytes, how many lines they make, and its marks: before each, how
/// many of its [lines] there are, and where the next one [starts]. The first
/// is at its start.
typedef _Lines = ({int length, int count, List<int> lines, List<int> starts});
