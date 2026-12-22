@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

/// A Linux PC's own reading of its network, through its C library (S573),
/// beside what the kernel's own files and Dart tell of it: run on Linux
/// alone.
void main() {
  test(
    'Given this Linux PC on its network, '
    'when its addresses are read, '
    'then they are its IPv4 addresses, routed through the interface the kernel\'s default route names.',
    () async {
      final read = LinuxNetwork().read();

      final told = await NetworkInterface.list(
        includeLoopback: true,
        includeLinkLocal: true,
        type: InternetAddressType.IPv4,
      );
      // Each line an interface, then the network it routes to, 0 for the
      // default's.
      final routed = File('/proc/net/route')
          .readAsLinesSync()
          .map((line) => line.split('\t'))
          .firstWhere((route) => route[1] == '00000000')[0];
      expect(
        [
          read.routed,
          {for (final each in read.addresses) (each.interface, each.address)},
        ],
        [
          told.singleWhere((interface) => interface.name == routed).index,
          {
            for (final interface in told)
              for (final address in interface.addresses)
                (interface.index, address.address),
          },
        ],
      );
    },
  );
}
