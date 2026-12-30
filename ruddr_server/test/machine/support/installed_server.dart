import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show hereKeyIn, portIn;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../support/server_process.dart';
import 'stand_in_installs.dart';

/// The compiled server, run in production mode as the installed one is, in a
/// world's home.
final class InstalledServer {
  InstalledServer._(this.folder, this._process, this._output);

  /// Its data folder.
  final String folder;
  final Process _process;
  final StringBuffer _output;

  /// What it printed so far.
  String get output => '$_output';

  /// Starts it on [folder], [world]'s data folder, on ports of its own, with
  /// no core to reach. It's stopped as the test or group ends.
  static Future<InstalledServer> start(
    InstallWorld world,
    String folder,
  ) async {
    final process = await Process.start(
      await compiledServer(),
      ['--mode', 'production', '--apply-migrations'],
      workingDirectory: folder,
      environment: {
        ...serverEnvironment(world.root, carrying: const {}, installed: true),
        ...world.environment,
      },
      includeParentEnvironment: false,
    );
    final output = StringBuffer();
    final done = Future.wait([
      process.stdout.transform(systemEncoding.decoder).forEach(output.write),
      process.stderr.transform(systemEncoding.decoder).forEach(output.write),
    ]);
    addTearDown(() async {
      process.kill(ProcessSignal.sigkill);
      await untilDone(done, 'the server to end, killed');
    });
    return InstalledServer._(folder, process, output);
  }

  /// Waits until it printed [line].
  Future<void> untilSaid(String line) async {
    var ended = false;
    unawaited(_process.exitCode.then((_) => ended = true));
    await until(
      () => ended || output.contains(line),
      what: 'the server to say "$line"',
    );
    if (!output.contains(line)) throw StateError('It ended:\n$output');
  }

  /// The key it wrote as it started (S956).
  String get hereKey => hereKeyIn(folder)!;

  /// A client of it that carries [key], or nothing, closed as the test or
  /// group ends.
  Client client({String? key}) {
    final client = Client('http://127.0.0.1:${portIn(folder)}/')
      ..authKeyProvider = PairedKey(key);
    addTearDown(client.close);
    return client;
  }

  /// Stops it, for a test that starts another on its folder.
  Future<void> stop() async {
    _process.kill();
    await untilDone(_process.exitCode, 'the server to end');
  }
}

/// Puts what an installed server's data folder holds before its first start in
/// [world]'s home, but its scripts and roles; the folder.
Future<String> dataFolderIn(InstallWorld world) async {
  final folder = '${world.home}/.local/share/ruddr';
  await Directory('$folder/config').create(recursive: true);
  await File(
    'config/production.yaml',
  ).copy('$folder/config/production.yaml');
  await Link(
    '$folder/migrations',
  ).create('${Directory.current.path}/migrations');
  return folder;
}
