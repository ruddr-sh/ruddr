import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/loopback.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

/// Where the server answers your network itself (S573; SPEC §15), it takes
/// connections from private networks alone, such as your Wi-Fi and your
/// tailnet, and closes one from the Internet before it's shown anything.
void main() {
  test(
    'Given the first and the last IPv4 address of each private network\'s range, and the one before and after each, '
    'when each is asked whether it\'s on a private network, '
    'then those of loopback, 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16 and 100.64.0.0/10 are, alone.',
    () {
      const addresses = [
        ...['126.255.255.255', '127.0.0.0', '127.255.255.255', '128.0.0.0'],
        ...['9.255.255.255', '10.0.0.0', '10.255.255.255', '11.0.0.0'],
        ...['172.15.255.255', '172.16.0.0', '172.31.255.255', '172.32.0.0'],
        ...['192.167.255.255', '192.168.0.0', '192.168.255.255', '192.169.0.0'],
        ...['169.253.255.255', '169.254.0.0', '169.254.255.255', '169.255.0.0'],
        ...['100.63.255.255', '100.64.0.0', '100.127.255.255', '100.128.0.0'],
      ];

      final private = [
        for (final address in addresses)
          if (onPrivateNetwork(InternetAddress(address))) address,
      ];

      expect(private, [
        ...['127.0.0.0', '127.255.255.255'],
        ...['10.0.0.0', '10.255.255.255'],
        ...['172.16.0.0', '172.31.255.255'],
        ...['192.168.0.0', '192.168.255.255'],
        ...['169.254.0.0', '169.254.255.255'],
        ...['100.64.0.0', '100.127.255.255'],
      ]);
    },
  );

  test(
    'Given IPv6\'s loopback, an address of its link-local and one of the Internet\'s, '
    'when each is asked whether it\'s on a private network, '
    'then its loopback is, alone.',
    () {
      final private = [
        for (final address in ['::1', 'fe80::1', '2001:db8::1'])
          if (onPrivateNetwork(InternetAddress(address))) address,
      ];

      expect(private, ['::1']);
    },
  );

  // Linux's own network namespace gives the server an address of the
  // Internet's and none of this machine's (S399's "here").
  group(
    'Given a server listening as on your network, on a machine whose addresses are 203.0.113.7, on the Internet, and 192.168.1.23,',
    () {
      late String folder;

      setUpAll(() async {
        folder = (await Directory.systemTemp.createTemp('private.')).path;
        addTearDown(() => Directory(folder).delete(recursive: true));
      });

      group('when a client connects to it from each,', () {
        late Map<String, dynamic> calls;

        setUpAll(() async {
          final run = await untilDone(
            Process.run('unshare', [
              '--map-root-user',
              '--net',
              'sh',
              '-c',
              'ip link set lo up && '
                  'ip address add 203.0.113.7/32 dev lo && '
                  'ip address add 192.168.1.23/32 dev lo && '
                  r'exec "$@"',
              'sh',
              Platform.resolvedExecutable,
              'test/fixtures/on_the_internet.dart',
              folder,
            ]),
            'the server and its two calls',
          );
          if (run.exitCode != 0) throw StateError('${run.stderr}');
          calls = jsonDecode(run.stdout as String) as Map<String, dynamic>;
        });

        test(
          'then the one from the Internet is closed, shown no certificate and answered nothing.',
          () {
            expect(calls['203.0.113.7'], {
              'certificate': false,
              'answer': null,
            });
          },
        );

        test('then the one from the private network is answered.', () {
          expect(calls['192.168.1.23'], {
            'certificate': true,
            'answer': 'answered',
          });
        });
      });
    },
    tags: 'here',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
