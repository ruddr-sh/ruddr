@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show serverPorts;
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../../ruddr_client/test/support/server_ports.dart';
import 'hc/support/waits.dart';
import 'support/scratch_files.dart' show newScratch;
import 'support/server_process.dart';

/// A server a test starts never takes one of the owner's ports, 8740 to 8744
/// (L650): at 07:45 on 2026-12-25 one took 8743 as the owner's own server
/// was being put in anew. Each runs on a network of its own (`unshare`),
/// where nothing reaches the owner's.
void main() {
  test(
    'Given the server\'s own list of the ports it takes unless they\'re named, '
    'when a test names the ports of an installed server it starts, '
    'then it names each of them, and the API\'s.',
    () {
      final named = serverPortsNamed();

      expect(named.keys, {
        ThisMachine.portVariable,
        ...ThisMachine.installedPorts.keys,
      });
    },
  );

  group(
    'Given a machine where another program listens on each of the owner\'s ports, 8740 to 8744,',
    () {
      late Set<int> held;

      setUpAll(() => held = _ownersPorts);

      group('when a test starts an installed server there,', () {
        late _Installed server;

        setUpAll(() async => server = await _Installed.start(held: held));

        test(
          'then its proxy and its Wi-Fi listener listen, each on a port that isn\'t the owner\'s.',
          () {
            expect(
              [server.proxyPort, server.wifiPort],
              everyElement(allOf(isNotNull, isNot(isIn(_ownersPorts)))),
              reason: server.output,
            );
          },
        );
      });
    },
    testOn: 'linux',
  );

  group(
    'Given a machine where nothing listens on the owner\'s ports, 8740 to 8744,',
    () {
      late Set<int> held;

      setUpAll(() => held = const {});

      group('when a test starts an installed server there,', () {
        late _Installed server;

        setUpAll(() async => server = await _Installed.start(held: held));

        test('then it listens on none of them.', () {
          expect(server.ports, isNotEmpty, reason: server.output);
          expect(server.ports.intersection(_ownersPorts), isEmpty);
        });

        test('then it listens on no port beyond those the test names.', () {
          expect(server.ports, hasLength(serverPortNames.length));
        });
      });
    },
    testOn: 'linux',
  );
}

/// The ports the owner's server listens on, as the server has them.
final _ownersPorts = {...serverPorts, ...ThisMachine.installedPorts.values};

/// The server compiled from the sources, run in production mode as an
/// installed one is, in the environment a test gives it, stopped before a
/// test reads what it did.
final class _Installed {
  _Installed._(this.ports, this.output);

  /// The TCP ports it listened on.
  final Set<int> ports;

  /// What it printed.
  final String output;

  int? get proxyPort => proxyPortSaid(output);
  int? get wifiPort => wifiPortSaid(output);

  /// Starts it on a network of its own, where another program listens on each
  /// of [held], until it said how its proxy and its Wi-Fi listener went, the
  /// last to listen.
  static Future<_Installed> start({required Set<int> held}) async {
    final root = await newScratch('owner-ports');
    final folder = '$root/data/ruddr';
    await Directory('$folder/config').create(recursive: true);
    await File(
      'config/production.yaml',
    ).copy('$folder/config/production.yaml');
    await Link(
      '$folder/migrations',
    ).create('${Directory.current.path}/migrations');
    final process = await Process.start(
      'unshare',
      [
        '--map-root-user',
        '--net',
        'sh',
        '-c',
        r'ip link set lo up && exec "$@"',
        'sh',
        '/usr/bin/python3',
        '-c',
        _holding,
        held.join(','),
        await compiledServer(),
        '--mode',
        'production',
        '--apply-migrations',
      ],
      workingDirectory: folder,
      environment: {
        ...serverEnvironment(root, carrying: const {}, installed: true),
        'RUDDR_SHELL': '/bin/sh',
      },
      includeParentEnvironment: false,
    );
    final output = StringBuffer();
    final done = Future.wait([
      process.stdout.transform(systemEncoding.decoder).forEach(output.write),
      process.stderr.transform(systemEncoding.decoder).forEach(output.write),
    ]);
    var ended = false;
    unawaited(process.exitCode.then((_) => ended = true));
    try {
      await until(
        () =>
            ended ||
            _proxyWent.hasMatch('$output') && _wifiWent.hasMatch('$output'),
        what: 'its proxy and its Wi-Fi listener',
      );
      final ports = {
        for (final listener in await listenersOf(process.pid)) listener.port,
      };
      return _Installed._(ports, '$output');
    } finally {
      process.kill(ProcessSignal.sigkill);
      await untilDone(done, 'the server to end, killed');
    }
  }

  static final _proxyWent = RegExp('^proxy: ', multiLine: true);
  static final _wifiWent = RegExp(
    r"^wifi: a phone on your Wi-Fi (reaches|can't reach) this server",
    multiLine: true,
  );
}

/// Runs the program its arguments name after the first, whose ports another
/// process of its own holds until that program ends.
const _holding = '''
import os, socket, sys, time
held = [socket.create_server(("127.0.0.1", int(port)))
        for port in sys.argv[1].split(",") if port]
program = os.getpid()
if held and os.fork() == 0:
    while os.getppid() == program:
        time.sleep(0.05)
    os._exit(0)
for each in held:
    each.close()
os.execv(sys.argv[2], sys.argv[2:])
''';
