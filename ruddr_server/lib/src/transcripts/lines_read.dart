import '../reads_aside.dart';
import 'file_tail.dart';
import 'launch_reads.dart' show inlineBytes;
import 'transcript_readings.dart' show readLinesOn;

/// What a file's lines told, each taken in its turn ([LinesRead]): plain data,
/// so that a copy of it can read on off the server's loop and come back.
abstract interface class LinesTold {
  /// Takes [line], the file's next.
  void take(String line);
}

/// What the lines of the file at [path] told so far (S868): each ask ([now])
/// reads on from where the last one ended, so it costs what the file gained,
/// never what it holds. It's read whole the first time, and again once it was
/// written anew, as one that shrank ([FileTail.linesOf]), and a stretch longer
/// than [inlineBytes] off the server's loop, by [aside].
///
/// For a file the server writes itself, and in memory alone: a chat's readings
/// of its agent's records are kept across restarts (TranscriptReadings).
final class LinesRead<T extends LinesTold> {
  LinesRead(this.path, {required this.fresh, this.aside = readOnLoop});

  final String path;

  /// What a file no line of which was read yet told.
  final T Function() fresh;

  final ReadAside aside;

  T? _told;

  /// Where its next read starts, and in which writing of the file that is.
  var _to = 0;
  int? _writing;

  /// What its whole lines told by now: [fresh]'s where there's no such file. One
  /// ask at a time.
  ///
  /// Throws what reading it does, and [ReadsOver] as the server stops: the next
  /// ask reads it whole.
  Future<T> now() async {
    final lines = await FileTail.linesOf(path);
    final goesOn =
        lines != null && lines.writing == _writing && lines.to >= _to;
    final from = goesOn ? _to : 0;
    var told = goesOn ? _told ?? fresh() : fresh();
    final to = lines?.to ?? 0;
    // One that fails midway took some of its lines: the next is of it whole.
    _writing = null;
    if (to > from) {
      told = to - from > inlineBytes
          ? await _readAside(aside, path, from, to, told)
          : await _readOn(path, from, to, told);
    }
    _told = told;
    _to = to;
    _writing = lines?.writing;
    return told;
  }

  /// [_readOn], made by [aside]: a function of its own, so that nothing but
  /// what it reads with goes there.
  static Future<T> _readAside<T extends LinesTold>(
    ReadAside aside,
    String path,
    int from,
    int to,
    T told,
  ) => aside(() => _readOn(path, from, to, told));

  static Future<T> _readOn<T extends LinesTold>(
    String path,
    int from,
    int to,
    T told,
  ) async {
    await readLinesOn(path, from, to, told.take);
    return told;
  }
}
