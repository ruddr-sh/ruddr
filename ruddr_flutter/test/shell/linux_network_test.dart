import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

/// The ways into a Linux PC a phone's QR carries (S573; phone.md, *On your
/// own Wi-Fi*): its Wi-Fi's or its Ethernet's address, then its tailnet's,
/// from the addresses Linux tells and what it says each interface stands on,
/// never Docker's, a virtual machine's bridge's or another VPN's.
void main() {
  test(
    'Given a Linux PC on its Wi-Fi, wlp2s0 at 192.168.1.23, which it calls the internet from, and on its tailnet, tailscale0 at 100.101.102.103, '
    'and with a work VPN\'s tun0 at 10.8.0.2, Docker\'s docker0 at 172.17.0.1 and virtual machines\' virbr0 at 192.168.122.1, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address, then the tailnet\'s.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '127.0.0.1', name: 'lo', interface: 1),
            (address: '172.17.0.1', name: 'docker0', interface: 4),
            (address: '192.168.122.1', name: 'virbr0', interface: 5),
            (address: '10.8.0.2', name: 'tun0', interface: 6),
            (address: '100.101.102.103', name: 'tailscale0', interface: 7),
            (address: '192.168.1.23', name: 'wlp2s0', interface: 3),
          ],
          from: '192.168.1.23',
          standsOnHardware: {'wlp2s0', 'enp3s0'}.contains,
          isTunnel: {'tailscale0', 'tun0'}.contains,
        ),
      );

      expect(ways, ['192.168.1.23', '100.101.102.103']);
    },
  );

  test(
    'Given a Linux PC on its Wi-Fi, wlp2s0 at 192.168.1.23, and on its tailnet, tailscale0 at 100.101.102.103, with Docker\'s docker0 at 100.96.0.1 and a bridge of virtual machines at 100.97.0.1, both in Tailscale\'s range, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address and the tailnet\'s alone.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '192.168.1.23', name: 'wlp2s0', interface: 3),
            (address: '100.96.0.1', name: 'docker0', interface: 4),
            (address: '100.97.0.1', name: 'virbr0', interface: 5),
            (address: '100.101.102.103', name: 'tailscale0', interface: 7),
          ],
          from: '192.168.1.23',
          standsOnHardware: {'wlp2s0'}.contains,
          isTunnel: {'tailscale0', 'tun0'}.contains,
        ),
      );

      expect(ways, ['192.168.1.23', '100.101.102.103']);
    },
  );

  test(
    'Given a Linux PC on its Wi-Fi, wlp2s0 at 192.168.1.23, on its tailnet, tailscale0 at 100.101.102.103, and with a tunnel of OpenVPN\'s you named tun-home, at 100.96.0.23, and one of WireGuard\'s you named office, at 100.97.0.23, both in Tailscale\'s range, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address, then each tunnel\'s.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '192.168.1.23', name: 'wlp2s0', interface: 3),
            (address: '100.96.0.23', name: 'tun-home', interface: 4),
            (address: '100.97.0.23', name: 'office', interface: 5),
            (address: '100.101.102.103', name: 'tailscale0', interface: 7),
          ],
          from: '192.168.1.23',
          standsOnHardware: {'wlp2s0'}.contains,
          isTunnel: {'tun-home', 'office', 'tailscale0'}.contains,
        ),
      );

      expect(ways, [
        '192.168.1.23',
        '100.96.0.23',
        '100.97.0.23',
        '100.101.102.103',
      ]);
    },
  );

  test(
    'Given a Linux PC on its Wi-Fi, wlp2s0 at 192.168.1.23, and on its Ethernet, enp3s0 at 192.168.1.40, which it calls the internet from, '
    'when its ways in are read, '
    'then its way in is the Ethernet\'s address.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '127.0.0.1', name: 'lo', interface: 1),
            (address: '192.168.1.23', name: 'wlp2s0', interface: 2),
            (address: '192.168.1.40', name: 'enp3s0', interface: 3),
          ],
          from: '192.168.1.40',
          standsOnHardware: {'wlp2s0', 'enp3s0'}.contains,
          isTunnel: {'tailscale0', 'tun0'}.contains,
        ),
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a Linux PC on its Wi-Fi, wlp2s0 at 192.168.1.23, that calls the internet from a VPN, tun0 at 10.8.0.2, and with Docker\'s docker0 at 172.17.0.1, '
    'when its ways in are read, '
    'then its way in is the Wi-Fi\'s address, which a phone on that Wi-Fi reaches still.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '127.0.0.1', name: 'lo', interface: 1),
            (address: '172.17.0.1', name: 'docker0', interface: 2),
            (address: '192.168.1.23', name: 'wlp2s0', interface: 3),
            (address: '10.8.0.2', name: 'tun0', interface: 6),
          ],
          from: '10.8.0.2',
          standsOnHardware: {'wlp2s0'}.contains,
          isTunnel: {'tailscale0', 'tun0'}.contains,
        ),
      );

      expect(ways, ['192.168.1.23']);
    },
  );

  test(
    'Given a Linux PC on no Wi-Fi and no Ethernet, with its tailnet\'s tailscale0 at 100.101.102.103 and Docker\'s docker0 at 172.17.0.1, '
    'when its ways in are read, '
    'then its one way in is the tailnet\'s address.',
    () {
      final ways = waysIn(
        linuxAddresses(
          [
            (address: '127.0.0.1', name: 'lo', interface: 1),
            (address: '172.17.0.1', name: 'docker0', interface: 4),
            (address: '100.101.102.103', name: 'tailscale0', interface: 7),
          ],
          from: null,
          standsOnHardware: {'wlp2s0', 'enp3s0'}.contains,
          isTunnel: {'tailscale0', 'tun0'}.contains,
        ),
      );

      expect(ways, ['100.101.102.103']);
    },
  );

  group(
    'Given a Linux PC whose kernel tells of its Ethernet enp3s0 and its Wi-Fi wlp2s0, each a device, '
    'and of the bridge br0 its Ethernet is part of, '
    'and of Docker\'s docker0 over a container\'s veth1a2b, '
    'and of tailscale0, over nothing,',
    () {
      late Directory interfaces;

      setUpAll(() {
        interfaces = Directory.systemTemp.createTempSync('class-net-');
        addTearDown(() => interfaces.deleteSync(recursive: true));
        for (final folder in [
          'enp3s0/device',
          'wlp2s0/device',
          'br0/lower_enp3s0',
          'docker0/lower_veth1a2b',
          'veth1a2b',
          'tailscale0',
        ]) {
          Directory('${interfaces.path}/$folder').createSync(recursive: true);
        }
      });

      test('when each is asked whether it stands on the PC\'s hardware, '
          'then the Ethernet, the Wi-Fi and the bridge do, alone.', () {
        final stand = {
          for (final name in [
            'enp3s0',
            'wlp2s0',
            'br0',
            'docker0',
            'veth1a2b',
            'tailscale0',
          ])
            name: standsOnHardware(name, root: interfaces.path),
        };

        expect(stand, {
          'enp3s0': true,
          'wlp2s0': true,
          'br0': true,
          'docker0': false,
          'veth1a2b': false,
          'tailscale0': false,
        });
      });
    },
  );

  group(
    'Given a Linux PC whose kernel tells of tailscale0, of tun-home, a tunnel of OpenVPN\'s, and of office, one of WireGuard\'s, each with no link of its own, '
    'and of its Ethernet enp3s0, Docker\'s docker0 and a virtual machine\'s tap0 as Ethernets, and of lo as a loopback,',
    () {
      late Directory interfaces;

      setUpAll(() {
        interfaces = Directory.systemTemp.createTempSync('class-net-');
        addTearDown(() => interfaces.deleteSync(recursive: true));
        // As the kernel writes each one's type (if_arp.h).
        for (final (name, type) in [
          ('tailscale0', '65534'),
          ('tun-home', '65534'),
          ('office', '65534'),
          ('enp3s0', '1'),
          ('docker0', '1'),
          ('tap0', '1'),
          ('lo', '772'),
        ]) {
          File('${interfaces.path}/$name/type')
            ..createSync(recursive: true)
            ..writeAsStringSync('$type\n');
        }
      });

      test(
        'when each is asked whether it\'s a tunnel, and one it doesn\'t tell of, '
        'then the three tunnels are, alone.',
        () {
          final tunnels = {
            for (final name in [
              'tailscale0',
              'tun-home',
              'office',
              'enp3s0',
              'docker0',
              'tap0',
              'lo',
              'gone0',
            ])
              name: isTunnel(name, root: interfaces.path),
          };

          expect(tunnels, {
            'tailscale0': true,
            'tun-home': true,
            'office': true,
            'enp3s0': false,
            'docker0': false,
            'tap0': false,
            'lo': false,
            'gone0': false,
          });
        },
      );
    },
  );
}
