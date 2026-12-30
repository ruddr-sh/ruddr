import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../process_end.dart' show endProcessWithin;
import '../process_tree.dart';
import 'frames.dart';
import 'limits.dart';
import 'spawner.dart' show startsArgument;

/// How the server starts what it reads (S546, S825; L407 §5,
/// docs/probes/l407-process-starts.md): its git and gh, the system's own
/// tools, a login shell's words; through its spawner ([serveStarts]), a
/// small process of its own, started at the first run, so no run forks the
/// server. dart:io forks the process that starts a command, and a fork
/// costs the kernel time of copying all that process holds: a git run from
/// 460 MB took 32 ms of kernel time forked, the server's and git's, against
/// 3.4 ms through the spawner, the spawner's too (S546's probe). What the
/// server still starts by dart:io is named, with why, in
/// test/machine/starts_by_dart_io_test.dart.
///
/// [run] and [start] take what `Process.run` and `Process.start` take and
/// give what they give: a command's environment is the server's with
/// [run]'s additions, or those alone, sent whole, its PATH among them, so
/// the same names resolve; its folder the server's own unless named; its
/// output as bytes, decoded here, read only as its reader takes it
/// ([outputAhead], and at most one of dart:io's reads past it, up to
/// 4 MiB); a ProcessException of the same text when it can't
/// start. The spawner starts each at once, in no order but the caller's.
///
/// A spawner that ends, killed or crashed, ends what it ran with it, the
/// same for whoever started it (S825): each is stopped by its own pid, and
/// once none of it is left, its end is told, [start]'s as dart:io tells one
/// killed, [run]'s with a ProcessException, as one that couldn't start. So
/// nothing it wrote goes on under who starts it again. The next run starts
/// another spawner. Its stdin closes as the server goes, and it ends then,
/// once what it runs finishes.
///
/// A spawner standing keeps its process from ending, where dart:io's own runs
/// leave nothing behind. So one with nothing to run is let go after a while,
/// and a small program that reads git ends as its own work does; the server
/// keeps its own ([keep]).
final class Starts {
  /// Starts whose spawner is the command [spawner] gives, asked each time
  /// one starts; [log] says when one couldn't start, or ended. One with
  /// nothing to run for [idle] is let go, and the next run starts another;
  /// with none, it stands until [close].
  Starts(this._spawner, {void Function(String message)? log, this._idle})
    : _log = log ?? ((_) {});

  /// This process's own (S546), shared by all that start its runs: its
  /// spawner is [spawnerHere]. Only the server keeps it ([keep]).
  static final here = Starts(
    spawnerHere,
    log: (message) => stderr.writeln('starts: $message'),
    idle: const Duration(seconds: 2),
  );

  final Future<List<String>> Function() _spawner;

  final void Function(String message) _log;

  /// How long a spawner with nothing to run stands; null for as long as this.
  Duration? _idle;

  /// Lets the spawner go, once it has had nothing to run for [_idle].
  Timer? _letGo;

  /// The spawner now, or the one starting; none before the first run, nor
  /// once one ended.
  Future<_Spawner>? _current;

  /// Which spawner [_current] is, counting from the first: one that ends
  /// forgets itself only while it's still the one now.
  var _generation = 0;

  /// The server's spawner as this server runs it: its own executable with
  /// [startsArgument], which the server's `run` serves whatever entry point
  /// built it, its main or a test's fixture; or, run from its sources,
  /// `bin/starts.dart` compiled from them by `tool/test_server.sh`, keyed
  /// by them as the server's own build is, so it always speaks the
  /// server's frames.
  static Future<List<String>> spawnerHere() async {
    if (const bool.fromEnvironment('dart.vm.product')) {
      return [Platform.resolvedExecutable, startsArgument];
    }
    final library = Isolate.resolvePackageUriSync(
      Uri.parse('package:ruddr_server/src/starts/spawner.dart'),
    );
    if (library == null) {
      throw StateError('the server\'s sources have no spawner');
    }
    // lib/src/starts/spawner.dart, in the package's folder.
    final package = File.fromUri(library).parent.parent.parent.parent.path;
    final built = await Process.run(
      'sh',
      ['$package/tool/test_server.sh', 'bin/starts.dart'],
      environment: {'DART_BIN': Platform.resolvedExecutable},
    );
    if (built.exitCode != 0) {
      throw StateError('building it failed: ${'${built.stderr}'.trim()}');
    }
    return ['${built.stdout}'.trim()];
  }

