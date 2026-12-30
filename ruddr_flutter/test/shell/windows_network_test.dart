import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

import '../support/pair_phone.dart'
    show
        ethernetCard,
        loopback,
        switchOverEthernet,
        tunnelAdapter,
        virtualEthernet,
        wifiCard;

/// The ways into a Windows PC a phone's QR carries (A634; phone.md, *On your own
/// Wi-Fi*): its Wi-Fi's or its Ethernet's address, whatever a VPN routes, then
/// its tailnet's, from the addresses Windows tells and what it tells of each
/// one's interface, never a virtual adapter's.
void main() {
  /// The ways in of a PC with [addresses], by their interfaces, which Windows
  /// [tells] of so, and routes through [routed].
  List<String> waysOf(
    Map<int, String> addresses, {
    required Map<int, WindowsInterface> tells,
    required int? routed,
  }) => waysIn(
    windowsAddresses(
      [
        for (final MapEntry(key: interface, value: address)
            in addresses.entries)
          (address: address, interface: interface),
      ],
      routed: routed,
      interfaces: tells,
    ),
  );

  test(
    'Given a PC on its Wi-Fi at 192.168.1.23, a work\'s VPN at 10.8.0.2 taking every route, '
    'when its ways in are read, '
    'then its one way in is the Wi-Fi\'s address.',
    () {
      final ways = waysOf(
        {1: '127.0.0.1', 30: '10.8.0.2', 12: '192.168.1.23'},
        tells: {1: loopback, 30: tunnelAdapter, 12: wifiCard},
        routed: 30,
      );

      expect(ways, ['192.168.1.23']);
    },
  );

  test(
    'Given a PC on its Wi-Fi at 192.168.1.23, a work\'s VPN at 10.8.0.2 whose adapter is an Ethernet to Windows taking every route, '
    'when its ways in are read, '
    'then its one way in is the Wi-Fi\'s address.',
    () {
      final ways = waysOf(
        {30: '10.8.0.2', 12: '192.168.1.23'},
        tells: {30: virtualEthernet, 12: wifiCard},
        routed: 30,
      );

      expect(ways, ['192.168.1.23']);
    },
  );

  test(
    'Given a PC on its Ethernet at 192.168.1.40, which it routes through, with WSL\'s vEthernet at 172.29.160.1, '
    'when its ways in are read, '
    'then its one way in is the Ethernet\'s address.',
    () {
      final ways = waysOf(
        {41: '172.29.160.1', 5: '192.168.1.40'},
        tells: {41: virtualEthernet, 5: ethernetCard},
        routed: 5,
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a PC on its Wi-Fi at 192.168.1.23, on its tailnet at 100.101.102.103 and on a work\'s VPN at 100.96.0.23, with a vEthernet at 100.97.0.1, all three in Tailscale\'s range, '
    'when its ways in are read, '
    'then they are the Wi-Fi\'s address, then both tunnels\', which the phone tries each, and never the vEthernet\'s.',
    () {
      final ways = waysOf(
        {
          41: '100.97.0.1',
          30: '100.96.0.23',
          9: '100.101.102.103',
          12: '192.168.1.23',
        },
        tells: {
          41: virtualEthernet,
          30: tunnelAdapter,
          9: tunnelAdapter,
          12: wifiCard,
        },
        routed: 12,
      );

      expect(ways, ['192.168.1.23', '100.96.0.23', '100.101.102.103']);
    },
  );

  test(
    'Given a PC on its Wi-Fi at 192.168.1.23 and on its Ethernet at 192.168.1.40, which it routes through, '
    'when its ways in are read, '
    'then its one way in is the Ethernet\'s address.',
    () {
      final ways = waysOf(
        {12: '192.168.1.23', 5: '192.168.1.40'},
        tells: {12: wifiCard, 5: ethernetCard},
        routed: 5,
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a PC whose Ethernet card Hyper-V\'s external switch shares, the network\'s address, 192.168.1.40, on the switch\'s vEthernet, which it routes through, and the card on none, '
    'when its ways in are read, '
    'then its one way in is that address.',
    () {
      final ways = waysOf(
        {41: '172.29.160.1', 44: '192.168.1.40'},
        tells: {41: virtualEthernet, 44: switchOverEthernet, 5: ethernetCard},
        routed: 44,
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a PC whose Ethernet card Hyper-V\'s external switch shares, the network\'s address, 192.168.1.40, on the switch\'s vEthernet, and a VPN at 10.8.0.2 whose adapter is an Ethernet to Windows taking every route, '
    'when its ways in are read, '
    'then its one way in is the network\'s address.',
    () {
      final ways = waysOf(
        {30: '10.8.0.2', 44: '192.168.1.40'},
        tells: {30: virtualEthernet, 44: switchOverEthernet, 5: ethernetCard},
        routed: 30,
      );

      expect(ways, ['192.168.1.40']);
    },
  );

  test(
    'Given a PC on no network of its own, its Wi-Fi\'s card at 169.254.3.4, and a VPN at 10.8.0.2 whose adapter is an Ethernet to Windows taking every route, '
    'when its ways in are read, '
    'then it has none.',
    () {
      final ways = waysOf(
        {12: '169.254.3.4', 30: '10.8.0.2'},
        tells: {12: wifiCard, 30: virtualEthernet},
        routed: 30,
      );

      expect(ways, isEmpty);
    },
  );

  test(
    'Given a PC on no network of its own, its Wi-Fi\'s card at 169.254.3.4, a VPN at 10.8.0.2 taking every route and WSL\'s vEthernet at 172.29.160.1, '
    'when its ways in are read, '
    'then it has none.',
    () {
      final ways = waysOf(
        {1: '127.0.0.1', 12: '169.254.3.4', 30: '10.8.0.2', 41: '172.29.160.1'},
        tells: {
          1: loopback,
          12: wifiCard,
          30: tunnelAdapter,
          41: virtualEthernet,
        },
        routed: 30,
      );

      expect(ways, isEmpty);
    },
  );
}
