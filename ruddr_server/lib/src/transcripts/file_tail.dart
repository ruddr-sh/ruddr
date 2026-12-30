import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../file_watch.dart';
import '../reads_aside.dart' show ReadsOver;
import '../said_duration.dart';
import '../serial.dart';
import 'entry.dart' show TranscriptEntry;
import 'packed_transcript.dart';
import 'pager.dart';

/// Where a file's whole lines end, as [FileTail.linesOf] tells it
/// (S194): [to], just past its last newline, and [writing], which writing
/// of the file that is, another once it was written anew.
typedef WholeLines = ({int to, int writing});

/// One whole line a [FileTail] read, at [offset] in its file. [text] is
/// null for a line longer than the tail keeps. [entry] is it parsed, for one
/// read back off the server's loop (S840).
final class TailLine {
  const TailLine(this.offset, this.text, {this.entry});

  final int offset;
  final String? text;
  final TranscriptEntry? entry;
}

/// Follows a transcript as its agent appends to it (SPEC §9.3): waits for
/// the file to appear, then reads what each modify event adds and hands on
/// whole lines, keeping a partial line until its newline arrives.
///
/// Where a file's whole lines end is one reading of it for every reader
/// (S194, [linesOf]): what reads a transcript back from its end, or on
/// from where it read, asks it, as a tail starts there.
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
  }) : _log = log ?? ((_) {}),
       // As the tail is made, not as it first looks: a file that appears
       // in between was written after it, whole (S253).
       _absentAtStart = from == null && !transcriptAt(path).existsSync() {
    _start();
  }

  final String path;

  /// How often to look for the file until it exists.
  final Duration existsPoll;

  /// How often to look at its length besides the modify events, in case a
  /// file system drops them, or its watch fails or can't start.
  final Duration safetyPoll;

  /// A line longer than this is handed on as a [TailLine] without text.
  final int maxLine;

  /// Where it started; null for the last whole line at the start.
  final int? from;

  /// Whether, with no [from], [path] wasn't there as the tail was made: it
  /// is read from its start once it appears.
  final bool _absentAtStart;

  final void Function(String message) _log;
  final _lines = StreamController<List<TailLine>>(sync: true);
  StreamSubscription<FileSystemEvent>? _watch;

  /// Its looks, every [_period].
  Timer? _timer;
  Duration? _period;

  /// Whether it has begun to follow the file, once it was there.
  var _follows = false;

  /// Whether its start is over: its first read made, or its file one it
  /// can't follow.
  var _started = false;

  /// What waits for its first read ([caughtUp]); null for nothing.
  Completer<void>? _firstRead;

  /// Whether its file's watch failed: it's read every [safetyPoll] alone.
  var _watchFailed = false;
  var _offset = 0;
  var _partial = BytesBuilder(copy: false);
  var _partialStart = 0;
  var _oversized = false;

  /// The [checked] bytes before [wholeTo], or as many as there are, and
  /// the last [checked] of those read past it, a partial line's (S354).
  var _before = Uint8List(0);
  var _pendingTail = Uint8List(0);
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

  /// The [checked] bytes before [wholeTo], or as many as there are, as
  /// its file held them as they were read (S354): what a scan that its
  /// lines moved marks its place by ([markOf]), as a read of the file's
  /// bytes does.
  Uint8List get wholeBefore => _before;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _letGo();
    _timer?.cancel();
    await _watch?.cancel();
    await _lines.close();
  }

  Future<void> _start() async {
    try {
      await _follow();
    } on FileSystemException catch (error) {
      _log('could not follow $path: $error');
    } finally {
      _started = true;
      _letGo();
    }
  }

  /// Lets go what waits for its first read.
  void _letGo() {
    _firstRead?.complete();
    _firstRead = null;
  }

  Future<void> _follow() async {
    final file = transcriptAt(path);
    var appeared = false;
    while (!_closed && !await file.exists()) {
      appeared = true;
      // Gone since it was waited for; one written since this look isn't.
      if (!file.existsSync()) _letGo();
      await Future<void>.delayed(existsPoll);
    }
    if (_closed) return;
    if (from case final int start) {
      _offset = start;
    } else if (_absentAtStart || appeared) {
      _offset = 0;
    } else {
      _offset = await wholeToOf(path) ?? 0;
    }
    _partialStart = _offset;
    // What stands before where it starts, for where its whole lines end
    // (S354; [wholeBefore]).
    if (_offset > 0) {
      final raf = await file.open();
      try {
        await raf.setPosition(max(0, _offset - checked));
        _before = await raf.read(min(_offset, checked));
      } finally {
        await raf.close();
      }
    }
    if (_closed) return;
    _follows = true;
    await _drain();
  }

  /// Follows the file its agent writes, while it's there, by its watch and a
  /// look every [safetyPoll]. One its agent packed away is written again as
  /// its session is resumed, another file by the same name (S780;
  /// transcriptAt), so it's looked for every [existsPoll], as one that isn't
  /// there yet is, and followed from the look that finds it.
  void _watchWritten() {
    if (_closed) return;
    final file = File(path);
    final written = _watch != null || file.existsSync();
    _lookEvery(written ? safetyPoll : existsPoll);
    if (!written || _watch != null || _watchFailed) return;
    _watch = watched(() => file.watch(events: FileSystemEvent.modify)).listen(
      (_) => _drain(),
      onError: (Object error) {
        _watchFailed = true;
        _log(
          'could not watch $path, reading it every '
          '${saidDuration(safetyPoll)}: $error',
        );
      },
      // The file it watched is gone: packed away, or another by its name.
      onDone: () {
        _watch = null;
        _lookEvery(existsPoll);
      },
    );
  }

  /// Looks at the file every [period] from now on: for what it gained, or,
  /// every [existsPoll], for the file alone, as a packed one gains nothing.
  void _lookEvery(Duration period) {
    if (_period == period) return;
    _period = period;
    _timer?.cancel();
    _timer = Timer.periodic(period, (_) {
      if (period == safetyPoll || File(path).existsSync()) _drain();
    });
  }

  /// Reads what the file holds now, and completes once each whole line
  /// it held is told (S219): what a reader needs read before it decides,
  /// as hc's error on its agent. For a file that's there and that it
  /// doesn't follow yet, that's its first read (S847). Nothing to wait for
  /// with no file there, one it can't follow, or once it's closed or the
  /// server stops: what waits then goes on, and what settles something by its
  /// lines reads them itself, which a stop cuts ([ReadsOver]; S983).
  Future<void> caughtUp() {
    if (_follows) return _drain();
    if (_closed || _started || !transcriptAt(path).existsSync()) {
      return Future.value();
    }
    return (_firstRead ??= Completer<void>()).future;
  }

  /// The read under way, with the one an event during it runs after.
  Future<void> _reading = Future.value();

  /// Reads what the file gained since the last read. Runs one at a time;
  /// an event during a read runs it once more after, which the read under
  /// way's future waits for too. None once the server stops (S983): what's
  /// written from then on is the next start's to read.
  Future<void> _drain() {
    if (_closed || ReadsOver.stands) return Future.value();
    if (_draining) {
      _again = true;
      return _reading;
    }
    _draining = true;
    return _reading = () async {
      try {
        do {
          _again = false;
          // Watched first, so nothing written past what it reads is missed.
          _watchWritten();
          await _readNew();
        } while (_again && !_closed && !ReadsOver.stands);
      } on FileSystemException catch (error) {
        _log('could not read $path: $error');
      } finally {
        _draining = false;
      }
    }();
  }

  /// What [linesOf] read of each file, by its path: how long it was and
  /// when it was written as it read it, what it told of its lines, and the
  /// mark of the [checked] bytes before where they end.
  static final _read =
      <String, ({int length, DateTime written, WholeLines lines, int mark})>{};

  /// The asks of each file, one at a time.
  static final _asks = KeyedSerial<String>('transcript asks');

  /// How many writings of files [linesOf] told apart: each takes the next.
  static var _writings = 0;

  /// How far back [linesOf] reads at a time.
  static const _back = 64 * 1024;

  /// How many bytes before where a file's whole lines end [linesOf] holds
  /// to, as its mark: what tells a file written on from one written anew.
  static const checked = 1024;

  /// Where the whole lines of the file at [path] end, as [linesOf] tells
  /// it: 0 when it has none, null when it isn't there, or [budget] runs
  /// out first. With a [floor], as [linesOf] takes one.
  static Future<int?> wholeToOf(
    String path, {
    ReadBudget? budget,
    int floor = 0,
  }) async => (await linesOf(path, budget: budget, floor: floor))?.to;

  /// Where the whole lines of the file at [path] end now, just past its
  /// last newline, so a line still being written is left out, and which
  /// writing of it that is (S194); null when it isn't there or isn't a
  /// file.
  ///
  /// One reading of each file, whoever asks, one ask at a time: it keeps
  /// how long the file was and when it was written, and reads it again
  /// only once that changed. A file at least as long as it was, the
  /// [checked] bytes before where its whole lines ended standing as they
  /// were, was written on: it is read only through what it gained, back
  /// from its end to where it was, the same writing. One as long is one an
  /// append is being written to, as that moves the file's time just before
  /// its length (L588). One shorter, or with those bytes changed, was
  /// written anew: it is read back from its end as at first, another
  /// writing. One written anew, as long or longer, with those bytes the
  /// same goes unseen. What it reads counts against [budget]: when that
  /// runs out before its lines' end is found, null, and nothing is kept;
  /// when it runs out before its mark is read, its end is told, another
  /// writing, and nothing is kept.
  ///
  /// With a [floor], where a read before found its whole lines ended, as a
  /// chat's row keeps it (S301), a file at least as long is read only past
  /// it: its lines end there or after. What it keeps of the file is neither
  /// checked nor kept then, which would read before the floor, and its end
  /// is told as another writing.
  static Future<WholeLines?> linesOf(
    String path, {
    ReadBudget? budget,
    int floor = 0,
  }) => _asks.run(path, () => _linesOf(path, budget, floor));

  /// Lets go of what [linesOf] read of the files at [paths], as a chat's
  /// once it's deleted: an ask reads each anew.
  static Future<void> forget(Iterable<String> paths) => Future.wait([
    for (final path in paths) _asks.run(path, () async => _read.remove(path)),
  ]);

  static Future<WholeLines?> _linesOf(
    String path,
    ReadBudget? budget,
    int floor,
  ) async {
    final stat = await transcriptAt(path).stat();
    if (stat.type != FileSystemEntityType.file) {
      _read.remove(path);
      return null;
    }
    // Past where a read before found its lines ended alone (S301): what's
    // kept of it is neither checked nor kept, which would read before it.
    if (floor > 0 && stat.size >= floor) {
      final raf = await transcriptAt(path).open();
      try {
        final end = await _lastLineEnd(raf, stat.size, after: floor, budget);
        if (end == null) return null;
        return (to: end.found ?? floor, writing: ++_writings);
      } finally {
        await raf.close();
      }
    }
    final was = _read[path];
    if (was != null &&
        stat.size == was.length &&
        stat.modified == was.written) {
      return was.lines;
    }
    final raf = await transcriptAt(path).open();
    try {
      final wentOn =
          was != null &&
          stat.size >= was.length &&
          await _markOf(raf, was.lines.to, budget) == was.mark;
      final end = await _lastLineEnd(
        raf,
        stat.size,
        after: wentOn ? was.length : 0,
        budget,
      );
      if (end == null) return null;
      final to = end.found ?? (wentOn ? was.lines.to : 0);
      final mark = wentOn && to == was.lines.to
          ? was.mark
          : await _markOf(raf, to, budget, end.last, end.lastAt);
      final lines = (to: to, writing: wentOn ? was.lines.writing : ++_writings);
      // With no room left in [budget] for its mark, it's told, not kept.
      if (mark == null) return lines;
      _read[path] = (
        length: stat.size,
        written: stat.modified,
        lines: lines,
        mark: mark,
      );
      return lines;
    } finally {
      await raf.close();
    }
  }

  /// Where [raf]'s last newline ends, read back from [size] to [after]:
  /// [found] past it, null for none there, with the bytes it was found in
  /// and where they start; null when [budget] runs out first. A last line
  /// longer than one part is read back no further once the server stops
  /// ([ReadsOver]; S983).
  static Future<({int? found, Uint8List? last, int lastAt})?> _lastLineEnd(
    RandomAccessFile raf,
    int size,
    ReadBudget? budget, {
    required int after,
  }) async {
    int? found;
    // The bytes the newline was found in, and where they start.
    Uint8List? last;
    var lastAt = 0;
    var stop = size;
    while (stop > after && found == null) {
      if (stop < size && ReadsOver.stands) throw ReadsOver();
      var start = max(after, stop - _back);
      if (budget != null) {
        if (budget.spent) return null;
        start = max(start, stop - budget.left);
      }
      await raf.setPosition(start);
      final bytes = await raf.read(stop - start);
      budget?.take(bytes.length);
      final newline = bytes.lastIndexOf(0x0a);
      if (newline >= 0) {
        found = start + newline + 1;
        last = bytes;
        lastAt = start;
      }
      stop = start;
    }
    return (found: found, last: last, lastAt: lastAt);
  }

  /// The mark of the [checked] bytes before [to] that [raf] reads, or as
  /// many as there are: from [held], bytes read from [heldAt], where they
  /// hold them, else read now, counted against [budget]; null when what
  /// [budget] has left can't cover them.
  static Future<int?> _markOf(
    RandomAccessFile raf,
    int to,
    ReadBudget? budget, [
    Uint8List? held,
    int heldAt = 0,
  ]) async {
    final from = max(0, to - checked);
    final Uint8List bytes;
    if (held != null && from >= heldAt && to <= heldAt + held.length) {
      bytes = Uint8List.sublistView(held, from - heldAt, to - heldAt);
    } else {
      if (budget != null && budget.left < to - from) return null;
      await raf.setPosition(from);
      bytes = await raf.read(to - from);
      budget?.take(bytes.length);
    }
    return markOf(bytes);
  }

  /// The mark of [bytes], FNV-1a's of 32 bits: what [linesOf] tells a file
  /// written on from one written anew by, from the [checked] bytes before
  /// where its whole lines end, and a transcript's kept scan the
  /// transcript it was read from (S354; KeptScan.mark).
  static int markOf(List<int> bytes) {
    var mark = 0x811c9dc5;
    for (final byte in bytes) {
      mark = ((mark ^ byte) * 0x01000193) & 0xffffffff;
    }
    return mark;
  }

  /// The last [checked] bytes of [first] followed by [then], or as many as
  /// there are: what stands before where a read reached, once it passed
  /// [then] (S354).
  static Uint8List lastChecked(Uint8List first, Uint8List then) {
    if (then.length >= checked) {
      return Uint8List.fromList(
        Uint8List.sublistView(then, then.length - checked),
      );
    }
    final keep = min(first.length, checked - then.length);
    return Uint8List(keep + then.length)
      ..setRange(0, keep, first, first.length - keep)
      ..setRange(keep, keep + then.length, then);
  }

  Future<void> _readNew() async {
    final raf = await transcriptAt(path).open();
    final Uint8List bytes;
    try {
      final length = await raf.length();
      if (length < _offset) {
        _log('$path shrank to $length bytes; reading it again from its start');
        _offset = 0;
        _partial = BytesBuilder(copy: false);
        _partialStart = 0;
        _oversized = false;
        _before = Uint8List(0);
        _pendingTail = Uint8List(0);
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
    // The bytes before where its whole lines end now, an oversized line's
    // included, before its lines are told.
    if (start > 0) {
      _before = lastChecked(
        lastChecked(_before, _pendingTail),
        Uint8List.sublistView(bytes, 0, start),
      );
      _pendingTail = lastChecked(
        Uint8List(0),
        Uint8List.sublistView(bytes, start),
      );
    } else {
      _pendingTail = lastChecked(_pendingTail, bytes);
    }
    if (lines.isNotEmpty && !_closed) _lines.add(lines);
  }
}