  /// Runs [executable] with [arguments] as `Process.run` does, through the
  /// spawner: its stdin closed, its exit, and what it printed, decoded by
  /// [stdoutEncoding] and [stderrEncoding], or as bytes for null. With
  /// [input], that's written to its stdin first; and [began] is given it as it
  /// starts, as to what ends it before its own end (S895).
  ///
  /// It has [within] for it (S902; [endedWithin]), which one that takes longer
  /// says, with why (limits.dart), or null for what may take as long as it
  /// does. One that [startsNothing] is ended alone.
  ///
  /// Throws ProcessException when it couldn't start, or its spawner ended
  /// before it did; [TookTooLong] when it had its time.
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
    Encoding? stdoutEncoding = systemEncoding,
    Encoding? stderrEncoding = systemEncoding,
    Stream<List<int>>? input,
    void Function(Process process)? began,
    Duration? within = answersWithin,
    bool startsNothing = false,
  }) async {
    final process = await _start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
      includeParentEnvironment: includeParentEnvironment,
    );
    began?.call(process);
    unawaited(() async {
      if (input != null) await process.stdin.addStream(input);
      await process.stdin.close();
    }());
    return endedWithin(
      process,
      within,
      () async {
        final [out, err, code] = await Future.wait<Object>([
          _bytesOf(process.stdout),
          _bytesOf(process.stderr),
          process.exitCode,
        ]);
        if (process.lost case final lost?) throw lost;
        return ProcessResult(
          process.pid,
          code as int,
          _decoded(out as Uint8List, stdoutEncoding),
          _decoded(err as Uint8List, stderrEncoding),
        );
      },
      executable: executable,
      arguments: arguments,
      starts: this,
      startsNothing: startsNothing,
    );
  }

  /// Starts [executable] with [arguments] as `Process.start` does, in its
  /// normal mode, through the spawner: what it reads and prints goes
  /// through the spawner as it comes, and its kill too.
  ///
  /// Throws ProcessException when it couldn't start. One whose spawner
  /// ended before it did is killed: its stderr ends with why, and its exit
  /// code is a killed one's, SIGKILL's under 0, never an error.
  Future<Process> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
  }) => _start(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: environment,
    includeParentEnvironment: includeParentEnvironment,
  );

  Future<_Run> _start(
    String executable,
    List<String> arguments, {
    required String? workingDirectory,
    required Map<String, String>? environment,
    required bool includeParentEnvironment,
  }) async {
    _Spawner spawner;
    try {
      spawner = await _spawnerNow();
      // One that ended as this run waited for it: the next is this run's.
      if (spawner.lost) spawner = await _spawnerNow();
    } on Object catch (error) {
      throw ProcessException(
        executable,
        arguments,
        'its spawner couldn\'t start: $error',
      );
    }
    return spawner.start(executable, arguments, {
      'executable': executable,
      'arguments': arguments,
      'workingDirectory': workingDirectory ?? _folderHere(),
      'environment': {
        if (includeParentEnvironment) ...Platform.environment,
        ...?environment,
      },
    });
  }

  /// Logs [message], of what it started: one that had its time
  /// ([endedWithin]).
  void say(String message) => _log(message);

  /// Keeps the spawner from now on, with nothing to run too, as the server
  /// does, whose starts then never fork it: this process no longer ends by
  /// itself once it has run something.
  void keep() {
    _idle = null;
    _letGo?.cancel();
  }

  /// Closes the spawner's stdin, once what it runs ended, and waits for it
  /// to end. The next run starts another.
  Future<void> close() async {
    _letGo?.cancel();
    final current = _current;
    _current = null;
    _generation++;
    if (current == null) return;
    try {
      await (await current).close();
    } on Object {
      // It never started.
    }
  }

  /// The spawner now, started first when there's none.
  Future<_Spawner> _spawnerNow() {
    // A run comes: whatever it goes to stands.
    _letGo?.cancel();
    if (_current case final current?) return current;
    final generation = ++_generation;
    return _current = _open(generation);
  }

  /// Starts spawner [generation]. One that couldn't start, or ended, is
  /// forgotten at once, while it's still the one now, so the next run
  /// starts another.
  Future<_Spawner> _open(int generation) async {
    void forget() {
      if (_generation == generation) _current = null;
    }

    void rests(_Spawner spawner) {
      if (_generation != generation) return;
      _letGo?.cancel();
      final idle = _idle;
      if (idle == null) return;
      // One that a run reached meanwhile stands till that ends.
      _letGo = Timer(idle, () {
        if (spawner.resting) unawaited(close());
      });
    }

    try {
      final command = await _spawner();
      final process = await Process.start(command.first, command.sublist(1));
      return _Spawner(process, log: _log, ended: forget, rests: rests);
    } on Object catch (error) {
      forget();
      _log('its spawner couldn\'t start: $error');
      rethrow;
    }
  }

  /// The server's folder, which a command runs in unless told: read at each
  /// start, as dart:io's own start does, so one the server moved to after
  /// its spawner started holds too.
  static String? _folderHere() {
    try {
      return Directory.current.path;
    } on FileSystemException {
      return null;
    }
  }

  static Future<Uint8List> _bytesOf(Stream<List<int>> stream) => stream
      .fold(BytesBuilder(copy: false), (bytes, chunk) => bytes..add(chunk))
      .then((bytes) => bytes.takeBytes());

  static Object _decoded(Uint8List bytes, Encoding? encoding) =>
      encoding == null ? bytes : encoding.decode(bytes);
}

