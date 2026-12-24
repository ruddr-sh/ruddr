import 'dart:convert';
import 'dart:io';

/// A real hc core of its own for a test (AGENTS.md, hc), as the server's tests
/// start one: its own `HC_SESSION` and XDG folders in a new temporary folder,
/// started with a clean environment, and stopped by [stop]. It never reaches
/// the owner's core: every `hc` command it runs carries only that
/// environment.
final class ScratchCore {
  ScratchCore._(this._directories, this._environment, this._hc, this.pid);

  /// Starts the core. `HC_BIN` names the `hc` to run; the default is the one
  /// on PATH.
  static Future<ScratchCore> start() async {
    final core = await silent();
    final ProcessResult started;
    try {
      started = await Process.run(
        core._hc,
        ['server', 'start'],
        environment: core._environment,
        includeParentEnvironment: false,
      );
    } catch (_) {
      await core.stop();
      rethrow;
    }
    core.pid = started.exitCode == 0 ? _json(started)['pid'] as int? : null;
    if (core.pid == null || !File(core.socketPath).existsSync()) {
      await core.stop();
      throw StateError(
        'the scratch core did not start: ${started.stdout}${started.stderr}',
      );
    }
    return core;
  }

  /// Its folders and its session, with no core started (A459), as a
  /// computer where hc never ran has: a server in its session
  /// ([environment]) starts one itself, which [stop] stops as it does one
  /// [start] started.
  static Future<ScratchCore> silent() async {
    final hc = Platform.environment['HC_BIN'] ?? await _which('hc');
    final directory = await Directory.systemTemp.createTemp('hc.');
    final root = directory.path;
    // hc puts its holder's socket beside the core's, as
    // `<session>.holder.<8 hex>.sock`, and a Unix socket path holds at most
    // 107 bytes: a long temporary folder gets its sockets in /dev/shm.
    final runtime = '$root/r'.length + _socketsLength <= 107
        ? await Directory('$root/r').create()
        : await Directory('/dev/shm').createTemp('hc.');
    final environment = {
      'HOME': '$root/home',
      'PATH': '/usr/local/bin:/usr/bin:/bin',
      'HC_SESSION': _session,
      'XDG_RUNTIME_DIR': runtime.path,
      'XDG_STATE_HOME': '$root/state',
      'XDG_CONFIG_HOME': '$root/config',
      'XDG_DATA_HOME': '$root/data',
      'LANG': 'C.UTF-8',
    };
    for (final folder in ['home', 'state', 'config', 'data']) {
      await Directory('$root/$folder').create();
    }
    await Process.run('chmod', ['700', runtime.path]);
    return ScratchCore._([directory, runtime], environment, hc, null);
  }

  static const _session = 's';

  /// `/herdr-core/s.holder.0123abcd.sock`.
  static const _socketsLength = 34;

  final List<Directory> _directories;
  final Map<String, String> _environment;
  final String _hc;

  /// The core process this scratch core started; none while none did.
  int? pid;

  /// Its session as hc reads it, its home and its folders, for a server
  /// that asks its socket as the service does, and starts its core there
  /// when none answers (A459): its PATH left out.
  Map<String, String> get environment => {
    for (final MapEntry(:key, :value) in _environment.entries)
      if (key != 'PATH') key: value,
  };

  String get socketPath =>
      '${_environment['XDG_RUNTIME_DIR']}/herdr-core/$_session.sock';

  /// The `hc` this core runs.
  String get hcBinary => _hc;

  /// A folder of this core's own, for terminals to run in.
  String get home => _environment['HOME']!;

  /// Runs `hc` with [arguments] against this core and returns its JSON.
  Future<Map<String, Object?>> hc(List<String> arguments) async => _json(
    await Process.run(
      _hc,
      [...arguments],
      environment: _environment,
      includeParentEnvironment: false,
    ),
  );

  /// `hc server restart`: a new core process adopts the terminals, and its
  /// event sequence starts again from zero.
  Future<void> restart() async {
    await hc(['server', 'restart']);
    pid = (await hc(['server', 'status']))['pid'] as int;
  }

  /// Stops this core and its programs, one a server started in its
  /// session too, then removes its folders.
  Future<void> stop() async {
    final pid = this.pid ?? await _startedElsewhere();
    if (pid != null) {
      await Process.run(
        _hc,
        ['server', 'stop'],
        environment: _environment,
        includeParentEnvironment: false,
      );
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (Directory('/proc/$pid').existsSync() &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (Directory('/proc/$pid').existsSync()) {
        Process.killPid(pid, ProcessSignal.sigkill);
      }
    }
    await _remove(_directories);
  }

  /// The pid of the core a server started in its session; none while its
  /// socket answers no status.
  Future<int?> _startedElsewhere() async {
    if (!File(socketPath).existsSync()) return null;
    try {
      return (await hc(['server', 'status']))['pid'] as int?;
    } on StateError {
      return null;
    }
  }

  static Future<void> _remove(List<Directory> directories) async {
    for (final directory in directories) {
      if (directory.existsSync()) await directory.delete(recursive: true);
    }
  }

  static Future<String> _which(String name) async {
    final found = await Process.run('sh', ['-c', 'command -v $name']);
    final path = (found.stdout as String).trim();
    if (found.exitCode != 0 || path.isEmpty) {
      throw StateError('no $name on PATH: set HC_BIN');
    }
    return path;
  }

  static Map<String, Object?> _json(ProcessResult result) {
    if (result.exitCode != 0) {
      throw StateError('hc failed (${result.exitCode}): ${result.stderr}');
    }
    final output = (result.stdout as String).trim();
    final decoded = output.isEmpty ? null : jsonDecode(output);
    return decoded is Map ? decoded.cast<String, Object?>() : const {};
  }
}
