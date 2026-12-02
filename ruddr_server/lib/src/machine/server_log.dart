import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// The server's own log, where there's no journal to keep its output
/// (S277; platform.md, What every machine needs: "a log file where there's
/// no journal"): on macOS, `~/Library/Logs/Ruddr/server.log`, which launchd
/// writes the server's output and errors to, and which its LaunchAgent
/// names to the server as [variable] too (tool/launch_agent.sh).
///
/// launchd never rolls it, so the server does, at its start and at each
/// day's turn: a log of [limit] or more becomes the older one, [older], in
/// place of the one before it, and the server's output goes on into a new
/// log at [path]. One older file is kept.
final class ServerLog {
  ServerLog(
    this.path, {
    this.limit = defaultLimit,
    DateTime Function()? now,
    bool Function(String path)? reopen,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _reopen = reopen ?? outputTo,
       _log = log ?? ((_) {});

  /// The variable the LaunchAgent names the log in.
  static const variable = 'RUDDR_LOG';

  /// The size a log rolls at: 20 MB.
  static const defaultLimit = 20 * 1024 * 1024;

  /// The log [environment] names in [variable], an absolute path, when the
  /// server's output is a file, as launchd's log is; else none, as under
  /// systemd, whose journal keeps the server's output. A server that
  /// inherits the variable with its output in a pipe, as a test's server
  /// a land starts, leaves the log alone.
  static ServerLog? of(
    Map<String, String> environment, {
    void Function(String message)? log,
  }) {
    final path = environment[variable] ?? '';
    if (!path.startsWith('/') || stdioType(stdout) != StdioType.file) {
      return null;
    }
    return ServerLog(path, log: log);
  }

  /// The log.
  final String path;

  /// The size it rolls at, in bytes.
  final int limit;

  final DateTime Function() _now;
  final bool Function(String path) _reopen;
  final void Function(String message) _log;
  Timer? _timer;

  /// Whether a roll moved the log aside and couldn't open its new one, so
  /// the server's output still goes into [older].
  var _unopened = false;

  /// The older log, the one before: [path] with `.1` after it.
  String get older => '$path.1';

  /// Rolls the log now when it holds [limit] or more: it becomes [older],
  /// in place of the one there, and the server's output and errors go on
  /// into a new log at [path]. A roll before whose new log couldn't be
  /// opened opens it first. Returns whether it rolled.
  bool roll() {
    if (_unopened) {
      if (!_reopen(path)) return false;
      _unopened = false;
      _log('opened a new log at $path, which the roll before couldn\'t');
    }
    final int size;
    try {
      size = File(path).lengthSync();
    } on FileSystemException {
      return false;
    }
    if (size < limit) return false;
    try {
      File(path).renameSync(older);
    } on FileSystemException catch (error) {
      _log('rolling $path failed: ${error.message}');
      return false;
    }
    if (!_reopen(path)) {
      _unopened = true;
      _log('rolled $path into $older, but a new log couldn\'t be opened');
      return true;
    }
    _log('rolled at ${size >> 20} MB: the one before is $older');
    return true;
  }

  /// Rolls the log now, then at each day's turn, as the clock here has it.
  void start() {
    roll();
    _next();
  }

  void _next() {
    final now = _now();
    final turn = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(turn.difference(now), () {
      roll();
      _next();
    });
  }

  /// Rolls it no more.
  void close() => _timer?.cancel();
}

/// Points this process's output and errors, its descriptors 1 and 2, at
/// [path], opened to append as launchd opens a job's log, made where it
/// isn't: what the server writes from then on goes there. False where it
/// can't be opened.
bool outputTo(String path) {
  final system = DynamicLibrary.process();
  final allocate = system
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');
  final free = system
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free');
  final open = system
      .lookupFunction<
        Pointer<Void> Function(Pointer<Uint8>, Pointer<Uint8>),
        Pointer<Void> Function(Pointer<Uint8>, Pointer<Uint8>)
      >('fopen');
  final descriptor = system
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >(
        'fileno',
      );
  final duplicate = system
      .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
        'dup2',
      );
  final close = system
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >(
        'fclose',
      );
  // [text] as C's: its UTF-8 bytes, then a 0.
  Pointer<Uint8> native(String text) {
    final bytes = utf8.encode(text);
    final pointer = allocate(bytes.length + 1);
    pointer.asTypedList(bytes.length + 1)
      ..setAll(0, bytes)
      ..[bytes.length] = 0;
    return pointer;
  }

  final name = native(path);
  final mode = native('a');
  try {
    final file = open(name, mode);
    if (file == nullptr) return false;
    final opened = descriptor(file);
    final moved = duplicate(opened, 1) >= 0 && duplicate(opened, 2) >= 0;
    close(file);
    return moved;
  } finally {
    free(name);
    free(mode);
  }
}
