import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ruddr_client/find_words.dart';

import '../generated/protocol.dart';
import '../github/job_log.dart';
import '../whole_file.dart';

/// A check's log as it comes from GitHub (S970): its last [most] bytes held
/// packed, a [piece] at a time, so that a long one takes no more room than
/// that, nor holds the server's loop past a piece of it.
final class LogRead {
  LogRead._(
    this._pieces,
    this._placer, {
    required this.lastLine,
    required this.missingBytes,
  });

  /// How much of a log is kept, at most: the last of it.
  static const most = 20 << 20;

  /// How much of it is packed at a time, and read back for some of its lines.
  static const piece = 64 << 10;

  /// Reads [bytes], a log's as they come, in UTF-8, its job's steps [steps].
  static Future<LogRead> of(
    Stream<List<int>> bytes, {
    required List<ReviewCheckStep> steps,
    int most = LogRead.most,
    int piece = LogRead.piece,
  }) async {
    final pieces = <_Piece>[];
    final placer = StepPlacer(steps);
    var line = 1;
    var held = 0;
    var missing = 0;
    void pack(Uint8List of) {
      final lines = _linesIn(of);
      for (final (at, words) in lines.indexed) {
        placer.take(words, line + at);
      }
      pieces.add((line: line, length: of.length, packed: gzip.encode(of)));
      line += lines.length;
      held += of.length;
      while (held - pieces.first.length >= most) {
        final gone = pieces.removeAt(0).length;
        held -= gone;
        missing += gone;
      }
    }

    var rest = Uint8List(0);
    await for (final came in bytes) {
      final whole =
          (BytesBuilder(copy: false)
                ..add(rest)
                ..add(came))
              .takeBytes();
      var from = 0;
      while (whole.length - from >= piece) {
        // A line longer than a piece goes on as the next.
        final newline = whole.lastIndexOf(_newline, from + piece - 1);
        final to = newline < from ? from + piece : newline + 1;
        pack(Uint8List.sublistView(whole, from, to));
        from = to;
      }
      rest = Uint8List.sublistView(whole, from);
    }
    if (rest.isNotEmpty) pack(rest);
    return LogRead._(
      pieces,
      placer,
      lastLine: line - 1,
      missingBytes: missing,
    );
  }

  final List<_Piece> _pieces;

  final StepPlacer _placer;

  /// The number of its last line, from 1; 0 for an empty log.
  final int lastLine;

  /// How many bytes of its start aren't kept.
  final int missingBytes;

  /// The number of the first line that's kept, from 1.
  int get firstLine => _pieces.isEmpty ? 1 : _pieces.first.line;

  /// Keeps it at [path], a file of gzip's that any program unpacks whole, with
  /// its job's [name], the [commit] that ran on, how it ended, [state], and its
  /// steps: beside it, `<path>.json` says those and what the file holds, and is
  /// written last, so a log without one is no log kept.
  ///
  /// Throws [FileSystemException] where the disk refuses it.
  Future<KeptLog> keep(
    String path, {
    required String name,
    required String? commit,
    required ReviewChecksState state,
  }) async {
    final packed = BytesBuilder(copy: false);
    final places = <_Place>[];
    for (final piece in _pieces) {
      places.add((line: piece.line, at: packed.length));
      packed.add(piece.packed);
    }
    final log = KeptLog._(
      path,
      name: name,
      commit: commit,
      state: state,
      steps: _placer.placed(first: firstLine, last: lastLine),
      lastLine: lastLine,
      missingBytes: missingBytes,
      places: places,
      length: packed.length,
    );
    await writeBytesWhole(path, packed.takeBytes());
    await writeFileWhole(KeptLog._aboutOf(path), jsonEncode(log._toJson()));
    return log;
  }
}

/// A piece of a log: the number of its first line, how long it is, and what
/// gzip makes of it.
typedef _Piece = ({int line, int length, List<int> packed});

/// Where a piece starts: its first line's number, and its place in the file.
typedef _Place = ({int line, int at});

const _newline = 0x0a;

/// The lines of [piece], a log's, its last newline ending the last of them.
List<String> _linesIn(Uint8List piece) {
  final lines = const Utf8Decoder(
    allowMalformed: true,
  ).convert(piece).split('\n');
  return piece.last == _newline ? (lines..removeLast()) : lines;
}

/// A check's log kept with its review (S970), packed in pieces, each a gzip
/// member of its own: some of its lines are read from the pieces that hold them
/// alone, however long it is. BlobText reads a file's lines so too, but one that
/// stands unpacked, and KeptOnce and PackedPatches unpack a file whole.
final class KeptLog {
  KeptLog._(
    this.path, {
    required this.name,
    required this.commit,
    required this.state,
    required this.steps,
    required this.lastLine,
    required this.missingBytes,
    required this._places,
    required this._length,
  });

