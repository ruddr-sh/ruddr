import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZstdDecoderConverter;

import 'launch_reads.dart' show inlineBytes, readApart;

/// How a transcript's file is named, and how one its agent packed away is,
/// beside it.
const _written = '.jsonl';
const _packing = '.zst';

/// The transcript at [path], to be read (S780; SPEC §9.1): the file there,
/// or, where its agent packed it away, what the packed one holds, by the
/// same path, as long, written at the same time and at the same places as
/// before it was packed. Every read of a transcript opens it here.
///
/// Codex packs a rollout it hasn't written in a week: `….jsonl.zst` beside
/// where it was, one zstd frame that states how long it is, the file's date
/// kept, the packed one there before the other goes. As its session is
/// resumed, it writes the `….jsonl` again, the same bytes, takes the packed
/// one away, and goes on from there. So one of the two is always there, and
/// where the `….jsonl` is, it's the one read.
///
/// It's read alone, never written, and what it unpacks stays in memory. A
/// packed one is read from its start whatever is asked of it, so a read
/// near its end is made apart from the server's loop ([readApart]), and
/// what it gave is held a while ([_Held]). One that breaks off holds what
/// comes before that ([brokenTranscript]).
File transcriptAt(String path) =>
    path.endsWith(_written) ? _Transcript(path) : File(path);

/// The transcript that [name], a file's path or its name, is, packed away or
/// not: as it was written; null for no transcript's.
String? transcriptNamed(String name) => switch (name) {
  _ when name.endsWith(_written) => name,
  _ when name.endsWith('$_written$_packing') => name.substring(
    0,
    name.length - _packing.length,
  ),
  _ => null,
};

/// The file that holds the transcript at [path] on the disk: packed away,
/// the packed one; else where it was written, there or not.
Future<File> fileHolding(String path) async {
  final written = File(path);
  if (!path.endsWith(_written) || await written.exists()) return written;
  final packed = File('$path$_packing');
  return await packed.exists() ? packed : written;
}

/// Told of each packed transcript that breaks off, once: its file, and how
/// much of it could be read.
void Function(String path, int read)? brokenTranscript;

/// A transcript that may be packed away: each read goes to its file where
/// it's there, else to its packed one.
final class _Transcript implements File {
  _Transcript(this.path);

  @override
  final String path;

  late final _file = File(path);

  /// What [file] gives of it, or, with no file there, [packed]. Where neither
  /// is there, it was written again between the two, or it's nowhere, as
  /// [file] tells then.
  Future<T> _from<T>(
    Future<T> Function(File file) file,
    T Function(_Packed packed) packed,
  ) async {
    try {
      return await file(_file);
    } on PathNotFoundException {
      final there = await _Packed.of(path);
      return there == null ? file(_file) : packed(there);
    }
  }

  T _fromSync<T>(
    T Function(File file) file,
    T Function(_Packed packed) packed,
  ) {
    try {
      return file(_file);
    } on PathNotFoundException {
      final there = _Packed.ofSync(path);
      return there == null ? file(_file) : packed(there);
    }
  }

  @override
  Future<bool> exists() async =>
      await _file.exists() ||
      await File('$path$_packing').exists() ||
      await _file.exists();

  @override
  bool existsSync() =>
      _file.existsSync() ||
      File('$path$_packing').existsSync() ||
      _file.existsSync();

  @override
  Future<int> length() =>
      _from((file) => file.length(), (packed) => packed.size);

  @override
  int lengthSync() =>
      _fromSync((file) => file.lengthSync(), (packed) => packed.size);

  @override
  Future<DateTime> lastModified() =>
      _from((file) => file.lastModified(), (packed) => packed.modified);

  @override
  DateTime lastModifiedSync() =>
      _fromSync((file) => file.lastModifiedSync(), (packed) => packed.modified);

  @override
  Future<FileStat> stat() async {
    final stat = await _file.stat();
    if (stat.type != FileSystemEntityType.notFound) return stat;
    return await _Packed.of(path) ?? await _file.stat();
  }