/// A spawner running, and the commands it runs for the server, by id.
final class _Spawner {
  _Spawner(
    this._process, {
    required this._log,
    required this._ended,
    required this._rests,
  }) {
    unawaited(_process.stdin.done.then<void>((_) {}, onError: (Object _) {}));
    _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => _log('its spawner said: $line'));
    _read = _readFrames();
  }

  final Process _process;

  final void Function(String message) _log;

  final void Function() _ended;

  /// Told as its last run ended, none left.
  final void Function(_Spawner spawner) _rests;

  final _runs = <int, _Run>{};

  var _ids = 0;

  var _lost = false;

  /// Whether it ended: a run then fails at once.
  bool get lost => _lost;

  /// Whether it has nothing to run.
  bool get resting => _runs.isEmpty;

  late final Future<void> _read;

  Future<_Run> start(
    String executable,
    List<String> arguments,
    Map<String, Object?> asked,
  ) {
    final run = _Run(this, ++_ids, executable, arguments);
    if (_lost) {
      unawaited(run.lose());
      return run.started;
    }
    _runs[run.id] = run;
    send(FrameKind.start, run.id, utf8.encode(jsonEncode(asked)));
    return run.started;
  }

  /// Run [id] ended, or never started.
  void _done(int id) {
    _runs.remove(id);
    if (resting) _rests(this);
  }

  void send(FrameKind kind, int id, [List<int> payload = const []]) {
    if (_lost) return;
    try {
      _process.stdin.add(frameOf(kind, id, payload));
    } on Object {
      // It ended: its stdout's end tells.
    }
  }

  Future<void> close() async {
    try {
      await _process.stdin.close();
    } on Object {
      // It ended already.
    }
    await _read;
    await _process.exitCode;
  }

  Future<void> _readFrames() async {
    try {
      await for (final (:kind, :id, :payload) in framesOf(_process.stdout)) {
        final run = _runs[id];
        if (run == null) continue;
        switch (kind) {
          case FrameKind.started:
            run.begin(intOf(payload));
          case FrameKind.failed:
            _done(id);
            final failed =
                jsonDecode(utf8.decode(payload)) as Map<String, Object?>;
            run.refuse(failed['message'] as String, failed['errorCode'] as int);
          case FrameKind.out:
            run.out(payload);
          case FrameKind.err:
            run.err(payload);
          case FrameKind.exit:
            _done(id);
            run.end(intOf(payload));
          case FrameKind.start ||
              FrameKind.input ||
              FrameKind.close ||
              FrameKind.signal ||
              FrameKind.more ||
              FrameKind.drop:
            throw FormatException('its spawner sent a frame of kind $kind');
        }
      }
    } on Object catch (error) {
      _log('its spawner\'s frames broke: $error');
      _process.kill(ProcessSignal.sigkill);
    }
    _lost = true;
    // Forgotten before its runs fail, so a run their failure sets off
    // starts another.
    _ended();
    final held = [..._runs.values];
    _runs.clear();
    await Future.wait([for (final run in held) run.lose()]);
    final exit = await _process.exitCode;
    if (held.isNotEmpty || exit != 0) {
      _log(
        'its spawner ended, exit $exit: the ${held.length} runs it held '
        'ended with it, and the next starts another',
      );
    }
  }
}

