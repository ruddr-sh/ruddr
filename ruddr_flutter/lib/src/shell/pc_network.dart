import 'dart:ffi';
import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'out_of_reach.dart' show onTailscale;

/// One of this PC's IPv4 addresses, as `192.168.1.23`, on the interface
/// whose index is [interface].
typedef PcAddress = ({String address, int interface});

/// This PC's IPv4 addresses as Windows tells them, and the index of the
/// interface it routes through, [routed]: none when it routes nowhere.
typedef PcAddresses = ({int? routed, List<PcAddress> addresses});

/// How this PC reads its addresses (phone.md, *On your own Wi-Fi*; A308):
/// the Windows app reads its own, since WSL can't see them; a test gives
/// its own.
abstract interface class PcNetwork {
  PcAddresses read();
}

/// This PC's network, which `main` sets on Windows alone, where the app
/// forwards a phone's connection on the Wi-Fi to the server (A310): with
/// none, Pair a phone isn't in the R's menu (the coordinator on A308, 3).
final pcNetworkProvider = Provider<PcNetwork?>((ref) => null);

/// The ways into this PC a phone's QR carries, in the order the phone
/// tries them (phone.md, *On your own Wi-Fi*; the coordinator on A308, 2):
/// the IPv4 address of the interface Windows routes through, its Wi-Fi's
/// or its Ethernet's and never a virtual adapter's such as vEthernet,
/// which nothing routes through; then the tailnet's, an address in
/// Tailscale's 100.64.0.0/10, when Tailscale runs. Neither is loopback or
/// link-local.
List<String> waysIn(PcAddresses read) {
  final ipv4 = [
    for (final each in read.addresses)
      if (InternetAddress.tryParse(each.address) case final ip?
          when ip.type == InternetAddressType.IPv4)
        (each: each, ip: ip),
  ];
  bool tailnet(InternetAddress ip) => onTailscale(Uri(host: ip.address));
  final routed = ipv4
      .where(
        (it) =>
            it.each.interface == read.routed &&
            !tailnet(it.ip) &&
            !it.ip.isLoopback &&
            !it.ip.isLinkLocal,
      )
      .firstOrNull;
  final onTailnet = ipv4.where((it) => tailnet(it.ip)).firstOrNull;
  return [?routed?.each.address, ?onTailnet?.each.address];
}

/// Windows' own reading, through iphlpapi: GetBestInterface's interface
/// for the default route, and GetIpAddrTable's IPv4 addresses, each with
/// its interface's index, but those disconnected or being deleted.
final class WindowsNetwork implements PcNetwork {
  WindowsNetwork();

  final _iphlpapi = DynamicLibrary.open('iphlpapi.dll');

  late final _bestInterface = _iphlpapi
      .lookupFunction<
        Uint32 Function(Uint32, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetBestInterface');
  late final _addressTable = _iphlpapi
      .lookupFunction<
        Uint32 Function(Pointer<Uint8>, Pointer<Uint32>, Int32),
        int Function(Pointer<Uint8>, Pointer<Uint32>, int)
      >('GetIpAddrTable');

  /// NO_ERROR, and ERROR_INSUFFICIENT_BUFFER, which gives the size needed.
  static const _done = 0;
  static const _tooSmall = 122;

  /// A MIB_IPADDRROW's size, after the table's 4-byte count: its address,
  /// in the network's order, its interface's index, its mask, its
  /// broadcast address and its largest datagram, 4 bytes each, then 2
  /// unused and its 2 bytes of flags.
  static const _row = 24;
  static const _indexAt = 4;
  static const _flagsAt = 22;

  /// MIB_IPADDR_DISCONNECTED and MIB_IPADDR_DELETED.
  static const _gone = 0x0008 | 0x0040;

  @override
  PcAddresses read() => (routed: _routed(), addresses: _addresses());

  /// The interface the default route goes through: the best route to
  /// 0.0.0.0, which only the default route reaches.
  int? _routed() {
    final index = calloc<Uint32>();
    try {
      return _bestInterface(0, index) == _done ? index.value : null;
    } finally {
      calloc.free(index);
    }
  }

  List<PcAddress> _addresses() {
    final size = calloc<Uint32>();
    var table = nullptr.cast<Uint8>();
    try {
      // Asked with no room, it says how much it needs; asked again, the
      // table may have grown meanwhile.
      var result = _addressTable(table, size, 0);
      while (result == _tooSmall) {
        calloc.free(table);
        table = calloc<Uint8>(size.value);
        result = _addressTable(table, size, 0);
      }
      if (result != _done) return const [];
      final count = table.cast<Uint32>().value;
      return [
        for (var row = 0; row < count; row++) ?_rowAt(table + 4 + row * _row),
      ];
    } finally {
      calloc
        ..free(size)
        ..free(table);
    }
  }

  PcAddress? _rowAt(Pointer<Uint8> row) {
    if ((row + _flagsAt).cast<Uint16>().value & _gone != 0) return null;
    return (
      address: [for (var part = 0; part < 4; part++) row[part]].join('.'),
      interface: (row + _indexAt).cast<Uint32>().value,
    );
  }
}
