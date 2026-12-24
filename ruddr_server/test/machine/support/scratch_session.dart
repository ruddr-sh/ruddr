import 'dart:convert';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/machine/core_start.dart';

/// A scratch hc session for a test whose code starts hc's core itself
/// (S232; AGENTS.md, hc): its own HC_SESSION, runtime folder and XDG
/// folders, and a home whose profile names those folders, so a clean login
/// shell there finds them; never your core. hc_client's [ScratchCore]
/// starts its core at once and keeps its environment to itself, so it
/// can't be a session the code under test starts a core in.
///
/// `hc server status` starts a core where none runs, so the core's pid is
/// asked only of a core that answers.
final class ScratchSession {
  ScratchSession._(this.root, this.runtime, this.binary);

  /// The hc a scratch session runs: `HC_BIN`, else the one on PATH; null
  /// where there's none, for a test to skip on.
  static String? get hc => ScratchCore.binary;

  /// The session its core is named by.
  static const session = 's232';

  /// Makes the session's folders, with no core running in them, for the
  /// hc at [hc], else [ScratchSession.hc] (S602). [stop] removes them.
  static Future<ScratchSession> make({String? hc}) async {
    final root = (await Directory('/dev/shm').createTemp('s232.')).path;
    for (final folder in ['run', 'home', 'state', 'config', 'data']) {
      await Directory('$root/$folder').create();
    }
    await Process.run('chmod', ['700', '$root/run']);
    final made = ScratchSession._(root, '$root/run', hc ?? ScratchSession.hc);
    await File('$root/home/.profile').writeAsString(
      [
        for (final name in [
          'XDG_STATE_HOME',
          'XDG_CONFIG_HOME',
          'XDG_DATA_HOME',
        ])
          'export $name="${made.environment[name]}"',
        '',
      ].join('\n'),
    );
    return made;
  }

  /// Its folder, which holds all of its others.
  final String root;

  /// The runtime folder hc keeps its sockets in.
  final String runtime;

  /// The hc this session runs its own calls with, its stop's among them.
  final String? binary;

  /// What a program needs to reach this session's core alone: its home,
  /// its folders, its session and a bare PATH.
  Map<String, String> get environment => {
    'HOME': '$root/home',
    'PATH': '/usr/bin:/bin',
    'HC_SESSION': session,
    'XDG_RUNTIME_DIR': runtime,
    'XDG_STATE_HOME': '$root/state',
    'XDG_CONFIG_HOME': '$root/config',
    'XDG_DATA_HOME': '$root/data',
    'LANG': 'C.UTF-8',
  };

  /// The socket its core answers on.
  String get socketPath => '$runtime/herdr-core/$session.sock';

  /// Starts its core, as hc_client's [ScratchCore] does: hc's own start in
  /// its environment alone. Returns the core's pid.
  Future<int> startCore() async {
    final started = await _hc(['server', 'start', '--json']);
    return started['pid']! as int;
  }

  /// Stops its core with hc's own stop, as a core that goes stops.
  Future<void> stopCore() async {
    await _hc(['server', 'stop', '--json']);
  }

  /// The pid of the core that answers on [socketPath]; null when none does.
  Future<int?> corePid() async {
    if (!await coreAnswers(socketPath)) return null;
    return (await _hc(['server', 'status', '--json']))['pid'] as int?;
  }

  /// The version of the core that answers on [socketPath], as hc's
  /// `server status` tells it (S602); null when none answers.
  Future<String?> coreVersion() async {
    if (!await coreAnswers(socketPath)) return null;
    return (await _hc(['server', 'status', '--json']))['version'] as String?;
  }

  /// The variables of the process [pid], as it runs.
  static Future<Map<String, String>> environmentOf(int pid) async {
    final bytes = await File('/proc/$pid/environ').readAsBytes();
    return {
      for (final entry in utf8.decode(bytes).split('\x00'))
        if (entry.indexOf('=') case final at when at > 0)
          entry.substring(0, at): entry.substring(at + 1),
    };
  }

  /// Stops the core that runs in it, if one answers, with hc's stop, then
  /// by its pid if it's still there after 10 s; then removes its folders.
  Future<void> stop() async {
    final pid = await corePid();
    if (pid != null) {
      await Process.run(
        binary!,
        ['server', 'stop', '--json'],
        environment: environment,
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
    await Directory(root).delete(recursive: true);
  }

  Future<Map<String, Object?>> _hc(List<String> arguments) async {
    final result = await Process.run(
      binary!,
      arguments,
      environment: environment,
      includeParentEnvironment: false,
    );
    if (result.exitCode != 0) {
      throw StateError('hc ${arguments.join(' ')} failed: ${result.stderr}');
    }
    final output = (result.stdout as String).trim();
    final decoded = output.isEmpty ? null : jsonDecode(output);
    return decoded is Map ? decoded.cast<String, Object?>() : const {};
  }
}
