import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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
  Duration within = const Duration(seconds: 90),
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