/// A command the spawner runs, as dart:io's own Process gives one.
final class _Run implements Process {
  _Run(this._spawner, this.id, this._executable, this._arguments);

  final _Spawner _spawner;

  final int id;

  final String _executable;

  final List<String> _arguments;

  final _started = Completer<_Run>();

  late final _stdout = _Given(this, FrameKind.out);

  late final _stderr = _Given(this, FrameKind.err);

  final _exit = Completer<int>();

  var _pid = 0;

  Future<_Run> get started => _started.future;

  /// Why it ended, once its spawner ended before it did; null else.
  ProcessException? lost;

  @override
  int get pid => _pid;

  @override
  Stream<List<int>> get stdout => _stdout.stream;

  @override
  Stream<List<int>> get stderr => _stderr.stream;

  @override
  late final IOSink stdin = IOSink(_Input(this), encoding: systemEncoding);

  @override
  Future<int> get exitCode => _exit.future;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (_exit.isCompleted) return false;
    _spawner.send(FrameKind.signal, id, intBytes(signal.signalNumber));
    return true;
  }

  void begin(int pid) {
    _pid = pid;
    _started.complete(this);
  }

  void refuse(String message, int errorCode) => _started.completeError(
    ProcessException(_executable, _arguments, message, errorCode),
  );

  void out(Uint8List bytes) => _stdout.add(bytes);

  void err(Uint8List bytes) => _stderr.add(bytes);

  void end(int code) {
    _close();
    _exit.complete(code);
  }

  /// Ends it, as its spawner ended before it did, which [lost] keeps: one
  /// not started yet never starts. One that runs is killed by its pid, and
  /// told ended once none of it is left, or [endProcessWithin] passed.
  Future<void> lose() async {
    const why = 'its spawner ended before it did';
    final lost = this.lost = ProcessException(_executable, _arguments, why);
    if (!_started.isCompleted) {
      _started.completeError(lost);
      return;
    }
    final killed = Stopwatch()..start();
    while (Process.killPid(_pid, ProcessSignal.sigkill)) {
      if (killed.elapsed > endProcessWithin) break;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    _stderr.add(utf8.encode('\n$why\n'));
    end(-ProcessSignal.sigkill.signalNumber);
  }

  void _close() {
    _stdout.close();
    _stderr.close();
  }
}

/// A run's stdout or stderr, its [_stream] ([FrameKind.out] or
/// [FrameKind.err]), as its reader takes it: the spawner reads it only
/// once its reader listens, gives at most [outputAhead] bytes ahead of
/// what its reader took, and one of dart:io's reads past that, up to
/// 4 MiB, more as it takes them, and stops reading it once its reader
/// cancels, as dart:io's own pipe gives a command's output.
final class _Given {
  _Given(this._run, this._stream);

  final _Run _run;

  final FrameKind _stream;

  late final _bytes = StreamController<List<int>>(
    onListen: () => _more(outputAhead),
    onResume: _settle,
    onCancel: () {
      // A reader that leaves before the end: the spawner stops reading.
      if (!_ended) _run._spawner.send(FrameKind.drop, _run.id, [_stream.byte]);
    },
  );

  /// What came since the spawner was last let give more.
  var _owed = 0;

  var _ended = false;

  Stream<List<int>> get stream => _bytes.stream;

  void add(Uint8List bytes) {
    _bytes.add(bytes);
    _owed += bytes.length;
    _settle();
  }

  void close() {
    _ended = true;
    unawaited(_bytes.close());
  }

  /// Lets the spawner give what its reader took, once that's half of what
  /// it may give ahead, unless it holds: then once it goes on.
  void _settle() {
    if (!_bytes.hasListener || _bytes.isPaused) return;
    if (_owed < outputAhead ~/ 2) return;
    _more(_owed);
    _owed = 0;
  }

  void _more(int bytes) =>
      _run._spawner.send(FrameKind.more, _run.id, moreOf(_stream, bytes));
}

/// A run's stdin, each write sent to the spawner as it comes.
final class _Input implements StreamConsumer<List<int>> {
  _Input(this._run);

  final _Run _run;

  var _closed = false;

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach((bytes) {
    if (!_closed) _run._spawner.send(FrameKind.input, _run.id, bytes);
  });

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _run._spawner.send(FrameKind.close, _run.id);
  }
}
