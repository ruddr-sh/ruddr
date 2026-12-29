import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../../../ruddr_client/test/support/free_ports.dart';
import 'scratch_core.dart';

/// The app's server, run as `ruddr_server`'s own tests run it: the one
/// executable `ruddr_server/tool/test_server.sh` compiles from the
/// server's sources and every test reuses until they change, in a new
/// folder with a fresh database, over [core], with a clean environment whose
/// HOME is the core's and whose PATH holds the system's folders alone, as
/// the server's own tests give it (`serverEnvironment`, S437): its login
/// shell finds none of the host's agents, and runs none of their updaters,
/// as Codex's `codex update`. Before them, the server's tests' `wslpath`
/// (S547; `noWindows`), which names no drive of Windows', so it runs no
/// program on the Windows beside WSL: no PowerShell loop, no reg.exe. Its
/// Anywhere names no relays (`RUDDR_ANYWHERE_RELAYS`), so it never dials
/// Ruddr's. It binds [port], one named for it alone
/// ([freePorts]), as a [restart] binds it again: never the
/// service's 8740, nor Serverpod's 8080 to 8082, which the owner's other
/// projects hold, and never a port another test's server answers on. Never
/// the service, and never the owner's core or transcripts. [stop] ends it
/// by its pid.
final class StartedServer {
  StartedServer._(
    this._core,
    this._directory,
    this._executable,
    this._environment,
    this._inSession,
    this.port, {
    this._lacks,
  });

  final ScratchCore _core;
  final Directory _directory;
  final String _executable;

  /// What its environment holds beside the clean one it runs in.
  final Map<String, String> _environment;

  /// Whether it runs in its core's session ([start]).
  final bool _inSession;

  /// What it lacks, as one older than the app; null for the server as it is.
  Set<String>? _lacks;
  Process? _process;
  final _output = StringBuffer();

  /// The port this server binds, and binds again after [restart].
  final int port;

  /// The executable this server runs, as `tool/test_server.sh` built it.
  String get executable => _executable;

  /// What the server printed so far, for failure messages.
  String get output => _output.toString();

  /// The server's folder, beside this package.
  static String get package =>
      Directory('${Directory.current.path}/../ruddr_server').absolute.path;

  /// Starts the server over [core], [environment] added to its clean one,
  /// and [files] in its folder, its data folder, before it starts, each a
  /// text by its path there, as a sign-in it keeps (A332). [inSession], it
  /// runs in [core]'s session ([ScratchCore.environment]), as the service
  /// runs in yours, and asks its socket as the service does, starting its
  /// core there when none answers (A459), with the hooks' own
  /// `start-core.sh` run `--without-unit`, as a test's core has no user
  /// manager to keep it (S232): never one of systemd's.
  ///
  /// With [lacks], it's one older than the app (A642): it lacks each call and
  /// stream these name, as `notes.setTitle`, or each whole endpoint, as
  /// `pictures`, until its [update] (`ruddr_server/test/fixtures/as_older.dart`).
  static Future<StartedServer> start({
    required ScratchCore core,
    Map<String, String> environment = const {},
    Map<String, String> files = const {},
    bool inSession = false,
    Set<String>? lacks,
  }) async {
    final executable = await _compiled(
      lacks == null ? 'bin/main.dart' : 'test/fixtures/as_older.dart',
    );
    final directory = await Directory.systemTemp.createTemp('ruddr_server.');
    final server = StartedServer._(
      core,
      directory,
      executable,
      environment,
      inSession,
      (await freePorts(1)).single,
      lacks: lacks,
    );
    try {
      for (final MapEntry(key: path, value: text) in files.entries) {
        final file = File('${directory.path}/$path');
        await file.parent.create(recursive: true);
        await file.writeAsString(text);
      }
      await Directory('${directory.path}/config').create();
      await File(
        '$package/config/development.yaml',
      ).copy('${directory.path}/config/development.yaml');
      await Link('${directory.path}/migrations').create('$package/migrations');
      if (inSession) {
        await _hooksWithoutUnit('${directory.path}/hooks');
      } else {
        await Link('${directory.path}/hooks').create('$package/hooks');
      }
      await server._run();
      return server;
    } catch (_) {
      await server.stop();
      rethrow;
    }
  }

  /// The package's hooks in [folder], each linked, but `start-core.sh`, a
  /// script that runs the package's with `--without-unit` (S232).
  static Future<void> _hooksWithoutUnit(String folder) async {
    await Directory(folder).create();
    await for (final hook in Directory('$package/hooks').list()) {
      final name = hook.path.split('/').last;
      if (name == 'start-core.sh') continue;
      await Link('$folder/$name').create(hook.path);
    }
    final start = File('$folder/start-core.sh');
    await start.writeAsString(
      '#!/bin/sh\n'
      "exec '$package/hooks/start-core.sh' --without-unit \"\$@\"\n",
    );
    await Process.run('chmod', ['+x', start.path]);
  }

  /// The compiled server whose entry is [target], built once per test process
  /// at most.
  static Future<String> _compiled(String target) =>
      _builds[target] ??= () async {
        final dart = Platform.environment['DART_BIN'] ?? await _which('dart');
        final built = await Process.run(
          'sh',
          ['$package/tool/test_server.sh', target],
          environment: {'DART_BIN': dart},
        );
        if (built.exitCode != 0) {
          _builds.remove(target)?.ignore();
          throw StateError('Building the server failed:\n${built.stderr}');
        }
        return (built.stdout as String).trim();
      }();

  static final _builds = <String, Future<String>>{};