  @override
  FileStat statSync() {
    final stat = _file.statSync();
    if (stat.type != FileSystemEntityType.notFound) return stat;
    return _Packed.ofSync(path) ?? _file.statSync();
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      mode != FileMode.read
      ? throw UnsupportedError('a transcript is read alone')
      : _from((file) => file.open(), (packed) => _PackedReader(path, packed));

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      mode != FileMode.read
      ? throw UnsupportedError('a transcript is read alone')
      : _fromSync(
          (file) => file.openSync(),
          (packed) => _PackedReader(path, packed),
        );

  /// Its bytes from [start] up to [end], a piece at a time, as they're
  /// asked for. A packed one is unpacked where it's asked, once from its
  /// start, the server's loop let through as it goes.
  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    var began = false;
    try {
      await for (final piece in _file.openRead(start, end)) {
        began = true;
        yield piece;
      }
      return;
    } on PathNotFoundException {
      if (began) rethrow;
    }
    final packed = await _Packed.of(path);
    yield* packed == null
        ? _file.openRead(start, end)
        : packed.pieces(path, start ?? 0, end);
  }

  @override
  Uri get uri => _file.uri;

  @override
  Directory get parent => _file.parent;

  @override
  bool get isAbsolute => _file.isAbsolute;

  @override
  File get absolute => _Transcript(_file.absolute.path);

  @override
  String toString() => 'Transcript: \'$path\'';

  @override
  Object? noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'a transcript is read alone: ${invocation.memberName}',
  );
}

/// Which writing of a packed file it is: where it is, how long it is there,
/// and when it was written.
typedef _Writing = ({String path, int size, DateTime modified});

/// A packed transcript as it stands, and what a stat of the transcript it
/// holds tells: as long as that is, and written when that was.
final class _Packed implements FileStat {
  _Packed._(this.writing, this._stat, this.size);

  /// The packed one of the transcript at [path]; null for none there, or one
  /// written again meanwhile.
  static Future<_Packed?> of(String path) async {
    final stat = await FileStat.stat('$path$_packing');
    if (stat.type != FileSystemEntityType.file) return null;
    final writing = _writing(path, stat);
    try {
      final size = _sizeOf(writing);
      if (size != null) return _Packed._(writing, stat, size);
      final (bytes: _, :end, :broke) = await _apart(writing.path, _past, _past);
      return _Packed._(writing, stat, _ended(writing, end, broke: broke));
    } on PathNotFoundException {
      return null;
    }
  }

  /// [of], with no wait.
  static _Packed? ofSync(String path) {
    final stat = FileStat.statSync('$path$_packing');
    if (stat.type != FileSystemEntityType.file) return null;
    final writing = _writing(path, stat);
    try {
      final size = _sizeOf(writing);
      if (size != null) return _Packed._(writing, stat, size);
      final (bytes: _, :end, :broke) = _unpacked(writing.path, _past, _past);
      return _Packed._(writing, stat, _ended(writing, end, broke: broke));
    } on PathNotFoundException {
      return null;
    }
  }

  static _Writing _writing(String path, FileStat stat) => (
    path: '$path$_packing',
    size: stat.size,
    modified: stat.modified,
  );

  /// Further than any transcript goes: what reads one to its end.
  static const _past = 1 << 62;

  /// Where what a packed one holds ends, as a read of it told, by its
  /// writing: of one that broke off, or states no length.
  static final _ends = <_Writing, int>{};

  /// How long what a packed one holds is, as it states, by its writing, null
  /// for one that states nothing: read once, so a look at one that stands as it
  /// did opens nothing (S1018).
  static final _stated = <_Writing, int?>{};

  /// How long what [writing] holds is, as a read of it told, else as it
  /// states; null where nothing tells yet.
  static int? _sizeOf(_Writing writing) {
    if (_ends[writing] case final end?) return end;
    if (_stated.containsKey(writing)) return _stated[writing];
    final raf = File(writing.path).openSync();
    try {
      return _stated[writing] = _statedIn(raf.readSync(18), writing.size);
    } finally {
      raf.closeSync();
    }
  }

  /// Takes that a read of [writing] ended at [end], its own end or, where it
  /// [broke] off, what comes before that: told once ([brokenTranscript]).
  static int _ended(_Writing writing, int end, {required bool broke}) {
    if (_ends[writing] == null && broke) {
      brokenTranscript?.call(writing.path, end);
    }
    return _ends[writing] = end;
  }

