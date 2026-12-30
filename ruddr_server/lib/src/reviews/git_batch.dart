import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../process_end.dart';

/// An object as `git cat-file --batch` gives it: its id, its type (`blob`,
/// `tree`, `commit` or `tag`) and its bytes.
typedef GitObject = ({String id, String type, Uint8List bytes});

/// What [GitBatch.read] throws once its batch is closed: the read goes
/// through a git of its own.
final class GitBatchClosed implements Exception {
  const GitBatchClosed();
}

/// What [GitBatch.read] throws for a blob longer than its reader takes, [size]
/// bytes: they're left unread, for a git of its own to read.
final class GitBlobLong implements Exception {
  const GitBlobLong(this.size);

  final int size;
}

/// The batches of one repository a review follows (S205; the coordinator,
/// S205 round 1, option c): one started at once, and another for a read
/// that finds each one reading, up to [most], so no read waits behind
/// another, a held or slow one, until [most] read at once; past them, a
/// read waits for the first one free. All of them end at [close].
final class GitBatches {
  GitBatches(this._start, {this.most = 4}) {
    _all.add(GitBatch(_start)..open());
  }

  /// Starts a batch's git.
  final Future<Process> Function() _start;

  /// How many batches read at once, at most.
  final int most;

  final _all = <GitBatch>[];

  /// The batches reading now, or handed to a read that waited.
  final _reading = <GitBatch>{};

  /// The reads waiting for a batch, the first to wait first.
  final _waiting = Queue<Completer<GitBatch>>();

  var _closed = false;

  /// The object [name] names, as [GitBatch.read] reads it, by the first
  /// batch free, or a new one while they're fewer than [most], else the
  /// first one that frees.
  ///
  /// Throws as [GitBatch.read] does.
  Future<GitObject?> read(String name, {int? most}) async {
    if (_closed) throw const GitBatchClosed();
    final batch = _free() ?? await _freed();
    try {
      return await batch.read(name, most: most);
    } finally {
      _give(batch);
    }
  }

  /// Ends every batch's git now, as [GitBatch.close] does; a read waiting
  /// for one throws [GitBatchClosed].
  Future<void> close() async {
    _closed = true;
    for (final waiting in _waiting) {
      waiting.completeError(const GitBatchClosed());
    }
    _waiting.clear();
    await Future.wait([for (final batch in _all) batch.close()]);
  }

  /// The first batch not reading, or a new one while there's room; taken.
  GitBatch? _free() {
    for (final batch in _all) {
      if (_reading.add(batch)) return batch;
    }
    if (_all.length >= most) return null;
    final batch = GitBatch(_start);
    _all.add(batch);
    _reading.add(batch);
    return batch;
  }

  /// The next batch to finish its read, handed over as it does.
  Future<GitBatch> _freed() {
    final waiting = Completer<GitBatch>();
    _waiting.add(waiting);
    return waiting.future;
  }

  /// [batch] read: handed to the first read waiting, else free.
  void _give(GitBatch batch) {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete(batch);
    } else {
      _reading.remove(batch);
    }
  }
}

/// One `git cat-file --batch` of a repository (S205): the objects a review
/// reads, its files' texts at a commit, its commits and their trees, each
/// asked on its input and read from its output, one at a time, each read
/// waiting for the one before, so a review's reads cost no process each.
/// Started with the first read, or at [open], kept until [close]. One that
/// ends as it reads, killed or crashed, is started again, and the read
/// asked again, once.
final class GitBatch {
  GitBatch(this._start);

  /// Starts the batch's git.
  final Future<Process> Function() _start;

  Process? _process;
  _Replies? _replies;

  /// Its git's start, the last asked: one under way as it's closed ends as
  /// it starts, before [close] returns.
  Future<Process>? _opening;

  /// The read under way, each read waiting for the one before.
  Future<void> _last = Future.value();

  var _closed = false;

  /// Starts its git now, ahead of its first read; one that can't start is
  /// started again by that read.
  void open() {
    final opened = _last.then((_) async {
      if (!_closed && _process == null) await _open();
    });
    _last = opened.then<void>((_) {}, onError: (Object _) {});
  }

  static const _text = Utf8Codec(allowMalformed: true);

  /// A reply's first line for an object git found: `<id> <type> <size>`.
  /// Any other, as `<name> missing` and `<name> ambiguous`, names none.
  static final _found = RegExp(
    r'^([0-9a-f]{40}|[0-9a-f]{64}) (blob|tree|commit|tag) ([0-9]+)$',
  );

