import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

/// The ways into a Mac a phone's QR carries (S573; phone.md, *On your own
/// Wi-Fi*): its Wi-Fi's or its Ethernet's address, then its tailnet's, from
/// the addresses macOS tells, never another `utun`'s, a bridge's or
/// `awdl0`'s.
void main() {
  test(
    'Given a Mac on its Wi-Fi, en0 at 192.168.1.23, which it calls the internet from, and on its tailnet, utun4 at 100.101.102.103, '
    'and with a work VPN\'s utun3 at 10.8.0.2, a bridge of virtual machines at 192.168.64.1 and awdl0 at 169.254.7.7, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address, then the tailnet\'s.',
    () {
      final ways = waysIn(
        macAddresses([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
          (address: '169.254.7.7', name: 'awdl0', interface: 13),
          (address: '192.168.64.1', name: 'bridge100', interface: 20),
          (address: '10.8.0.2', name: 'utun3', interface: 21),
          (address: '100.101.102.103', name: 'utun4', interface: 22),
          (address: '192.168.1.23', name: 'en0', interface: 11),
        ], from: '192.168.1.23'),
      );

      expect(ways, ['192.168.1.23', '100.101.102.103']);
    },
  );

  test(
    'Given a Mac on its Wi-Fi, en0 at 192.168.1.23, on a work VPN\'s utun3 at 100.96.0.23 and on its tailnet, utun4 at 100.101.102.103, with a bridge of virtual machines at 100.97.0.1, all three in Tailscale\'s range, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address, then both tunnels\', which the phone tries each, and never the bridge\'s.',
    () {
      final ways = waysIn(
        macAddresses([
          (address: '100.97.0.1', name: 'bridge100', interface: 20),
          (address: '100.96.0.23', name: 'utun3', interface: 21),
          (address: '100.101.102.103', name: 'utun4', interface: 22),
          (address: '192.168.1.23', name: 'en0', interface: 11),
        ], from: '192.168.1.23'),
      );

      expect(ways, ['192.168.1.23', '100.96.0.23', '100.101.102.103']);
    },
  );

  test(
    'Given a Mac on its Wi-Fi, en0 at 192.168.1.23, and on its Ethernet, en7 at 192.168.1.40, which it calls the internet from, '
    'when its ways in are read, '
    'then its way in is the Ethernet\'s address.',
    () {
      final ways = waysIn(
        macAddresses([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
          (address: '192.168.1.23', name: 'en0', interface: 11),
          (address: '192.168.1.40', name: 'en7', interface: 15),
        ], from: '192.168.1.40'),
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a Mac on its Wi-Fi, en0 at 192.168.1.23, that calls the internet from a VPN, utun3 at 10.8.0.2, with an adapter\'s en5 at 169.254.3.4, on no network, '
    'when its ways in are read, '
    'then its way in is the Wi-Fi\'s address, which a phone on that Wi-Fi reaches still.',
    () {
      final ways = waysIn(
        macAddresses([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
          (address: '169.254.3.4', name: 'en5', interface: 9),
          (address: '10.8.0.2', name: 'utun3', interface: 21),
          (address: '192.168.1.23', name: 'en0', interface: 11),
        ], from: '10.8.0.2'),
      );

      expect(ways, ['192.168.1.23']);
    },
  );

  test(
    'Given a Mac on no Wi-Fi and no Ethernet, its tailnet\'s utun4 at 100.101.102.103 and a VPN\'s utun3 at 10.8.0.2 up, '
    'when its ways in are read, '
    'then its one way in is the tailnet\'s address.',
    () {
      final ways = waysIn(
        macAddresses([
          (address: '127.0.0.1', name: 'lo0', interface: 1),
          (address: '10.8.0.2', name: 'utun3', interface: 21),
          (address: '100.101.102.103', name: 'utun4', interface: 22),
        ], from: '10.8.0.2'),
      );

      expect(ways, ['100.101.102.103']);
    },
  );
}