  /// What it holds from [from] up to [to], a piece at a time, unpacked once
  /// from its start, the server's loop let through as it goes; the file at
  /// [path]'s, where its agent wrote that again before this began.
  Stream<List<int>> pieces(String path, int from, int? to) async* {
    final end = min(to ?? size, size);
    final _Unpacking unpacking;
    try {
      unpacking = _Unpacking(writing.path);
    } on PathNotFoundException {
      yield* File(path).openRead(from, to);
      return;
    }
    try {
      var since = 0;
      while (unpacking.at < end) {
        final skips = unpacking.at < from;
        final piece = unpacking.next(skips ? min(from, end) : end);
        if (piece == null) return;
        since += piece.length;
        if (since > inlineBytes) {
          since = 0;
          await Future<void>.delayed(Duration.zero);
        }
        if (!skips) yield piece;
      }
    } finally {
      unpacking.close();
    }
  }

  final _Writing writing;
  final FileStat _stat;

  @override
  final int size;

  @override
  FileSystemEntityType get type => FileSystemEntityType.file;

  @override
  DateTime get modified => writing.modified;

  @override
  DateTime get changed => _stat.changed;

  @override
  DateTime get accessed => _stat.accessed;

  @override
  int get mode => _stat.mode;

  @override
  String modeString() => _stat.modeString();
}

/// How much the zstd frame that starts with [head] states it holds (RFC
/// 8878, Frame_Header), in a file [size] bytes long; null where it states
/// nothing, or more than one that long can hold, or [head] starts none.
int? _statedIn(Uint8List head, int size) {
  const magic = [0x28, 0xb5, 0x2f, 0xfd];
  if (head.length < 6) return null;
  for (final (i, byte) in magic.indexed) {
    if (head[i] != byte) return null;
  }
  final flags = head[4];
  final oneSegment = flags & 0x20 != 0;
  final at = 5 + (oneSegment ? 0 : 1) + const [0, 1, 2, 4][flags & 3];
  final length = switch (flags >> 6) {
    0 => oneSegment ? 1 : 0,
    1 => 2,
    2 => 4,
    _ => 8,
  };
  if (length == 0 || head.length < at + length) return null;
  var stated = length == 2 ? 256 : 0;
  for (var i = 0; i < length; i++) {
    stated += head[at + i] << (8 * i);
  }
  // A block takes 3 bytes at least, and holds 128 KB at most.
  return stated < 0 || stated ~/ (128 * 1024) > size ~/ 3 ? null : stated;
}

/// What a read of a packed file gave: the bytes asked for, where it ended,
/// and whether the file [broke] off there.
typedef _Unpacked = ({Uint8List bytes, int end, bool broke});

/// What the packed file at [path] holds from [from] up to [to], read from
/// its start: short where it holds no more, or breaks off.
_Unpacked _unpacked(String path, int from, int to) {
  final unpacking = _Unpacking(path);
  try {
    final bytes = unpacking.take(from, to);
    return (bytes: bytes, end: unpacking.at, broke: unpacking.broke);
  } finally {
    unpacking.close();
  }
}

/// [_unpacked], apart from the server's loop.
Future<_Unpacked> _apart(String path, int from, int to) =>
    readApart(() => _unpacked(path, from, to), of: transcriptNamed(path));

/// One read of a packed file from its start, a piece at a time: neither
/// what's packed nor what it holds is ever in memory whole.
final class _Unpacking {
  _Unpacking(String path) : _raf = File(path).openSync();

  final RandomAccessFile _raf;
  final _pieces = _Pieces();
  late final _unpacker = const ZstdDecoderConverter().startChunkedConversion(
    _pieces,
  );
  final _packed = Uint8List(64 * 1024);

  /// How much it reads next: little at first, as a list of sessions wants
  /// the first line of each alone, then twice as much each time.
  var _reads = 1024;
  var _over = false;

  /// Where the next piece starts in what it holds.
  var at = 0;

  /// Whether it broke off where it ended.
  var broke = false;

