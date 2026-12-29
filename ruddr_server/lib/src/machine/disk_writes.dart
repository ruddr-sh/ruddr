import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/disk_words.dart' show diskRefusal;
import 'package:serverpod/serverpod.dart' show DatabaseQueryException;

import '../generated/protocol.dart' show AgentErrorKind, AgentException;
import '../server_clock.dart';
import '../tells_in_order.dart';

/// A time your PC's disk takes no writes ([DiskWrites.stop]).
final class DiskStop {
  DiskStop(this.since, {required this.full, Iterable<int> lostIn = const []})
    : lostIn = {...lostIn};

  /// When the first write that failed did.
  final DateTime since;

  /// Whether it's full, as its latest refusal tells.
  bool full;

  /// The chats something was lost in since then, by id.
  final Set<int> lostIn;
}

/// Whether your PC's disk takes what Ruddr writes (S749; loading.md, *A disk
/// that takes no writes*), known from Ruddr's own writes alone:
///
/// - **It's told of each that failed** ([failed]): by the database's one way
///   in (TimedDatabase, [writes]), by the calls' (refuseOnDisk), and by what
///   writes its files with no call waiting for them ([heard]). For the
///   disk's own errors ([fullIn]) it writes at once itself, small and
///   synced ([tries]): only a disk that refuses that too takes no writes
///   ([stop]), since the first that failed. Nothing is tried while all is
///   well.
/// - **While it takes none,** each write of the database's is refused at
///   once, in the words a call answers with ([refusal]), so no loop of the
///   server's waits on it or gathers what it can't keep; and it tries again
///   [every] 5 s.
/// - **It's over** once that try goes through and [over] kept what waited
///   for it, both: one that fails there leaves it as it was. A server that
///   started on a disk that could only be read starts again then
///   ([restart]), and the next one finds it over.
final class DiskWrites {
  DiskWrites({
    required this._folder,
    this.every = const Duration(seconds: 5),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The server's data folder, where a try writes a file first.
  final String _folder;

  /// What a try writes after its file, each in turn: the server's database,
  /// once it has it.
  final tries = <Future<void> Function()>[];

  /// Starts the server again, set by it: once the disk takes a file again
  /// and its database still can only be read, as one opened while the disk
  /// could only be read stays so.
  Future<void> Function()? restart;

  /// Keeps what waited for the disk, as a [DiskStop] is over at a time:
  /// none without it.
  Future<void> Function(DiskStop stop, DateTime until)? over;

  /// Whether the drive the disk stands on is full, as the machine's last
  /// reading has it: WSL's own disk, which grows on Windows', says an error
  /// of the drive's then, never that it's full.
  bool Function()? driveIsFull;

  /// How long after a try that failed the next is.
  final Duration every;

  final DateTime Function() _now;
  final void Function(String message) _log;

  static const _key = #ruddr.disk;

  /// The running server's, set by it: what [heard] tells; null without one.
  static DiskWrites? here;

  /// Tells the server's disk of [error], what a file of its own ended with
  /// where its writer says so in a log and goes on, as the calls' times and
  /// the transcripts it keeps.
  static void heard(Object error) => here?.failed(error);

  /// The time it takes no writes, now; null while it takes them.
  DiskStop? get stop => _stop;
  DiskStop? _stop;

  /// When the first write failed, until a try tells whether it's the disk,
  /// and the chats something was lost in by then.
  DateTime? _failedAt;
  final _lostIn = <int>{};

  /// Whether a try's file was refused in this [stop], or before it began.
  var _refusedFile = false;

  Future<bool>? _trying;
  Timer? _again;
  var _closed = false;

  /// Each change of [stop], as it's made: begun, over, full or not, or a
  /// chat something was lost in.
  Stream<void> get moves => _moves.stream;
  final _moves = TellsInOrder<void>();

  /// Whether [error], a write's, says the disk is full; null for one that
  /// isn't the disk's: SQLite's FULL, or IOERR and READONLY in all their
  /// kinds, as 778, a write's; or a file's ENOSPC and EDQUOT, or EIO and
  /// EROFS.
  static bool? fullIn(Object error) => switch (error) {
    DatabaseQueryException(:final code?) => switch ((int.tryParse(code) ?? 0) &
        0xff) {
      13 => true,
      8 || 10 => false,
      _ => null,
    },
    FileSystemException(osError: OSError(:final errorCode)) =>
      switch (errorCode) {
        28 => true,
        122 when Platform.isLinux => true,
        69 when Platform.isMacOS => true,
        5 || 30 => false,
        _ => null,
      },
    _ => null,
  };

  /// Whether [error] says that the database can only be read: SQLite's
  /// READONLY, in all its kinds.
  static bool _isReadOnly(Object error) => switch (error) {
    DatabaseQueryException(:final code?) =>
      (int.tryParse(code) ?? 0) & 0xff == 8,
    _ => false,
  };

  /// What a call that has to write is refused with. Not `unavailable`,
  /// which says a message may have gone in all the same.
  static AgentException refusal({required bool full}) => AgentException(
    kind: AgentErrorKind.failed,
    message: diskRefusal(full: full),
  );

  /// Whether [error] is a [refusal].
  static bool isRefusal(Object error) =>
      error is AgentException &&
      (error.message == diskRefusal(full: true) ||
          error.message == diskRefusal(full: false));

  /// Runs [tidy], rows a service lets go of as it starts, before it reads
  /// the rest: a disk that takes no writes leaves them for the next start,
  /// and ends no start of the server's.
  static Future<void> atStart(Future<void> Function() tidy) async {
    try {
      await tidy();
    } on AgentException catch (error) {
      if (!isRefusal(error)) rethrow;
    }
  }

  /// Takes [error], what a write of the server's ended with: whether it says
  /// the disk is full, one that isn't known to refuse yet tried at once;
  /// null for an error that isn't the disk's.
  bool? failed(Object error) {
    final full = _fullIn(error);
    if (full != null && _stop == null) {
      _failedAt ??= _moment();
      unawaited(look());
    }
    return full;
  }

  /// What a call that ended with [error], a file's or the database's, is
  /// answered with where your PC's disk takes no writes; null for an error
  /// that isn't the disk's, or one of another drive's, as a project's on a
  /// stick, which leaves the server's own disk taking them.
  Future<AgentException?> refusalOf(Object error) async {
    final full = failed(error);
    if (full == null || (_stop == null && await look())) return null;
    return refusal(full: _stop?.full ?? full);
  }

  /// [fullIn], or full where its drive is.
  bool? _fullIn(Object error) => switch (fullIn(error)) {
    final full? => full || (driveIsFull?.call() ?? false),
    null => null,
  };

  /// Runs [write], one of the database's: refused at once while the disk
  /// takes none, and as it's the disk that fails it, but a try's own.
  Future<T> writes<T>(Future<T> Function() write) async {
    if (identical(Zone.current[_key], this)) return write();
    if (_stop case final stop?) throw refusal(full: stop.full);
    try {
      return await write();
    } on Object catch (error, trace) {
      final full = failed(error);
      if (full == null) rethrow;
      Error.throwWithStackTrace(refusal(full: full), trace);
    }
  }

  /// Keeps that something was lost in chat [chatId], while the disk takes no
  /// writes, or as the write that says so failed.
  void lostIn(int chatId) {
    if (_stop?.lostIn ?? (_failedAt == null ? null : _lostIn)
        case final lost?) {
      if (lost.add(chatId) && _stop != null) _tell();
    }
  }

  /// Takes up [stop], which a server before this one was in, as if this
  /// one's own writes had told it, and tries the disk, which says whether
  /// it's over.
  void takeUp(DiskStop stop) {
    if (_closed) return;
    if (_stop case final now?) {
      _lostIn.addAll(now.lostIn);
      stop.full = now.full;
    }
    _begin(stop);
    unawaited(look());
  }

  /// Now, to the millisecond, as a note and a row keep it.
  DateTime _moment() => DateTime.fromMillisecondsSinceEpoch(
    _now().millisecondsSinceEpoch,
    isUtc: true,
  );

  /// Tries the disk now: whether it takes writes. One under way is waited
  /// for.
  Future<bool> look() => _trying ??= _look().whenComplete(() => _trying = null);

  Future<bool> _look() async {
    if (_closed) return _stop == null;
    _again?.cancel();
    final began = _failedAt ?? _moment();
    bool? full;
    var tookFile = false;
    try {
      await _own(() async {
        await _tryIn(_folder);
        tookFile = true;
        for (final write in tries) {
          await write();
        }
      });
    } on Object catch (error) {
      // One it can't read says nothing of a disk that took writes.
      full = _fullIn(error);
      if (full == null) _log('could not try the disk: $error');
      full ??= _stop?.full;
      if (tookFile && _refusedFile && _isReadOnly(error)) {
        _log('the disk is back, the database opened only to be read');
        // Not waited for: its stop waits for this try.
        unawaited(restart?.call());
      }
      _refusedFile = _refusedFile || !tookFile;
    }
    if (_stop case final stop? when full == null) {
      try {
        await _own(() async => over?.call(stop, _moment()));
      } on Object catch (error) {
        full = _fullIn(error);
        if (full == null) _log('could not keep what waited for it: $error');
      }
    }
    if (full != null) {
      _refused(began, full: full);
      return false;
    }
    _failedAt = null;
    _refusedFile = false;
    _lostIn.clear();
    if (_stop case final stop?) {
      _stop = null;
      _log('the disk takes writes again, after none since ${stop.since}');
      _tell();
    }
    return true;
  }

  /// Runs [work], a try's own, whose writes go to the disk whatever it's
  /// known to take.
  Future<void> _own(Future<void> Function() work) =>
      runZoned(work, zoneValues: {_key: this});

  void _refused(DateTime since, {required bool full}) {
    if (_closed) return;
    _again = Timer(every, () => unawaited(look()));
    if (_stop case final stop?) {
      if (stop.full == full) return;
      stop.full = full;
      _tell();
    } else {
      _begin(DiskStop(since, full: full));
    }
  }

  void _begin(DiskStop stop) {
    _stop = stop..lostIn.addAll(_lostIn);
    _failedAt = null;
    _lostIn.clear();
    _log(
      '${diskRefusal(full: stop.full)}, since ${stop.since}: looking again '
      'every ${every.inSeconds} s',
    );
    _tell();
  }

  void _tell() {
    if (!_moves.isClosed) _moves.add(null);
  }

  /// [log], a loop of the server's own, which says each of its lines once
  /// while the disk takes no writes: what it can't keep fails each time.
  void Function(String message) once(void Function(String message) log) {
    DiskStop? during;
    final said = <String>{};
    return (message) {
      if (!identical(during, _stop)) said.clear();
      during = _stop;
      if (during != null && (said.length >= 100 || !said.add(message))) return;
      log(message);
    };
  }

  /// Writes a file of its own in [folder], new blocks each time and synced,
  /// then deletes it: writing over one there would go through on a full disk.
  static Future<void> _tryIn(String folder) async {
    final file = File('$folder/.disk-try');
    if (file.existsSync()) await file.delete();
    await file.writeAsBytes(List.filled(64 * 1024, 0x20), flush: true);
    await file.delete();
  }

  /// Runs [work], what the disk refused, once the server's disk takes writes:
  /// at once where it does now. Nothing with no disk known, as the next start
  /// finds what's left.
  static Future<void> onceBack(Future<void> Function() work) async {
    final disk = here;
    if (disk == null) return;
    if (!await disk.look()) {
      final back = await disk.moves
          .where((_) => disk.stop == null)
          .map((_) => true)
          .firstWhere((_) => true, orElse: () => false);
      if (!back) return;
    }
    await work();
  }

  Future<void> close() async {
    _closed = true;
    _again?.cancel();
    await _trying;
    await _moves.close();
  }
}
