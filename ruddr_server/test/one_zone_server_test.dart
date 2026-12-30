import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'hc/support/waits.dart';
import 'pairing/support/wifi_clients.dart';
import 'server_start_test.dart' show StartedServer;
import 'support/server_process.dart' show compiledServer, serverEnvironment;

/// The whole server lives in one zone (S971): a read that several of your
/// devices wait for tells each of them that it failed, on whichever of the
/// server's ports they are, and the server itself, and ends no server. Runs the
/// compiled server.
void main() {
  /// How [device]'s look at New project's folders ends: the error it's told, or
  /// null once it's told them.
  Future<Object?> look(Client device) => failureOf(device.projects.folders);

  /// What a device is told of a read that couldn't be made now.
  final isAway = isA<AgentException>().having(
    (it) => it.kind,
    'kind',
    AgentErrorKind.unavailable,
  );

  group(
    'Given a server whose New project\'s folders are one read that all who ask for them share, with your PC and a phone on your Wi-Fi,',
    () {
      late StartedServer server;
      late Client pc;
      late Client phone;

      setUp(() async {
        server = await startWithWifi(
          entrypoint: 'test/fixtures/with_a_shared_read.dart',
        );
        await until(
          File('${server.folder}/shared').existsSync,
          what: 'the read to be shared',
        );
        pc = _onPc(server, await server.appToken);
        phone = await _phoneOn(server);
      });

      test(
        'when your PC asks for them, then your phone and the server itself join that read, and it fails, '
        'then each is told that it did, and the server goes on.',
        () async {
          final onPc = look(pc);
          await _waitFor(1, server);
          final onPhone = look(phone);
          await _waitFor(2, server);
          await _tell(server, 'asks');
          await _waitFor(3, server);
          await _tell(server, 'fails');

          expect(
            [
              await untilDone(onPc, 'your PC to be told'),
              await untilDone(onPhone, 'your phone to be told'),
              await _toldItself(server),
              await pc.ruddr.identify(),
            ],
            [isAway, isAway, 'unavailable', 'ruddr'],
          );
        },
      );

      test(
        'when your phone asks for them, then the server itself and your PC join that read, and it fails, '
        'then each is told that it did, and the server goes on.',
        () async {
          final onPhone = look(phone);
          await _waitFor(1, server);
          await _tell(server, 'asks');
          await _waitFor(2, server);
          final onPc = look(pc);
          await _waitFor(3, server);
          await _tell(server, 'fails');

          expect(
            [
              await untilDone(onPhone, 'your phone to be told'),
              await _toldItself(server),
              await untilDone(onPc, 'your PC to be told'),
              await pc.ruddr.identify(),
            ],
            [isAway, 'unavailable', isAway, 'ruddr'],
          );
        },
      );

      test(
        'when the server itself asks for them, then your PC and your phone join that read, and it fails, '
        'then each is told that it did, and the server goes on.',
        () async {
          await _tell(server, 'asks');
          await _waitFor(1, server);
          final onPc = look(pc);
          await _waitFor(2, server);
          final onPhone = look(phone);
          await _waitFor(3, server);
          await _tell(server, 'fails');

          expect(
            [
              await _toldItself(server),
              await untilDone(onPc, 'your PC to be told'),
              await untilDone(onPhone, 'your phone to be told'),
              await pc.ruddr.identify(),
            ],
            ['unavailable', isAway, isAway, 'ruddr'],
          );
        },
      );

      test(
        'when the server itself asks for them, your PC and your phone join that read, and the server is stopped, which fails it, '
        'then each device is told, and the server ends well, its stop whole.',
        () async {
          await _tell(server, 'asks');
          await _waitFor(1, server);
          final onPc = look(pc);
          await _waitFor(2, server);
          final onPhone = look(phone);
          await _waitFor(3, server);
          await server.stopProcess();

          expect(
            [
              await untilDone(onPc, 'your PC to be told'),
              await untilDone(onPhone, 'your phone to be told'),
              await server.ended,
              server.output,
            ],
            [
              isAway,
              isAway,
              0,
              allOf(
                contains('SERVERPOD shutdown completed'),
                isNot(contains('Unhandled exception')),
              ),
            ],
          );
        },
      );
    },
  );

  test(
    'Given another program on the port the server is to serve on, '
    'when the server starts, '
    'then it says that its servers couldn\'t start, and ends as one that failed.',
    () async {
      final other = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(other.close);

      final (:exit, :output) = await _startedOn(other.port);

      expect(
        [exit, output],
        [1, contains('Failed to start the Serverpod servers')],
      );
    },
  );

  test(
    'Given another program on the port of Serverpod\'s Insights, which the server is to serve too, and its own port free, '
    'when the server starts, '
    'then it says that its servers couldn\'t start, and ends as one that failed.',
    () async {
      final other = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(other.close);

      final (:exit, :output) = await _startedOn(
        0,
        extraConfiguration:
            'insightsServer:\n'
            '  port: ${other.port}\n'
            '  publicHost: localhost\n'
            '  publicPort: ${other.port}\n'
            '  publicScheme: http\n',
      );

      expect(
        [exit, output],
        [1, contains('Failed to start the Serverpod servers')],
      );
    },
  );
}