  /// Its next piece, none past [to]; null once it ended.
  Uint8List? next(int to) {
    while (_pieces.held.isEmpty) {
      if (_over) return null;
      _readOn();
    }
    var piece = _pieces.held.removeFirst();
    if (piece.length > to - at) {
      _pieces.held.addFirst(Uint8List.sublistView(piece, to - at));
      piece = Uint8List.sublistView(piece, 0, to - at);
    }
    at += piece.length;
    return piece;
  }

  /// What it holds from [from], which it hasn't passed, up to [to].
  Uint8List take(int from, int to) {
    while (at < from && next(from) != null) {}
    final bytes = Uint8List(at < from ? 0 : to - from);
    var filled = 0;
    while (filled < bytes.length) {
      final piece = next(to);
      if (piece == null) return bytes.sublist(0, filled);
      bytes.setAll(filled, piece);
      filled += piece.length;
    }
    return bytes;
  }

  void _readOn() {
    final read = _raf.readIntoSync(_packed, 0, _reads);
    _reads = min(2 * _reads, _packed.length);
    try {
      if (read > 0) {
        return _unpacker.add(Uint8List.sublistView(_packed, 0, read));
      }
      _unpacker.close();
    } on Object {
      // Whatever its bytes make the unpacker say, it can't be read on.
      broke = true;
    }
    _over = true;
  }

  void close() => _raf.closeSync();
}

/// The pieces an unpacker gave that weren't read yet: copies, as their bytes
/// are its own, which it goes on with.
final class _Pieces implements Sink<List<int>> {
  final held = ListQueue<Uint8List>();

  @override
  void add(List<int> piece) => held.add(Uint8List.fromList(piece));

  @override
  void close() {}
}

/// What packed transcripts are unpacked in, each read from its start to that
/// window's end: most hold no more than the first.
const _window = 32 * 1024 * 1024;

/// The windows the server's loop read last, so a chat opened, and paged back
/// through, unpacks its transcript once: [_most] bytes of them at most, each
/// let go once nothing asked for it in [_while].
abstract final class _Held {
  static const _most = 2 * _window;
  static const _while = Duration(minutes: 1);

  /// By the packed file's writing, the one read last at the end, each with
  /// what lets it go.
  static final _windows = <(_Writing, int), ({Uint8List bytes, Timer letGo})>{};

  /// Those being read, one read for all that ask.
  static final _reads = <(_Writing, int), Future<Uint8List>>{};

  /// What [packed] holds from [at] up to [to], or as much of it as one window
  /// does; short where it breaks off.
  ///
  /// Its start alone, where no window holds it, is unpacked by itself and
  /// kept nowhere: a list of sessions reads the start of each, and would
  /// unpack them all, a chat you're reading let go for them.
  static Future<Uint8List> take(_Packed packed, int at, int to) async {
    final index = at ~/ _window;
    final key = (packed.writing, index);
    if (to <= inlineBytes &&
        !_windows.containsKey(key) &&
        !_reads.containsKey(key)) {
      return _readTo(packed.writing, at, to);
    }
    final window = await _of(packed.writing, index, packed.size);
    final from = at % _window;
    // A copy, so that no reader keeps the window.
    return from >= window.length
        ? Uint8List(0)
        : window.sublist(from, min(window.length, from + to - at));
  }

  /// The window [index] of [writing], which holds [size] bytes; short where
  /// it breaks off.
  static Future<Uint8List> _of(_Writing writing, int index, int size) {
    final key = (writing, index);
    if (_windows[key]?.bytes case final window?) {
      _hold(key, window);
      return Future.value(window);
    }
    return _reads[key] ??= _read(writing, index, size).whenComplete(() {
      _reads.remove(key);
    });
  }

  static Future<Uint8List> _read(_Writing writing, int index, int size) async {
    final from = index * _window;
    final bytes = await _readTo(writing, from, min(from + _window, size));
    _hold((writing, index), bytes);
    return bytes;
  }

  /// What [writing] holds from [from] up to [to], unpacked apart where that's
  /// far in.
  static Future<Uint8List> _readTo(_Writing writing, int from, int to) async {
    final (:bytes, :end, :broke) = to <= inlineBytes
        ? _unpacked(writing.path, from, to)
        : await _apart(writing.path, from, to);
    if (end < to) _Packed._ended(writing, end, broke: broke);
    return bytes;
  }

