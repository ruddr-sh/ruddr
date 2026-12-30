import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../../ruddr_client/test/support/server_ports.dart';
import '../hc/support/waits.dart';
import 'executables.dart' show writeExecutable;
import 'scratch_files.dart';

/// The server the tests run as a process: one executable compiled from the
/// current sources by `tool/test_server.sh`, reused by every test until the
/// sources change, however many test files run at once. [target] is the
/// entry point, relative to this package. Each call is a start: it renews
/// the build's mark, so the script keeps it for an hour from then.
Future<String> compiledServer({String target = 'bin/main.dart'}) async {
  final executable = await (_builds[target] ??= _build(target));
  // <build>/bundle/bin/<executable>: the mark is <build>/used.
  await File(
    '${File(executable).parent.parent.parent.path}/used',
  ).setLastModified(DateTime.now());
  return executable;
}

final _builds = <String, Future<String>>{};

Future<String> _build(String target) async {
  final package = Directory.current.path;
  final built = await Process.run(
    'sh',
    ['$package/tool/test_server.sh', target],
    environment: {'DART_BIN': Platform.resolvedExecutable},
  );
  if (built.exitCode != 0) {
    // The next test tries again.
    unawaited(_builds.remove(target));
    throw StateError('Building $target for the tests failed:\n${built.stderr}');
  }
  return (built.stdout as String).trim();
}

/// The environment of a server process a test starts in its scratch folder
/// [directory] (S437), where neither the server nor its login shell finds
/// the host's programs and runs their updaters, as Codex's `codex update`
/// (S436):
/// - the test's variables it carries, [carrying], this test's own unless
///   named, but Serverpod's, the ports', the agents' homes (§8.5) and zsh's
///   ZDOTDIR;
/// - a port it binds itself, and, [installed], for a server in production
///   mode, one for each of its other listeners too (L650), so it never
///   takes the owner's, 8740 to 8744, as it would for one left unnamed; a
///   development run has no other listener unless a test names its port;
/// - a scratch HOME and XDG folders, where bash, zsh and fish read their
///   profiles and the server the agents' homes, never the owner's, and the
///   system's own XDG folders alone;
/// - a PATH of [directory]'s `bin`, where a test puts the stand-ins it
///   runs, then the tests' own stand-ins for the system's tools
///   ([noWindows]), then the system's folders alone;
/// - a socket no core answers on, so it never reaches the owner's;
/// - no relays for Anywhere's endpoint, `RUDDR_ANYWHERE_RELAYS` empty, so
///   it never dials Ruddr's.
///
/// With [hcSession], the variables of a scratch hc session
/// (ScratchSession.environment), its home, runtime and XDG folders and its
/// HC_SESSION, its PATH aside, take the place of the scratch ones and of
/// the socket: the server reaches that session's core, as the service
/// would (S232).
Map<String, String> serverEnvironment(
  String directory, {
  Map<String, String>? carrying,
  Map<String, String>? hcSession,
  bool installed = false,
}) => {
  for (final MapEntry(:key, :value)
      in (carrying ?? Platform.environment).entries)
    if (!key.startsWith('SERVERPOD_') &&
        !serverPortNames.containsValue(key) &&
        key != 'CLAUDE_CONFIG_DIR' &&
        key != 'CODEX_HOME' &&
        key != 'ZDOTDIR')
      key: value,
  'SERVERPOD_API_SERVER_PORT': '0',
  if (installed) ...serverPortsNamed(),
  'SERVERPOD_SERVICE_SECRET': 'ruddr-test-only-service-secret',
  if (hcSession == null) ...{
    'HOME': '$directory/home',
    'XDG_CONFIG_HOME': '$directory/config-home',
    'XDG_DATA_HOME': '$directory/data',
    'XDG_STATE_HOME': '$directory/state',
    'XDG_CACHE_HOME': '$directory/cache',
    'XDG_RUNTIME_DIR': '$directory/run',
    'HC_SOCKET': '$directory/no-core.sock',
  } else
    for (final MapEntry(:key, :value) in hcSession.entries)
      if (key != 'PATH') key: value,
  'XDG_CONFIG_DIRS': '/etc/xdg',
  'XDG_DATA_DIRS': '/usr/local/share:/usr/share',
  'PATH': '$directory/bin:$noWindows:/usr/bin:/bin',
  'RUDDR_ANYWHERE_RELAYS': '',
};

/// The folder of the tests' `wslpath` (S547), on each test server's PATH
/// ([serverEnvironment]): WSL's own, but it names no folder for Windows'
/// drives, so a test's server finds no drive C:, starts no PowerShell loop
/// on the Windows beside it, and reaches nothing else of it, as reg.exe.
/// A test of the loop gives its server a `wslpath` of its own, in its
/// `bin`, which comes first.
String get noWindows => '${Directory.current.path}/test/support/no_windows';