  /// The object [name] names, as `git cat-file` takes a name: its id, or a
  /// commit's id and a path in it as `<commit>:<path>`, or a commit's tree
  /// as `<commit>^{tree}`; null for none the repository holds, or one that
  /// names it ambiguously. A name holds no newline.
  ///
  /// Throws [GitBatchClosed] once [close] was called, [GitBlobLong] for a
  /// blob of more than [most] bytes, and [GitBatchException] when its git
  /// can't start, or ends twice as this read waits.
  Future<GitObject?> read(String name, {int? most}) {
    if (_closed) return Future.error(const GitBatchClosed());
    final done = _last.then((_) => _readNow(name, most));
    _last = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Ends its git now: its input closed, as it ends at its end, then by
  /// its pid ([endProcess]), one starting as it's closed as soon as it
  /// starts. A read under way, or waiting, throws [GitBatchClosed], read by
  /// a git of its own then, so no read holds a close back.
  Future<void> close() async {
    _closed = true;
    _replies?._end();
    await _opening?.then<void>((_) {}, onError: (Object _) {});
    await _drop(gently: true);
  }

  Future<GitObject?> _readNow(String name, int? most) async {
    for (var tries = 1; ; tries++) {
      if (_closed) throw const GitBatchClosed();
      try {
        return await _ask(name, most);
      } on _Ended {
        if (_closed) throw const GitBatchClosed();
        await _drop(gently: false);
        if (tries == 2) {
          throw GitBatchException('git cat-file --batch ended reading $name');
        }
      }
    }
  }

  Future<GitObject?> _ask(String name, int? most) async {
    final process = _process ?? await _open();
    final replies = _replies!;
    try {
      process.stdin.add(_text.encode('$name\n'));
      await process.stdin.flush();
    } on Object {
      // Its input closed under it: it ended.
      throw const _Ended();
    }
    final header = _text.decode(await replies.line());
    final found = _found.firstMatch(header);
    if (found == null) return null;
    final size = int.parse(found[3]!);
    if (most != null && size > most && found[2] == 'blob') {
      // Its git writes them already: it goes, and another starts for the
      // next read.
      await _drop(gently: false);
      open();
      throw GitBlobLong(size);
    }
    final bytes = await replies.take(size);
    // The newline after its bytes.
    await replies.take(1);
    return (id: found[1]!, type: found[2]!, bytes: bytes);
  }

  Future<Process> _open() => _opening = _openNow();

  Future<Process> _openNow() async {
    final Process process;
    try {
      process = await _start();
    } on ProcessException catch (error) {
      throw GitBatchException('git cat-file: ${error.message}');
    } on FileSystemException catch (error) {
      throw GitBatchException('git cat-file: ${error.message}');
    }
    _process = process;
    _replies = _Replies(process.stdout);
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    unawaited(process.stdin.done.catchError((Object _) {}));
    return process;
  }

  /// Lets its git go: [gently], its input closed first, as at [close];
  /// else killed at once, as one that ended or stopped answering.
  Future<void> _drop({required bool gently}) async {
    final process = _process;
    _process = null;
    _replies = null;
    if (process == null) return;
    if (gently) {
      await endProcess(process, ask: () => process.stdin.close());
    } else {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    }
  }
}

/// What [GitBatch.read] throws when its git can't read.
final class GitBatchException implements Exception {
  const GitBatchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The batch's git ended before it replied.
final class _Ended implements Exception {
  const _Ended();
}

/// A batch's output as it comes: lines and runs of bytes taken from it in
/// order, each waiting for its bytes; [_Ended] once it ends short of them.
/// It keeps the chunks git wrote until they're taken, and no more: a
/// large reply's bytes go with it.
final class _Replies {
  _Replies(Stream<List<int>> output) {
    output.listen(
      _add,
      onError: (Object _) => _end(),
      onDone: _end,
      cancelOnError: true,
    );
  }

  final _chunks = ListQueue<List<int>>();

  /// Where the first chunk's bytes not taken yet start.
  var _at = 0;

  /// How many bytes not taken yet the chunks hold.
  var _held = 0;

  var _ended = false;
  Completer<void>? _more;

  void _add(List<int> chunk) {
    if (chunk.isEmpty) return;
    _chunks.add(chunk);
    _held += chunk.length;
    _wake();
  }

  void _end() {
    _ended = true;
    _wake();
  }

  void _wake() {
    final more = _more;
    _more = null;
    more?.complete();
  }

  Future<void> _wait() async {
    if (_ended) throw const _Ended();
    await (_more ??= Completer<void>()).future;
  }

  /// The bytes up to the next newline, which is taken too.
  Future<Uint8List> line() async {
    // How many of the bytes held were searched already.
    var searched = 0;
    while (true) {
      final end = _newlineFrom(searched);
      if (end >= 0) {
        final line = _takeNow(end);
        _takeNow(1);
        return line;
      }
      searched = _held;
      await _wait();
    }
  }

  /// The next [count] bytes.
  Future<Uint8List> take(int count) async {
    while (_held < count) {
      await _wait();
    }
    return _takeNow(count);
  }

  /// Where the first newline from [from] is among the bytes held; -1 for
  /// none.
  int _newlineFrom(int from) {
    // Where the chunk's first byte is among them.
    var base = -_at;
    for (final chunk in _chunks) {
      final start = from - base;
      if (start < chunk.length) {
        final at = chunk.indexOf(10, start < 0 ? 0 : start);
        if (at >= 0) return base + at;
      }
      base += chunk.length;
    }
    return -1;
  }

  /// The next [count] bytes, held already.
  Uint8List _takeNow(int count) {
    final taken = Uint8List(count);
    var filled = 0;
    while (filled < count) {
      final chunk = _chunks.first;
      final some = min(count - filled, chunk.length - _at);
      taken.setRange(filled, filled + some, chunk, _at);
      filled += some;
      _at += some;
      if (_at == chunk.length) {
        _chunks.removeFirst();
        _at = 0;
      }
    }
    _held -= count;
    return taken;
  }
}