  static void _hold((_Writing, int) key, Uint8List window) {
    _drop(key);
    _windows[key] = (bytes: window, letGo: Timer(_while, () => _drop(key)));
    var held = 0;
    for (final MapEntry(:key, :value) in _windows.entries.toList().reversed) {
      held += value.bytes.length;
      if (held > _most) _drop(key);
    }
  }

  static void _drop((_Writing, int) key) =>
      _windows.remove(key)?.letGo.cancel();
}

/// A packed transcript open to be read, at any place, as its file would be.
/// Where its agent writes its file again meanwhile, it goes on in that one.
///
/// Read with no wait, as a read apart does, it unpacks where it's asked, on
/// from where it was wherever it can, and holds its last two windows itself.
final class _PackedReader implements RandomAccessFile {
  _PackedReader(this.path, this._packed);

  @override
  final String path;
  final _Packed _packed;

  /// Its file, written again since.
  RandomAccessFile? _file;

  _Unpacking? _unpacking;
  final _own = <int, Uint8List>{};
  var _at = 0;

  @override
  Future<int> length() => Future.value(_packed.size);

  @override
  int lengthSync() => _packed.size;

  @override
  Future<int> position() => Future.value(_at);

  @override
  int positionSync() => _at;

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    _at = position;
    return this;
  }

  @override
  void setPositionSync(int position) => _at = position;

  @override
  Future<Uint8List> read(int count) async {
    final read = BytesBuilder(copy: false);
    final to = min(_at + count, _packed.size);
    while (_at < to) {
      Uint8List bytes;
      try {
        bytes = _file == null
            ? await _Held.take(_packed, _at, to)
            : await (await _file!.setPosition(_at)).read(to - _at);
      } on PathNotFoundException {
        if (_file != null) rethrow;
        _file = await File(path).open();
        continue;
      }
      if (bytes.isEmpty) break;
      read.add(bytes);
      _at += bytes.length;
    }
    return read.takeBytes();
  }

  @override
  Uint8List readSync(int count) {
    final read = BytesBuilder(copy: false);
    final to = min(_at + count, _packed.size);
    while (_at < to) {
      Uint8List bytes;
      try {
        bytes = _file == null
            ? _ownTo(to)
            : (_file!..setPositionSync(_at)).readSync(to - _at);
      } on PathNotFoundException {
        if (_file != null) rethrow;
        _file = File(path).openSync();
        continue;
      }
      if (bytes.isEmpty) break;
      read.add(bytes);
      _at += bytes.length;
    }
    return read.takeBytes();
  }

  /// What its own window, the one it stands in, holds from there up to [to]:
  /// a copy, so that no reader keeps the window.
  Uint8List _ownTo(int to) {
    final window = _ownWindow(_at ~/ _window);
    final from = _at % _window;
    return from >= window.length
        ? Uint8List(0)
        : window.sublist(from, min(window.length, from + to - _at));
  }

  Uint8List _ownWindow(int index) {
    var window = _own.remove(index);
    if (window == null) {
      if (_own.length > 1) _own.remove(_own.keys.first);
      final from = index * _window;
      if (_unpacking == null || _unpacking!.at > from) {
        _unpacking?.close();
        _unpacking = null;
        _unpacking = _Unpacking(_packed.writing.path);
      }
      window = _unpacking!.take(from, min(from + _window, _packed.size));
    }
    return _own[index] = window;
  }

  @override
  Future<int> readByte() async => (await read(1)).firstOrNull ?? -1;

  @override
  int readByteSync() => readSync(1).firstOrNull ?? -1;

  @override
  Future<int> readInto(List<int> buffer, [int start = 0, int? end]) async {
    final bytes = await read((end ?? buffer.length) - start);
    buffer.setAll(start, bytes);
    return bytes.length;
  }

  @override
  int readIntoSync(List<int> buffer, [int start = 0, int? end]) {
    final bytes = readSync((end ?? buffer.length) - start);
    buffer.setAll(start, bytes);
    return bytes.length;
  }

  @override
  Future<void> close() async {
    _unpacking?.close();
    await _file?.close();
  }

  @override
  void closeSync() {
    _unpacking?.close();
    _file?.closeSync();
  }

  @override
  Object? noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'a transcript is read alone: ${invocation.memberName}',
  );
}
