import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'frames.dart';

/// The argument the server's own executable takes to be its spawner
/// (S546): the server's `run` takes it first, so every executable that
/// runs the server is its spawner too.
const startsArgument = '--starts';

/// The server's spawner (S546; L407 §5, docs/probes/l407-process-starts.md):
/// a small process the server starts once, which starts the commands the
/// server asks for, so no start forks the server, however much memory it
/// holds. It's the server's own executable run with [startsArgument], or,
/// from the server's sources, `bin/starts.dart`, compiled.
///
/// It reads the server's frames ([framesOf]) from [input] and writes its
/// own to [output]. Each command starts with dart:io's `Process.start`,
/// with the environment the server sent alone, never the spawner's own,
/// several at once, in no order but the server's. Each one's output goes
/// back as it comes, as far as the server lets it ([outputAhead]), and at
/// most one of dart:io's reads past that, up to 4 MiB, then its exit.
///
/// Once [input] ends, as it does when the server goes, each command's stdin
/// is closed, and what it prints is read whole, as no more can come to let
/// it go on: to the server while it reads, as when it lets the spawner go,
/// else to no one. What still runs finishes, and it returns 0, for its
/// exit.
Future<int> serveStarts(Stream<List<int>> input, IOSink output) async {
  var deaf = false;
  // Its server gone: what's written then is no one's.
  unawaited(output.done.then<void>((_) {}, onError: (Object _) => deaf = true));
  void send(FrameKind kind, int id, [List<int> payload = const []]) {
    if (deaf) return;
    try {
      output.add(frameOf(kind, id, payload));
    } on Object {
      deaf = true;
    }
  }

  final commands = <int, _Command>{};
  await for (final (:kind, :id, :payload) in framesOf(input)) {
    switch (kind) {
      case FrameKind.start:
        final command = commands[id] = _Command(id, send);
        unawaited(
          command.run(payload).whenComplete(() => commands.remove(id)),
        );
      case FrameKind.input:
        commands[id]?.give(payload);
      case FrameKind.close:
        commands[id]?.closeInput();
      case FrameKind.signal:
        commands[id]?.signal(intOf(payload));
      case FrameKind.more:
        commands[id]?.more(FrameKind.of(payload[0]), intOf(payload, 1));
      case FrameKind.drop:
        commands[id]?.drop(FrameKind.of(payload[0]));
      case FrameKind.started ||
          FrameKind.failed ||
          FrameKind.out ||
          FrameKind.err ||
          FrameKind.exit:
        throw FormatException('the server sent a frame of kind $kind');
    }
  }
  final running = [...commands.values];
  for (final command in running) {
    command.readAll();
    command.closeInput();
  }
  await Future.wait([for (final command in running) command.ended]);
  try {
    await output.flush();
  } on Object {
    // Its server gone, as above.
  }
  return 0;
}

/// One command the spawner runs, by its [id].
final class _Command {
  _Command(this.id, this._send);

  final int id;

  final void Function(FrameKind kind, int id, [List<int> payload]) _send;

  final _ended = Completer<void>();

  /// Completes once its exit was sent, or that it couldn't start.
  Future<void> get ended => _ended.future;

  Process? _process;

  late final _Reading _out;

  late final _Reading _err;

  /// What the server asked of it before it started, done once it has.
  final _waiting = <void Function()>[];

  var _inputClosed = false;

  /// Starts it as [payload] says, gives its output as the server lets it,
  /// then its exit.
  Future<void> run(Uint8List payload) async {
    try {
      final asked = jsonDecode(utf8.decode(payload)) as Map<String, Object?>;
      final Process process;
      try {
        process = await Process.start(
          asked['executable'] as String,
          [...(asked['arguments'] as List).cast<String>()],
          workingDirectory: asked['workingDirectory'] as String?,
          environment: (asked['environment'] as Map).cast<String, String>(),
          includeParentEnvironment: false,
        );
      } on ProcessException catch (error) {
        _failed(error.message, error.errorCode);
        return;
      } on Object catch (error) {
        _failed('$error', 0);
        return;
      }
      // A command that ends before it reads its input breaks its pipe:
      // its exit tells.
      unawaited(process.stdin.done.then<void>((_) {}, onError: (Object _) {}));
      _out = _Reading(
        process.stdout,
        (bytes) => _send(FrameKind.out, id, bytes),
      );
      _err = _Reading(
        process.stderr,
        (bytes) => _send(FrameKind.err, id, bytes),
      );
      _process = process;
      _send(FrameKind.started, id, intBytes(process.pid));
      for (final act in _waiting) {
        act();
      }
      _waiting.clear();
      final code = await process.exitCode;
      // What's left in its pipes once it ended is all they hold, so it's
      // read whatever the server holds, and its exit comes after it: a
      // run that ends with its spawner's end never gave all it printed.
      _out.all();
      _err.all();
      await Future.wait([_out.done, _err.done]);
      _send(FrameKind.exit, id, intBytes(code));
    } finally {
      _ended.complete();
    }
  }

