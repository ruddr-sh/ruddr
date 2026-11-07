@Timeout(Duration(minutes: 2))
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

void main() {
  group(
    'Given the development server on a free port with a fresh database,',
    () {
      late StartedServer server;
      late List<InternetAddress> otherAddresses;

      setUpAll(() async {
        otherAddresses = [
          InternetAddress.loopbackIPv6,
          ...await nonLoopbackAddresses(),
        ];
        server = await StartedServer.start(port: await freeLoopbackPort());
        addTearDown(server.stop);
      });

      test(
        'when /readyz is called on 127.0.0.1, '
        'then it answers 200.',
        () async {
          final status = await getStatus(
            Uri.http('127.0.0.1:${server.port}', '/readyz'),
          );

          expect(status, HttpStatus.ok, reason: server.output);
        },
      );

      group(
        'when inspecting its listeners and connecting outside 127.0.0.1,',
        () {
          late List<String> listeners;
          late List<InternetAddress> accepted;

          setUpAll(() async {
            listeners = await server.listeningAddresses();
            accepted = await acceptingAddresses(otherAddresses, server.port);
          });

          test('then its only listener is on 127.0.0.1.', () {
            expect(listeners, ['127.0.0.1:${server.port}']);
          });

          test('then no other address accepts the connection.', () {
            expect(accepted, isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given API, insights and web servers configured on free ports with a fresh database,',
    () {
      late StartedServer server;
      late List<int> ports;
      late List<InternetAddress> otherAddresses;

      setUpAll(() async {
        ports = await freeLoopbackPorts(3);
        otherAddresses = [
          InternetAddress.loopbackIPv6,
          ...await nonLoopbackAddresses(),
        ];
        server = await StartedServer.start(
          port: ports[0],
          entrypoint: 'test/fixtures/with_all_servers.dart',
          additionalPorts: ports.sublist(1),
          extraConfiguration:
              '''
insightsServer:
  port: ${ports[1]}
  publicHost: localhost
  publicPort: ${ports[1]}
  publicScheme: http
webServer:
  port: ${ports[2]}
  publicHost: localhost
  publicPort: ${ports[2]}
  publicScheme: http
''',
        );
        addTearDown(server.stop);
      });

      group(
        'when checking all three servers\' health and listening addresses,',
        () {
          late List<int> statuses;
          late List<String> listeners;
          late List<InternetAddress> accepted;

          setUpAll(() async {
            statuses = [
              for (final port in ports)
                await getStatus(Uri.http('127.0.0.1:$port', '/readyz')),
            ];
            listeners = await server.listeningAddresses();
            accepted = [
              for (final port in ports)
                ...await acceptingAddresses(otherAddresses, port),
            ];
          });

          test('then every server answers 200 on 127.0.0.1.', () {
            expect(statuses, [HttpStatus.ok, HttpStatus.ok, HttpStatus.ok]);
          });

          test('then all three listeners bind only 127.0.0.1.', () {
            expect(
              listeners,
              unorderedEquals([for (final port in ports) '127.0.0.1:$port']),
            );
          });

          test('then no other address accepts a connection to any server.', () {
            expect(accepted, isEmpty);
          });
        },
      );
    },
  );
}

/// The server's real entry point in its own process, run from a scratch
/// server directory that copies the configuration and links migrations, so
/// its relative SQLite file is fresh and lands in the scratch directory.
class StartedServer {
  StartedServer._(this.port, this._process, this._directory, this._output);

  final int port;
  final Process _process;
  final Directory _directory;
  final StringBuffer _output;

  /// What the server printed so far, for failure messages.
  String get output => _output.toString();

  /// Starts the server on [port]; [environment] adds to its environment,
  /// or replaces a variable of it, such as `HC_SOCKET`.
  static Future<StartedServer> start({
    required int port,
    String entrypoint = 'bin/main.dart',
    List<int> additionalPorts = const [],
    String extraConfiguration = '',
    Map<String, String> environment = const {},
  }) async {
    final package = Directory.current.path;
    final directory = await Directory.systemTemp.createTemp('command_server.');
    StartedServer? server;
    try {
      await Directory('${directory.path}/config').create();
      final configuration = await File(
        '$package/config/development.yaml',
      ).readAsString();
      await File('${directory.path}/config/development.yaml').writeAsString(
        '$configuration\n$extraConfiguration',
      );
      await Link('${directory.path}/migrations').create('$package/migrations');

      final process = await Process.start(
        Platform.resolvedExecutable,
        [
          '$package/$entrypoint',
          '--mode',
          'development',
          '--apply-migrations',
        ],
        workingDirectory: directory.path,
        environment: {
          for (final entry in Platform.environment.entries)
            // Nor the agents' homes: the server would read them (§8.5).
            if (!entry.key.startsWith('SERVERPOD_') &&
                entry.key != 'CLAUDE_CONFIG_DIR' &&
                entry.key != 'CODEX_HOME')
              entry.key: entry.value,
          'SERVERPOD_API_SERVER_PORT': '$port',
          'SERVERPOD_SERVICE_SECRET': 'command-test-only-service-secret',
          // A scratch HOME: the server reads Claude's settings there, never
          // the owner's (SPEC §9.1).
          'HOME': '${directory.path}/home',
          // No core answers here, so the server never reaches the owner's.
          'HC_SOCKET': '${directory.path}/no-core.sock',
          ...environment,
        },
        includeParentEnvironment: false,
      );
      final output = StringBuffer();
      process.stdout.transform(systemEncoding.decoder).listen(output.write);
      process.stderr.transform(systemEncoding.decoder).listen(output.write);

      server = StartedServer._(port, process, directory, output);
      for (final listenerPort in [port, ...additionalPorts]) {
        await server._untilListening(listenerPort);
      }
      return server;
    } catch (_) {
      if (server != null) {
        await server.stop();
      } else {
        await directory.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<void> _untilListening(int listenerPort) async {
    var exited = false;
    unawaited(_process.exitCode.then((_) => exited = true));
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(deadline)) {
      if (exited) {
        throw StateError('The server exited while starting:\n$output');
      }
      try {
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          listenerPort,
          timeout: const Duration(seconds: 1),
        );
        socket.destroy();
        return;
      } on SocketException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    throw StateError(
      'The server did not listen on $listenerPort in 90 s:\n$output',
    );
  }

  /// Reads only this child process's listening sockets. The server runs on WSL,
  /// so /proc gives the actual bindings even if a firewall rejects connections.
  Future<List<String>> listeningAddresses() async {
    final inodes = <String>{};
    await for (final entry in Directory(
      '/proc/${_process.pid}/fd',
    ).list(followLinks: false)) {
      if (entry is! Link) continue;
      try {
        final target = await entry.target();
        final match = RegExp(r'^socket:\[(\d+)\]$').firstMatch(target);
        if (match != null) inodes.add(match[1]!);
      } on FileSystemException {
        // An accepted connection may close while the fd directory is read.
      }
    }

    final listeners = <String>[];
    for (final protocol in ['tcp', 'tcp6']) {
      final lines = await File(
        '/proc/${_process.pid}/net/$protocol',
      ).readAsLines();
      for (final line in lines.skip(1)) {
        final fields = line.trim().split(RegExp(r'\s+'));
        if (fields[3] != '0A' || !inodes.contains(fields[9])) continue;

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
        final address = InternetAddress.fromRawAddress(
          Uint8List.fromList(bytes),
        );
        listeners.add('${address.address}:${int.parse(local[1], radix: 16)}');
      }
    }
    return listeners;
  }

  /// Stops the process this server started, by its pid, then removes its
  /// scratch directory.
  Future<void> stop() async {
    _process.kill(ProcessSignal.sigterm);
    final stopped = await _process.exitCode
        .then((_) => true)
        .timeout(const Duration(seconds: 30), onTimeout: () => false);
    if (!stopped) {
      _process.kill(ProcessSignal.sigkill);
      await _process.exitCode;
    }
    await _directory.delete(recursive: true);
  }
}

/// A port nothing listens on now, on the loopback.
Future<int> freeLoopbackPort() async {
  return (await freeLoopbackPorts(1)).single;
}

Future<List<int>> freeLoopbackPorts(int count) async {
  final sockets = <ServerSocket>[];
  try {
    for (var index = 0; index < count; index++) {
      sockets.add(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));
    }
    return [for (final socket in sockets) socket.port];
  } finally {
    for (final socket in sockets) {
      await socket.close();
    }
  }
}

Future<int> getStatus(Uri uri) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    await response.drain<void>();
    return response.statusCode;
  } finally {
    client.close(force: true);
  }
}

/// The machine's IPv4 and global IPv6 addresses, without the loopback.
Future<List<InternetAddress>> nonLoopbackAddresses() async => [
  for (final interface in await NetworkInterface.list())
    for (final address in interface.addresses)
      if (!address.isLinkLocal) address,
];

/// Those of [addresses] that accept a TCP connection on [port].
Future<List<InternetAddress>> acceptingAddresses(
  List<InternetAddress> addresses,
  int port,
) async {
  final accepting = <InternetAddress>[];
  for (final address in addresses) {
    try {
      final socket = await Socket.connect(
        address,
        port,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      accepting.add(address);
    } on SocketException {
      // Refused, unreachable or timed out: not accepting.
    }
  }
  return accepting;
}
