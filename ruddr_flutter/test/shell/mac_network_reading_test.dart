@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

/// A Mac's own reading of its network, through libSystem (S573), beside what
/// macOS's own commands tell of it: run on a Mac alone.
void main() {
  test(
    'Given this Mac on its network, '
    'when its addresses are read, '
    'then they are ifconfig\'s IPv4 addresses, routed through the interface route gives for the internet.',
    () {
      final read = MacNetwork().read();

      final told = RegExp(r'^\s+inet (\S+) ', multiLine: true)
          .allMatches('${Process.runSync('/sbin/ifconfig', []).stdout}')
          .map((match) => match[1]!);
      final route = Process.runSync('/sbin/route', ['-n', 'get', 'default']);
      final name = RegExp(
        r'interface: (\S+)',
      ).firstMatch('${route.stdout}')![1];
      final routed = Process.runSync('/sbin/ifconfig', ['$name']);
      final onRoute = read.addresses
          .where((each) => each.interface == read.routed)
          .map((each) => each.address);
      expect(read.addresses.map((each) => each.address), told);
      expect(onRoute, isNotEmpty);
      expect([
        for (final address in onRoute) '${routed.stdout}'.contains(address),
      ], everyElement(isTrue));
    },
  );
}
