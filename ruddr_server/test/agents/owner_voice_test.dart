import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/agents/owner_voice.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

/// A process of its own, with only [environment], holding a connection to
/// [port] on loopback: bash's `/dev/tcp`, waiting on it. Returns the end the
/// listener [server] accepted; the process stops after the test.
Future<Socket> heldBy(ServerSocket server, Map<String, String> environment) {
  final accepted = server.first;
  unawaited(() async {
    final process = await Process.start(
      '/bin/bash',
      [
        '-c',
        'exec 3<>/dev/tcp/127.0.0.1/${server.port}; read -r -t 30 -u 3 _',
      ],
      environment: environment,
      includeParentEnvironment: false,
    );
    addTearDown(() {
      process.kill();
      return process.exitCode;
    });
  }());
  return accepted.timeout(hangAfter);
}

/// Only the app speaks for the owner (SPEC §20, Only the app speaks for
/// you): a call's peer on this machine is an agent's process when the
/// process holding the connection's other end carries `RUDDR_AGENT`, found
/// as `ss -p` finds it, in the real `/proc`.
void main() {
  late ServerSocket server;

  setUp(() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
  });

  test(
    'Given a process carrying RUDDR_AGENT=1 connected to the server on loopback, '
    'when its connection\'s peer is read, '
    'then it is an agent\'s.',
    () async {
      final accepted = await heldBy(server, {'RUDDR_AGENT': '1'});
      addTearDown(accepted.destroy);

      final agent = await OwnerVoice().fromAgent(
        remote: Uint8List.fromList([127, 0, 0, 1]),
        remotePort: accepted.remotePort,
        localPort: server.port,
      );

      expect(agent, isTrue);
    },
  );

  test(
    'Given a process carrying COMMAND_AGENT=1, as one started before the rename, connected on loopback, '
    'when its connection\'s peer is read, '
    'then it is an agent\'s.',
    () async {
      final accepted = await heldBy(server, {'COMMAND_AGENT': '1'});
      addTearDown(accepted.destroy);

      final agent = await OwnerVoice().fromAgent(
        remote: Uint8List.fromList([127, 0, 0, 1]),
        remotePort: accepted.remotePort,
        localPort: server.port,
      );

      expect(agent, isTrue);
    },
  );

  test(
    'Given a process with no agent\'s marker, as the app\'s, connected on loopback, '
    'when its connection\'s peer is read, '
    'then it is not an agent\'s.',
    () async {
      final accepted = await heldBy(server, {'HOME': '/nonexistent'});
      addTearDown(accepted.destroy);

      final agent = await OwnerVoice().fromAgent(
        remote: Uint8List.fromList([127, 0, 0, 1]),
        remotePort: accepted.remotePort,
        localPort: server.port,
      );

      expect(agent, isFalse);
    },
  );

  test(
    'Given a process carrying RUDDR_AGENT=1 connected on loopback, '
    'when a peer at a port no socket of it holds is read, '
    'then the peer is not found, and taken as the app\'s.',
    () async {
      final accepted = await heldBy(server, {'RUDDR_AGENT': '1'});
      addTearDown(accepted.destroy);

      final agent = await OwnerVoice().fromAgent(
        remote: Uint8List.fromList([127, 0, 0, 1]),
        remotePort: accepted.remotePort == 1 ? 2 : 1,
        localPort: server.port,
      );

      expect(agent, isFalse);
    },
  );

  test(
    'Given a process carrying RUDDR_AGENT=1 connected on loopback, '
    'when its peer is read as come from the tailnet, at 100.64.0.5, '
    'then it is not an agent\'s: a peer off this machine is the app\'s.',
    () async {
      final accepted = await heldBy(server, {'RUDDR_AGENT': '1'});
      addTearDown(accepted.destroy);

      final agent = await OwnerVoice().fromAgent(
        remote: Uint8List.fromList([100, 64, 0, 5]),
        remotePort: accepted.remotePort,
        localPort: server.port,
      );

      expect(agent, isFalse);
    },
  );

  test(
    'Given a process carrying RUDDR_AGENT=1 connected on loopback, '
    'when its peer is read in a process table that holds no socket of it, '
    'then it is not found, and taken as the app\'s.',
    () async {
      final accepted = await heldBy(server, {'RUDDR_AGENT': '1'});
      addTearDown(accepted.destroy);
      final empty = await Directory.systemTemp.createTemp('proc.');
      addTearDown(() => empty.delete(recursive: true));

      final agent = await OwnerVoice(proc: empty.path).fromAgent(
        remote: Uint8List.fromList([127, 0, 0, 1]),
        remotePort: accepted.remotePort,
        localPort: server.port,
      );

      expect(agent, isFalse);
    },
  );

  group(
    'Given a made-up process table run by user 1000, its sockets\' table shaped as this machine\'s with Windows\' app connected,',
    () {
      late Directory proc;

      /// The table's one connection, from 127.0.0.1:46970 to 127.0.0.1:8740,
      /// its client end owned by [user], socket 181402892, and the server's
      /// end, socket 181398222.
      Future<void> connectionOwnedBy(String user) =>
          File('${proc.path}/net/tcp').writeAsString(
            '  sl  local_address rem_address   st tx_queue rx_queue tr '
            'tm->when retrnsmt   uid  timeout inode\n'
            '   0: 0100007F:B77A 0100007F:2224 01 00000000:00000000 '
            '00:00000000 00000000 $user 0 181402892 1 0000000000000000 20 4 '
            '30 10 -1\n'
            '   1: 0100007F:2224 0100007F:B77A 01 00000000:00000000 '
            '00:00000000 00000000 1000 0 181398222 1 0000000000000000 20 4 '
            '30 10 -1\n',
          );

      setUp(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        await Directory('${proc.path}/net').create();
        await Directory('${proc.path}/self').create();
        await File(
          '${proc.path}/self/status',
        ).writeAsString('Name:\tdart\nUid:\t1000\t1000\t1000\t1000\n');
      });

      test(
        'when the client end is root\'s, as Windows\' forwarding\'s, '
        'then no socket is taken to look for its process.',
        () async {
          await connectionOwnedBy('0');

          expect(socketsOf(proc.path, port: 46970, serverPort: 8740), isEmpty);
        },
      );

      test(
        'when the client end is user 1000\'s, '
        'then its socket alone is taken to look for its process.',
        () async {
          await connectionOwnedBy('1000');

          expect(socketsOf(proc.path, port: 46970, serverPort: 8740), {
            'socket:[181402892]',
          });
        },
      );
    },
  );
}