/// The port a server that printed [output] said its Wi-Fi listener listens on
/// (S448; WifiListener); null before it said, and for a server that runs
/// none, as a development run without `RUDDR_WIFI_PORT`.
int? wifiPortSaid(String output) => _portIn(
  output,
  r'wifi: a phone on your Wi-Fi reaches this server through 127\.0\.0\.1:',
);

/// The port a server that printed [output] said its proxy for localhost links
/// listens on (S375; LocalProxy); null before it said, and for a server that
/// runs none, as a development run without `RUDDR_PROXY_PORT`.
int? proxyPortSaid(String output) => _portIn(
  output,
  r'proxy: localhost links reach this machine through 127\.0\.0\.1:',
);

/// The port [output] names after [line].
int? _portIn(String output, String line) =>
    switch (RegExp('$line(\\d+)').firstMatch(output)?.group(1)) {
      final port? => int.parse(port),
      null => null,
    };

/// The Mac app in [directory], `Ruddr.app`, carrying the server compiled
/// from the sources ([compiledServer]) in its `Contents/Resources/server`,
/// as carry_server.sh puts the bundle there, with [files] beside the
/// server's program, by their path in that folder. Returns that folder:
/// its program is `bundle/bin/main` in it.
Future<String> appCarrying(
  String directory, {
  required Map<String, String> files,
}) async {
  final carried = '$directory/Ruddr.app/Contents/Resources/server';
  final compiled = File(await compiledServer()).parent.parent.path;
  await Directory(carried).create(recursive: true);
  final copied = await Process.run('cp', ['-R', compiled, '$carried/bundle']);
  if (copied.exitCode != 0) throw StateError('${copied.stderr}');
  await writeFiles(carried, files);
  return carried;
}

/// A TCP socket a process listens on.
typedef Listener = ({InternetAddress address, int port});

/// The TCP sockets the process [pid] listens on, as the kernel has them:
/// its own, never another's on the same port.
Future<List<Listener>> listenersOf(int pid) async {
  final inodes = <String>{};
  try {
    await for (final entry in Directory(
      '/proc/$pid/fd',
    ).list(followLinks: false)) {
      if (entry is! Link) continue;
      try {
        final target = await entry.target();
        final match = RegExp(r'^socket:\[(\d+)\]$').firstMatch(target);
        if (match != null) inodes.add(match[1]!);
      } on FileSystemException {
        // A descriptor may close while the directory is read.
      }
    }
  } on FileSystemException {
    // The process is gone.
    return const [];
  }

  final listeners = <Listener>[];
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
      final local = fields[1].split(':');
      final hex = local[0];
      final bytes = <int>[];
      for (var word = 0; word < hex.length; word += 8) {
        for (var byte = 6; byte >= 0; byte -= 2) {
          bytes.add(
            int.parse(hex.substring(word + byte, word + byte + 2), radix: 16),
          );
        }
      }
      listeners.add((
        address: InternetAddress.fromRawAddress(Uint8List.fromList(bytes)),
        port: int.parse(local[1], radix: 16),
      ));
    }
  }
  return listeners;
}