  /// The log kept at [path] ([LogRead.keep]); null for none there.
  static Future<KeptLog?> at(String path) async {
    final String about;
    try {
      about = await File(_aboutOf(path)).readAsString();
      if (!await File(path).exists()) return null;
    } on PathNotFoundException {
      return null;
    }
    if (jsonDecode(about) case {
      'name': final String name,
      'commit': final Object? commit,
      'state': final String state,
      'steps': final List<Object?> steps,
      'lastLine': final int lastLine,
      'missingBytes': final int missingBytes,
      'places': final List<Object?> places,
      'length': final int length,
    }) {
      return KeptLog._(
        path,
        name: name,
        commit: commit as String?,
        state: ReviewChecksState.fromJson(state),
        steps: [
          for (final step in steps)
            ReviewCheckStep.fromJson(step! as Map<String, Object?>),
        ],
        lastLine: lastLine,
        missingBytes: missingBytes,
        places: [
          for (final place in places)
            if (place case [final int line, final int at]) (line: line, at: at),
        ],
        length: length,
      );
    }
    return null;
  }

  static String _aboutOf(String path) => '$path.json';

  final String path;

  /// Its job's name, the commit that ran on, how it ended, and its steps, each
  /// with its lines here.
  final String name;
  final String? commit;
  final ReviewChecksState state;
  final List<ReviewCheckStep> steps;

  /// As [LogRead] has them.
  final int lastLine;
  final int missingBytes;

  int get firstLine => _places.isEmpty ? 1 : _places.first.line;

  final List<_Place> _places;

  /// How long the file is.
  final int _length;

  Map<String, Object?> _toJson() => {
    'name': name,
    'commit': commit,
    'state': state.name,
    'steps': [for (final step in steps) step.toJson()],
    'lastLine': lastLine,
    'missingBytes': missingBytes,
    'places': [
      for (final (:line, :at) in _places) [line, at],
    ],
    'length': _length,
  };

  /// Its lines [from] to [to], by their numbers, and the number of the first:
  /// those of them it has, as many as [most] bytes hold and one at least, from
  /// the first of them on, or, with [fromLast], from the last of them back.
  ///
  /// Throws [FileSystemException] when it can't be read, as once its review
  /// closed.
  Future<ReviewCheckLines> lines(
    int from,
    int to, {
    required int most,
    bool fromLast = false,
  }) async {
    final first = from < firstLine ? firstLine : from;
    final last = to > lastLine ? lastLine : to;
    if (first > last) return ReviewCheckLines(first: first, lines: const []);
    final start = _pieceOf(first);
    final end = _pieceOf(last);
    final taken = <String>[];
    var bytes = 0;
    final file = await File(path).open();
    try {
      pieces:
      for (var gone = 0; gone <= end - start; gone++) {
        final piece = fromLast ? end - gone : start + gone;
        final number = _places[piece].line;
        final held = [
          for (final (at, line) in (await _unpacked(file, piece)).indexed)
            if (number + at >= first && number + at <= last) line,
        ];
        for (final line in fromLast ? held.reversed : held) {
          bytes += utf8.encode(line).length;
          if (bytes > most && taken.isNotEmpty) break pieces;
          taken.add(line);
        }
      }
    } finally {
      await file.close();
    }
    return ReviewCheckLines(
      first: fromLast ? last - taken.length + 1 : first,
      lines: [
        for (final line in fromLast ? taken.reversed : taken) logLineOf(line),
      ],
    );
  }

  /// The numbers of its lines that hold [words], as every Find reads them
  /// ([FindWords]) and whatever their colours, the first [most] of them, and how
  /// many there are in all: gone through off the server's loop.
  ///
  /// Throws [FileSystemException] as [lines] does.
  Future<ReviewCheckFound> find(String words, {required int most}) {
    if (FindWords.of(words).isEmpty || _places.isEmpty) {
      return Future.value(ReviewCheckFound(lines: const [], all: 0));
    }
    return Isolate.run(() async {
      final wanted = FindWords.of(words);
      final found = <int>[];
      var all = 0;
      final file = await File(path).open();
      try {
        for (final (piece, place) in _places.indexed) {
          for (final (at, line) in (await _unpacked(file, piece)).indexed) {
            if (!lineHolds(logLineOf(line), wanted)) continue;
            all++;
            if (found.length < most) found.add(place.line + at);
          }
        }
      } finally {
        await file.close();
      }
      return ReviewCheckFound(lines: found, all: all);
    }, debugName: 'words in a check\'s log');
  }

  /// Which of its pieces has line [line], one it has.
  int _pieceOf(int line) => _places.lastIndexWhere((it) => it.line <= line);

  /// The lines of its piece [piece], as they were written, read from [file],
  /// its own.
  Future<List<String>> _unpacked(RandomAccessFile file, int piece) async {
    final at = _places[piece].at;
    final end = piece + 1 < _places.length ? _places[piece + 1].at : _length;
    await file.setPosition(at);
    final packed = await file.read(end - at);
    return _linesIn(Uint8List.fromList(gzip.decode(packed)));
  }
}
