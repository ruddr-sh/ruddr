import 'dart:async';
import 'dart:io';

import 'scratch_core.dart';

/// A loopback port no one listens on now. Never the service's 8740, nor
/// Serverpod's 8080 to 8082, which the owner's other projects hold.
Future<int> freeLoopbackPort() async {
  while (true) {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    if (port < 8080 || port > 8082 && (port < 8740 || port > 8742)) {
      return port;
    }
  }
}

/// The app's server, run from `command_server` as its own tests run it: in a
/// new folder with a fresh database, on [port], over [core], with a clean
/// environment whose HOME is the core's. Never the service, and never the
/// owner's core or transcripts. [stop] ends it by its pid.
final class StartedServer {
  StartedServer._(this.port, this._core, this._directory);

  final int port;
  final ScratchCore _core;
  final Directory _directory;
  Process? _process;
  final _output = StringBuffer();

  /// What the server printed so far, for failure messages.
  String get output => _output.toString();

  /// The server's folder, beside this package.
  static String get package =>
      Directory('${Directory.current.path}/../command_server').absolute.path;

  /// Starts the server on [port] over [core].
  static Future<StartedServer> start({
    required int port,
    required ScratchCore core,
  }) async {
    final directory = await Directory.systemTemp.createTemp('command_server.');
    final server = StartedServer._(port, core, directory);
    try {
      await Directory('${directory.path}/config').create();
      await File(
        '$package/config/development.yaml',
      ).copy('${directory.path}/config/development.yaml');
      await Link('${directory.path}/migrations').create('$package/migrations');
      await Link('${directory.path}/hooks').create('$package/hooks');
      // Native build hooks need a package at the scratch working directory.
      // The server still reads its config and database from that directory.
      await Link(
        '${directory.path}/pubspec.yaml',
      ).create('$package/pubspec.yaml');
      await Link(
        '${directory.path}/pubspec.lock',
      ).create('$package/pubspec.lock');
      await Link('${directory.path}/.dart_tool').create('$package/.dart_tool');
      await server._run();
      return server;
    } catch (_) {
      await server.stop();
      rethrow;
    }
  }

  Future<void> _run() async {
    final dart = Platform.environment['DART_BIN'] ?? await _which('dart');
    final process = await Process.start(
      dart,
      [
        'run',
        '$package/bin/main.dart',
        '--mode',
        'development',
        '--apply-migrations',
      ],
      workingDirectory: _directory.path,
      environment: {
        'HOME': _core.home,
        'PATH': '${File(dart).parent.path}:/usr/local/bin:/usr/bin:/bin',
        'LANG': 'C.UTF-8',
        'SERVERPOD_API_SERVER_PORT': '$port',
        'SERVERPOD_SERVICE_SECRET': 'command-test-only-service-secret',
        'HC_SOCKET': _core.socketPath,
      },
      includeParentEnvironment: false,
    );
    _process = process;
    process.stdout.transform(systemEncoding.decoder).listen(_output.write);
    process.stderr.transform(systemEncoding.decoder).listen(_output.write);
    await _untilListening(process);
  }

  Future<void> _untilListening(Process process) async {
    var exited = false;
    unawaited(process.exitCode.then((_) => exited = true));
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(deadline)) {
      if (exited) {
        throw StateError('The server exited while starting:\n$output');
      }
      try {
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          port,
          timeout: const Duration(seconds: 1),
        );
        socket.destroy();
        return;
      } on SocketException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    throw StateError('The server did not listen on $port in 90 s:\n$output');
  }

  /// Ends the server's process, as a crash or a restart does, and starts it
  /// again on the same port, with the same database.
  Future<void> restart() async {
    await _end();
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