/// Waits until [process] listens on [count] TCP ports, and returns them,
/// lowest first: the ports that server bound, read from its own sockets, so
/// no other process can answer for it. Fails when it exits first, or
/// reports a port it couldn't bind.
Future<List<int>> untilListening(
  Process process, {
  required String Function() output,
  int count = 1,
  Duration within = hangAfter,
}) async {
  var exited = false;
  unawaited(process.exitCode.then((_) => exited = true));
  final deadline = DateTime.now().add(within);
  while (DateTime.now().isBefore(deadline)) {
    if (exited) {
      throw StateError('The server exited while starting:\n${output()}');
    }
    if (output().contains('Failed to bind socket')) {
      throw StateError('The server could not bind its port:\n${output()}');
    }
    final ports = {
      for (final listener in await listenersOf(process.pid)) listener.port,
    }.toList()..sort();
    if (ports.length >= count) return ports;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError(
    'The server did not listen on $count port(s) in '
    '${within.inSeconds} s:\n${output()}',
  );
}

/// Starts the development server in [directory], where its database is,
/// applying this package's migrations to it, from the executable compiled
/// once from the sources, with no hc core, on a port it binds itself, again
/// as often as it's asked, until `/readyz` on that port answers 200 or 60 s
/// pass, then, with [until], until it holds too, as what the server's start
/// writes after it answers, then stops it. The port is the one read from
/// the server's own sockets, so no other test's server can answer for it.
/// Returns the last answer and what it printed.
Future<(int, String)> startAndStop(
  String directory, {
  Future<bool> Function()? until,
}) async {
  final package = Directory.current.path;
  await Directory('$directory/config').create(recursive: true);
  await File(
    '$package/config/development.yaml',
  ).copy('$directory/config/development.yaml');
  final migrations = Link('$directory/migrations');
  if (!migrations.existsSync()) await migrations.create('$package/migrations');
  final server = await Process.start(
    await compiledServer(),
    ['--mode', 'development', '--apply-migrations'],
    workingDirectory: directory,
    environment: serverEnvironment(directory),
    includeParentEnvironment: false,
  );
  final output = StringBuffer();
  final done = Future.wait([
    server.stdout.transform(systemEncoding.decoder).forEach(output.write),
    server.stderr.transform(systemEncoding.decoder).forEach(output.write),
  ]);
  var readyz = 0;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 1);
  try {
    final port = (await untilListening(
      server,
      output: output.toString,
    )).single;
    final deadline = DateTime.now().add(hangAfter);
    while (readyz != 200 && DateTime.now().isBefore(deadline)) {
      try {
        final request = await client.get('127.0.0.1', port, '/readyz');
        final response = await request.close();
        await response.drain<void>();
        readyz = response.statusCode;
      } on SocketException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      } on HttpException {
        // A server still starting can take the connection and close it
        // before it answers.
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    // The agents start once it answers: what their start writes, as each
    // row's record, comes after.
    while (readyz == 200 &&
        until != null &&
        !await until() &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  } on StateError {
    // It never listened: the expects say so, with what it printed.
  } finally {
    client.close(force: true);
    server.kill(ProcessSignal.sigterm);
    await server.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        server.kill(ProcessSignal.sigkill);
        return server.exitCode;
      },
    );
    await done;
  }
  return (readyz, '$output');
}

/// What a start of the server printed until it ran the login shell it asks
/// for your tools' path, the names of the variables that shell was given
/// (S196), and the files it may have open at once, then the most it can ask
/// for (S981).
typedef ShellStart = ({
  String output,
  Set<String> shellVariables,
  ({String now, String most}) shellFiles,
});

/// Starts [server], the server compiled from the sources
/// ([compiledServer]), with [arguments], such as `--mode production` as the
/// installed server's or `--mode development`, until it runs its login
/// shell, then stops it and that shell. The shell is a script that writes down its
/// environment and its limit on open files, and holds the start there, so the server never reaches its
/// database, its port or its backups. The server runs in a scratch
/// environment under [directory] ([serverEnvironment]), none of this
/// test's variables: its own HOME, PATH and XDG folders, so even the
/// installed server's data folder is a scratch one, no hc core, and a port
/// of its own.
Future<ShellStart> startToShell(
  String directory, {
  required String server,
  required List<String> arguments,
}) async {
  final shell = File('$directory/login-shell');
  final written = File('$directory/login-shell.env');
  final files = File('$directory/login-shell.files');
  final pid = File('$directory/login-shell.pid');
  writeExecutable(
    shell.path,
    '#!/bin/sh\n'
    'echo \$\$ > "${pid.path}"\n'
    '{ ulimit -S -n; ulimit -H -n; } > "${files.path}"\n'
    'env > "${written.path}.part"\n'
    'mv "${written.path}.part" "${written.path}"\n'
    'exec sleep 60\n',
  );
  final started = await Process.start(
    server,
    arguments,
    workingDirectory: directory,
    environment: {
      ...serverEnvironment(
        directory,
        carrying: const {},
        installed: arguments.contains('production'),
      ),
      'RUDDR_SHELL': shell.path,
    },
    includeParentEnvironment: false,
  );
  final output = StringBuffer();
  final done = Future.wait([
    started.stdout.transform(systemEncoding.decoder).forEach(output.write),
    started.stderr.transform(systemEncoding.decoder).forEach(output.write),
  ]);
  var exited = false;
  unawaited(started.exitCode.then((_) => exited = true));
  try {
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (!await written.exists()) {
      if (exited || DateTime.now().isAfter(deadline)) {
        throw StateError('The server never ran its login shell:\n$output');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  } finally {
    // The shell holds the start for the 10 s the server waits on it: both
    // stop well before.
    started.kill(ProcessSignal.sigkill);
    if (await pid.exists()) {
      Process.killPid(
        int.parse((await pid.readAsString()).trim()),
        ProcessSignal.sigkill,
      );
    }
    await started.exitCode;
    // All it printed before it was stopped, read to the end.
    await done;
  }
  final [now, most] = await files.readAsLines();
  return (
    output: '$output',
    shellFiles: (now: now, most: most),
    shellVariables: {
      for (final line in await written.readAsLines())
        if (line.indexOf('=') case final at when at > 0) line.substring(0, at),
    },
  );
}