  /// Writes [bytes] to its stdin, unless it's closed.
  void give(Uint8List bytes) => _once(() {
    if (_inputClosed) return;
    try {
      _process!.stdin.add(bytes);
    } on Object {
      // Its stdin broke: its exit tells.
    }
  });

  /// Closes its stdin, once.
  void closeInput() => _once(() {
    if (_inputClosed) return;
    _inputClosed = true;
    unawaited(_process!.stdin.close().then<void>((_) {}, onError: (_) {}));
  });

  /// Sends it the signal numbered [number].
  void signal(int number) => _once(() {
    for (final signal in _signals) {
      if (signal.signalNumber == number) {
        _process!.kill(signal);
        return;
      }
    }
  });

  /// Lets its [stream] give [bytes] more.
  void more(FrameKind? stream, int bytes) =>
      _once(() => _readingOf(stream)?.more(bytes));

  /// Stops reading its [stream], whose reader went.
  void drop(FrameKind? stream) => _once(() => _readingOf(stream)?.drop());

  /// Reads all it prints from now, whatever the server let it give: no
  /// more comes once the server's frames end.
  void readAll() => _once(() {
    _out.all();
    _err.all();
  });

  _Reading? _readingOf(FrameKind? stream) => switch (stream) {
    FrameKind.out => _out,
    FrameKind.err => _err,
    _ => null,
  };

  void _once(void Function() act) {
    if (_process != null) {
      act();
    } else {
      _waiting.add(act);
    }
  }

  void _failed(String message, int code) => _send(
    FrameKind.failed,
    id,
    utf8.encode(jsonEncode({'message': message, 'errorCode': code})),
  );
}

/// A command's stdout or stderr as the spawner reads it: as far as the
/// server let it, from when its reader listens, so a reader that holds
/// holds the command at its pipe as dart:io's does; and all of it once the
/// command ended, or the server's frames did.
final class _Reading {
  _Reading(Stream<List<int>> stream, this._give) {
    _subscription = stream.listen(
      _took,
      // A pipe that breaks ends as one that closed.
      onError: (Object _) {},
      onDone: _end,
    )..pause();
  }

  final void Function(List<int> bytes) _give;

  late final StreamSubscription<List<int>> _subscription;

  final _done = Completer<void>();

  /// How many bytes the server lets it give yet.
  var _credit = 0;

  var _held = true;

  /// Whether its command, or the server's frames, ended: what's left is
  /// read whole.
  var _all = false;

  /// Completes once it ended, or its reader went.
  Future<void> get done => _done.future;

  void more(int bytes) {
    _credit += bytes;
    _flow();
  }

  void all() {
    _all = true;
    _flow();
  }

  /// Stops reading it, which closes the pipe, as dart:io's own reader
  /// does when it's cancelled.
  void drop() {
    if (_done.isCompleted) return;
    unawaited(_subscription.cancel());
    _end();
  }

  void _took(List<int> bytes) {
    _give(bytes);
    _credit -= bytes.length;
    if (!_all && _credit <= 0 && !_held) {
      _held = true;
      _subscription.pause();
    }
  }

  void _flow() {
    if (_held && !_done.isCompleted && (_all || _credit > 0)) {
      _held = false;
      _subscription.resume();
    }
  }

  void _end() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// The signals a command can be sent, by number.
const _signals = [
  ProcessSignal.sighup,
  ProcessSignal.sigint,
  ProcessSignal.sigquit,
  ProcessSignal.sigill,
  ProcessSignal.sigtrap,
  ProcessSignal.sigabrt,
  ProcessSignal.sigbus,
  ProcessSignal.sigfpe,
  ProcessSignal.sigkill,
  ProcessSignal.sigusr1,
  ProcessSignal.sigsegv,
  ProcessSignal.sigusr2,
  ProcessSignal.sigpipe,
  ProcessSignal.sigalrm,
  ProcessSignal.sigterm,
  ProcessSignal.sigchld,
  ProcessSignal.sigcont,
  ProcessSignal.sigstop,
  ProcessSignal.sigtstp,
  ProcessSignal.sigttin,
  ProcessSignal.sigttou,
  ProcessSignal.sigurg,
  ProcessSignal.sigxcpu,
  ProcessSignal.sigxfsz,
  ProcessSignal.sigvtalrm,
  ProcessSignal.sigprof,
  ProcessSignal.sigwinch,
  ProcessSignal.sigpoll,
  ProcessSignal.sigsys,
];
