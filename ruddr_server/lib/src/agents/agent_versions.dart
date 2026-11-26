import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import 'agent_machine.dart' show olderVersion;
import 'launch_recipe.dart';

/// Runs [program] with [arguments], as a launch would find it.
typedef RunProgram =
    Future<ProcessResult> Function(String program, List<String> arguments);

/// Makes a timer that calls [callback] once [after] has passed: the
/// clock's own, or a test's.
typedef VersionTimer = Timer Function(Duration after, void Function() callback);

/// The version of Claude Code and of Codex installed on this machine
/// (S147; agents.md, Onto a new Claude Code or Codex): each program's
/// `--version`, run as the launch recipe runs it, through the login shell
/// (LaunchRecipe.loginShell), as the server starts and every [every]. An
/// agent on an older one moves onto it at its next rest (Relaunches).
final class AgentVersions {
  /// Reads each program through [shell], the login shell by default, as a
  /// launch runs it, each check killed once it has run [checkFor]; or
  /// through [run], a test's, instead.
  AgentVersions({
    this.run,
    this.every = const Duration(minutes: 30),
    this.shell = LaunchRecipe.loginShell,
    this.checkFor = const Duration(minutes: 1),
    DateTime Function()? now,
    VersionTimer? timer,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// How often the installed versions are read again.
  final Duration every;

  /// The command a program runs through, the program and its arguments
  /// after it.
  final List<String> shell;

  /// How long a check may run before it's killed, as one hung in the
  /// login shell would stay.
  final Duration checkFor;

  /// What each program runs through instead of [shell], a test's.
  final RunProgram? run;

  /// The checks running now, killed as the versions close.
  final _running = <Process>{};
  final DateTime Function() _now;
  final VersionTimer _timer;
  final void Function(String message) _log;

  final _installed = <AgentKind, ({String version, DateTime foundAt})>{};
  final _looks = <Future<void> Function(AgentKind kind)>[];
  Timer? _again;
  var _closed = false;

  /// Each vendor's program, as its launch names it.
  static const programs = {
    AgentKind.claude: 'claude',
    AgentKind.codex: 'codex',
  };

  /// What the program of [kind] is as installed, as last read; null before
  /// the first read, and when it couldn't be read.
  String? installed(AgentKind kind) => _installed[kind]?.version;

  /// When the server first read [kind]'s installed version as it is now:
  /// an agent on an older one moves at a rest after it. Null with none.
  DateTime? foundAt(AgentKind kind) => _installed[kind]?.foundAt;

  /// Has [look] told of each vendor whose installed version changed, as
  /// each read finds it, the read completing once [look] is done: what the
  /// version asks of the agents, as their moves (VersionMoves), holds once
  /// the read does. Returns how to stop.
  void Function() whenFound(Future<void> Function(AgentKind kind) look) {
    _looks.add(look);
    return () => _looks.remove(look);
  }

  /// Reads both programs now, then again every [every].
  Future<void> start() async {
    await read();
    _schedule();
  }

  void _schedule() {
    if (_closed) return;
    _again = _timer(every, () {
      unawaited(read().whenComplete(_schedule));
    });
  }

  Future<void> close() async {
    _closed = true;
    _again?.cancel();
    for (final process in _running) {
      process.kill(ProcessSignal.sigkill);
    }
  }

  /// Reads each program's installed version now; one that can't be read
  /// keeps none, and is logged.
  Future<void> read() async {
    for (final MapEntry(key: kind, value: program) in programs.entries) {
      if (_closed) return;
      String? version;
      try {
        final ran = await (run ?? _throughShell)(program, const [
          '--version',
        ]);
        version = ran.exitCode == 0 ? versionIn('${ran.stdout}') : null;
        if (version == null) {
          _log(
            'no version from $program --version: exit ${ran.exitCode}, '
            '${'${ran.stderr}'.trim()}',
          );
        }
      } on Object catch (error) {
        _log('could not run $program --version: $error');
      }
      if (_closed) return;
      final before = _installed[kind]?.version;
      if (version == before) continue;
      if (version == null) {
        _installed.remove(kind);
      } else {
        _installed[kind] = (version: version, foundAt: _now().toUtc());
        _log('$program $version is installed');
      }
      for (final look in _looks.toList()) {
        try {
          await look(kind);
        } on Object catch (error) {
          _log('could not tell $program\'s version: $error');
        }
      }
    }
  }

  /// The version a program's `--version` prints in [output], as Claude
  /// Code's `2.1.330 (Claude Code)` and Codex's `codex-cli 0.169.0` do:
  /// the first of its last line that names one, after what the login
  /// shell's own files print before it, such as `nvm 0.39.0`; null for
  /// none.
  static String? versionIn(String output) {
    final dotted = RegExp(r'\d+(?:\.\d+)+');
    for (final line in output.split('\n').reversed) {
      if (dotted.firstMatch(line) case final match?) return match.group(0);
    }
    return null;
  }

  /// Whether [installed] is newer than [running], the version an agent
  /// would move from, part by part, as the records order them
  /// ([olderVersion]).
  static bool newer(String installed, String running) =>
      olderVersion(running, installed);

  /// [program] run through [shell], as hc runs a launch's; killed, and a
  /// [TimeoutException], once it has run [checkFor].
  Future<ProcessResult> _throughShell(
    String program,
    List<String> arguments,
  ) async {
    final process = await Process.start(shell.first, [
      ...shell.skip(1),
      program,
      ...arguments,
    ]);
    // Closed as it started: it runs no longer than the versions.
    if (_closed) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      throw StateError('the versions closed as $program started');
    }
    _running.add(process);
    try {
      unawaited(process.stdin.close());
      final out = process.stdout.transform(systemEncoding.decoder).join();
      final err = process.stderr.transform(systemEncoding.decoder).join();
      final exitCode = await process.exitCode.timeout(
        checkFor,
        onTimeout: () {
          process.kill(ProcessSignal.sigkill);
          throw TimeoutException('$program ran over its time', checkFor);
        },
      );
      return ProcessResult(process.pid, exitCode, await out, await err);
    } finally {
      _running.remove(process);
    }
  }
}