  Future<void> _run() async {
    // A start or restart renews its build's mark, <build>/used beside the
    // bundle, so test_server.sh keeps the build for an hour from then.
    await File(
      '${File(_executable).parent.parent.parent.path}/used',
    ).setLastModified(DateTime.now());
    // The last run's, for this one to say it anew.
    if (_older.existsSync()) await _older.delete();
    final process = await Process.start(
      _executable,
      ['--mode', 'development', '--apply-migrations'],
      workingDirectory: _directory.path,
      environment: {
        'HOME': _core.home,
        'PATH': '$package/test/support/no_windows:/usr/bin:/bin',
        'LANG': 'C.UTF-8',
        'SERVERPOD_API_SERVER_PORT': '$port',
        'SERVERPOD_SERVICE_SECRET': 'ruddr-test-only-service-secret',
        if (_inSession) ..._core.environment else 'HC_SOCKET': _core.socketPath,
        'RUDDR_ANYWHERE_RELAYS': '',
        'LACKS': ?_lacks?.join(','),
        ..._environment,
      },
      includeParentEnvironment: false,
    );
    _process = process;
    process.stdout.transform(systemEncoding.decoder).listen(_output.write);
    process.stderr.transform(systemEncoding.decoder).listen(_output.write);
    await _untilListening(process);
    if (_lacks != null) await _untilOlder(process);
  }

  /// Waits until [process] says that it lacks what it was told to.
  Future<void> _untilOlder(Process process) async {
    var exited = false;
    unawaited(process.exitCode.then((_) => exited = true));
    while (!_older.existsSync()) {
      if (exited) throw StateError('The server exited:\n$output');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  File get _older => File('${_directory.path}/older');

  /// How many times it was asked for [call], one it lacks.
  int asksFor(String call) =>
      output.split('\n').where((line) => line == 'lacks $call').length;

  /// Its update: it restarts as the server is now, lacking nothing.
  Future<void> update() async {
    await _end();
    _lacks = const {};
    await _run();
  }

  /// Waits until [process] listens on [port], read from its own sockets, so
  /// no other server can answer for it.
  Future<void> _untilListening(Process process) async {
    var exited = false;
    unawaited(process.exitCode.then((_) => exited = true));
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(deadline)) {
      if (exited) {
        throw StateError('The server exited while starting:\n$output');
      }
      if (output.contains('Failed to bind socket')) {
        throw StateError('The server could not bind its port:\n$output');
      }
      if ((await _listeningPorts(process.pid)).contains(port)) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    throw StateError('The server did not listen on $port in 90 s:\n$output');
  }

  /// Gives it [roles], each role file's text by its name, in its roles/
  /// folder, which it reads again at each list and launch (SPEC §19).
  Future<void> giveRoles(Map<String, String> roles) async {
    final folder = await Directory('${_directory.path}/roles').create();
    for (final MapEntry(key: name, value: text) in roles.entries) {
      await File('${folder.path}/$name.md').writeAsString(text);
    }
  }

  /// Ends the server's process, as a crash or a restart does, and starts it
  /// again on the same port, with the same database, once [meanwhile], what's
  /// done with it away, has ended.
  Future<void> restart({Future<void> Function()? meanwhile}) async {
    await _end();
    await meanwhile?.call();
    await _run();
  }

  /// Ends the server's process by its pid.
  Future<void> _end() async {
    final process = _process;
    if (process == null) return;
    _process = null;
    process.kill();
    final ended = await process.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    if (ended == -1) await process.exitCode;
  }

  /// Ends the server and removes its folder.
  Future<void> stop() async {
    await _end();
    if (_directory.existsSync()) await _directory.delete(recursive: true);
  }

  static Future<String> _which(String name) async {
    final found = await Process.run('sh', ['-c', 'command -v $name']);
    final path = (found.stdout as String).trim();
    if (found.exitCode != 0 || path.isEmpty) {
      throw StateError('no $name on PATH: set DART_BIN');
    }
    return path;
  }
}

/// Gives [api] the app's token (S269; platform.md, *Answering as you*): it
/// claims its server's open claim, as the desktop app's first connection
/// does (`ServerBackend.startPairing`), and every call and stream after
/// carries the token, so what it sends in your voice is taken. It opens no
/// watch of where the app stands, so nothing of it outlives the test's
/// client.
Future<void> pairAsDesktop(ServerApi api) async {
  api.pairedToken = (await api.claimPairing(
    wire.DevicePlatform.linux,
    null,
  )).token;
}

/// The TCP ports the process [pid] listens on, lowest first, as the kernel
/// has its own sockets.
Future<List<int>> _listeningPorts(int pid) async {
  final inodes = <String>{};
  try {
    await for (final entry in Directory(
      '/proc/$pid/fd',
    ).list(followLinks: false)) {
      if (entry is! Link) continue;
      try {
        final match = RegExp(
          r'^socket:\[(\d+)\]$',
        ).firstMatch(await entry.target());
        if (match != null) inodes.add(match[1]!);
      } on FileSystemException {
        // A descriptor may close while the directory is read.
      }
    }
  } on FileSystemException {
    return const [];
  }
  final ports = <int>{};
  for (final protocol in ['tcp', 'tcp6']) {
    final List<String> lines;
    try {
      lines = await File('/proc/$pid/net/$protocol').readAsLines();
    } on FileSystemException {
      continue;
    }
    for (final line in lines.skip(1)) {
      final fields = line.trim().split(RegExp(r'\s+'));
      if (fields.length < 10 || fields[3] != '0A') continue;
      if (!inodes.contains(fields[9])) continue;
      ports.add(int.parse(fields[1].split(':')[1], radix: 16));
    }
  }
  return ports.toList()..sort();
}