/// Your PC's app on [server], paired with [token].
Client _onPc(StartedServer server, String token) {
  final client = Client('http://127.0.0.1:${server.port}/')
    ..authKeyProvider = PairedKey(token);
  addTearDown(client.close);
  return client;
}

/// A phone that paired with [server] on your Wi-Fi.
Future<Client> _phoneOn(StartedServer server) async {
  final qr = await shownQr(server, await server.appToken);
  final token = (await onWifi(
    server,
    qr.key!,
    null,
    (client) => client.pairing.claimWithKeys(DevicePlatform.android, qr.code),
  )).token;
  final phone = await wifiClient(server.wifiPort!, qr.key!, token: token);
  addTearDown(phone.close);
  return phone;
}

/// Done once [waiting] of those who ask [server] for the shared read wait for it.
Future<void> _waitFor(int waiting, StartedServer server) {
  final joined = File('${server.folder}/joined');
  return until(
    () => joined.existsSync() && joined.readAsStringSync() == '$waiting',
    what: '$waiting to wait for the read',
  );
}

/// Has [server] do what the file [name] in its folder says
/// (with_a_shared_read.dart).
Future<void> _tell(StartedServer server, String name) =>
    File('${server.folder}/$name').create();

/// The kind of error that [server] itself was told, once it is.
Future<String> _toldItself(StartedServer server) async {
  final told = File('${server.folder}/told');
  await until(told.existsSync, what: 'the server itself to be told');
  return told.readAsStringSync();
}

/// How the server ends that's to serve on [port], 0 for a free one, with
/// [extraConfiguration] in its settings, and all it printed (mechanics only).
Future<({int exit, String output})> _startedOn(
  int port, {
  String extraConfiguration = '',
}) async {
  final package = Directory.current.path;
  final directory = await Directory.systemTemp.createTemp('ruddr_server.');
  addTearDown(() => directory.delete(recursive: true));
  await Directory('${directory.path}/config').create();
  final configuration = await File(
    '$package/config/development.yaml',
  ).readAsString();
  await File(
    '${directory.path}/config/development.yaml',
  ).writeAsString('$configuration\n$extraConfiguration');
  await Link('${directory.path}/migrations').create('$package/migrations');
  final ran = await Process.run(
    await compiledServer(),
    ['--mode', 'development', '--apply-migrations'],
    workingDirectory: directory.path,
    environment: {
      ...serverEnvironment(directory.path),
      'SERVERPOD_API_SERVER_PORT': '$port',
    },
    includeParentEnvironment: false,
  );
  return (exit: ran.exitCode, output: '${ran.stdout}${ran.stderr}');
}
