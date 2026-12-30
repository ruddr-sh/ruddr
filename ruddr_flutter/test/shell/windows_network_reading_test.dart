@TestOn('windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

/// Windows' own reading of its network, through iphlpapi (A308, A634), beside
/// what PowerShell tells of its own cards: run on Windows alone, never on the
/// owner's.
void main() {
  test(
    'Given this PC on its network, '
    'when its addresses are read, '
    'then it routes through one of the cards Windows calls physical, by an address of that card\'s.',
    () {
      final read = WindowsNetwork().read();

      final cards = Process.runSync('powershell.exe', [
        '-NoProfile',
        '-Command',
        'Get-NetAdapter -Physical | Get-NetIPAddress -AddressFamily IPv4 '
            r"| ForEach-Object { $_.InterfaceIndex, $_.IPAddress -join ' ' }",
      ]);
      final told = '${cards.stdout}'.trim().split(RegExp(r'\r?\n'));
      final onRoute = read.addresses
          .where((each) => each.interface == read.routed)
          .map((each) => '${each.interface} ${each.address}');
      expect(onRoute, isNotEmpty, reason: '${cards.stdout}${cards.stderr}');
      expect(told, containsAll(onRoute));
    },
  );
}
