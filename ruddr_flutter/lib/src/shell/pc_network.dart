import 'dart:ffi';
import 'dart:io'
    show
        Directory,
        File,
        FileSystemEntity,
        FileSystemEntityType,
        InternetAddress,
        InternetAddressType;

import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'out_of_reach.dart' show onTailscale;

/// One of this PC's IPv4 addresses, as `192.168.1.23`, on the interface
/// whose index is [interface].
typedef PcAddress = ({String address, int interface});

/// This PC's IPv4 addresses as its system tells them, and the index of the
/// interface it routes through, [routed]: none when it routes nowhere.
typedef PcAddresses = ({int? routed, List<PcAddress> addresses});

/// How this PC reads its addresses (phone.md, *On your own Wi-Fi*; A308):
/// the Windows app reads its own ([WindowsNetwork]), since WSL can't see
/// them, and a Mac's and a Linux PC's theirs ([MacNetwork], [LinuxNetwork];
/// S573); a test gives its own.
abstract interface class PcNetwork {
  PcAddresses read();
}

/// This PC's network, which `main` sets on Windows, where the app forwards a
/// phone's connection on the Wi-Fi to the server (A310), and on a Mac and
/// Linux, whose server answers your network itself (S573): with none, Pair
/// a phone isn't in the R's menu (the coordinator on A308, 3).
final pcNetworkProvider = Provider<PcNetwork?>((ref) => null);

/// The ways into this PC a phone's QR carries, in the order the phone
/// tries them (phone.md, *On your own Wi-Fi*; the coordinator on A308, 2):
/// the IPv4 address of the interface its system routes through, its Wi-Fi's
/// or its Ethernet's and never a virtual adapter's, such as vEthernet or a
/// VPN's that takes every route ([_routedThrough]); then the tailnet's, in Tailscale's
/// 100.64.0.0/10, when Tailscale runs: each address there [read] tells, as
/// another VPN's may be one too, and the phone tries each. None is loopback
/// or link-local.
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
  return [
    ?routed?.each.address,
    for (final (:each, :ip) in ipv4)
      if (tailnet(ip)) each.address,
  ];
}

/// What Windows tells of an interface: whether it's the PC's own [hardware],
/// its [type], as IANA numbers them (`ipifcons.h`), and the address its
/// network knows it by, its [mac], in hex; empty for one that has none, as a
/// tunnel's.
typedef WindowsInterface = ({bool hardware, int type, String mac});

/// Windows' addresses as [waysIn] takes them, [read] from its table, with the
/// interface it routes through, [routed], and what it tells of each of the
/// PC's [interfaces], by their indexes: through a Wi-Fi's or an Ethernet's
/// that stands on the PC's own hardware ([_routedThrough]), never a VPN's,
/// vEthernet's or a virtual machine's; its tailnet's on a tunnel's alone.
///
/// Hyper-V's external switch takes the network's address off the card it
/// shares, and gives it to a vEthernet that has the card's own mac: that one
/// is the PC's own too, and no other vEthernet, nor a VPN's Ethernet, is.
PcAddresses windowsAddresses(
  List<PcAddress> read, {
  required int? routed,
  required Map<int, WindowsInterface> interfaces,
}) {
  bool card(WindowsInterface each) =>
      each.hardware && (each.type == _ethernet || each.type == _wifi);
  final cards = {
    for (final each in interfaces.values)
      if (card(each) && each.mac.isNotEmpty) each.mac,
  };
  return _routedThrough(
    [
      for (final (:address, :interface) in read)
        (address: address, name: '$interface', interface: interface),
    ],
    from: read.where((each) => each.interface == routed).firstOrNull?.address,
    own: (name) => switch (interfaces[int.parse(name)]) {
      final each? =>
        card(each) || each.type == _ethernet && cards.contains(each.mac),
      null => false,
    },
    tunnel: (name) => switch (interfaces[int.parse(name)]) {
      (hardware: false, type: _virtual || _tunnel || _ppp, mac: _) => true,
      _ => false,
    },
  );
}

/// IF_TYPE_ETHERNET_CSMACD and IF_TYPE_IEEE80211, a card's.
const _ethernet = 6;
const _wifi = 71;

/// IF_TYPE_PROP_VIRTUAL, Tailscale's and WireGuard's, IF_TYPE_TUNNEL, and
/// IF_TYPE_PPP, a VPN of Windows' own.
const _virtual = 53;
const _tunnel = 131;
const _ppp = 23;

/// Windows' own reading, through iphlpapi: GetBestInterface's interface
/// for the default route, GetIpAddrTable's IPv4 addresses, each with its
/// interface's index, but those disconnected or being deleted, and what
/// GetIfTable2 tells of each interface, those with no address too.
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
  late final _interfaceTable = _iphlpapi
      .lookupFunction<
        Uint32 Function(Pointer<Pointer<Uint8>>),
        int Function(Pointer<Pointer<Uint8>>)
      >('GetIfTable2');
  late final _freeTable = _iphlpapi
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('FreeMibTable');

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

  /// Where a MIB_IF_TABLE2 holds its rows, after its count of them; a
  /// MIB_IF_ROW2's size (netioapi.h), and where it holds its interface's
  /// index, how long its mac is, the mac, its type, and its first flags, whose
  /// lowest is HardwareInterface.
  static const _rowsAt = 8;
  static const _interfaceRow = 1352;
  static const _rowIndexAt = 8;
  static const _macLengthAt = 1056;
  static const _macAt = 1060;
  static const _typeAt = 1128;
  static const _interfaceFlagsAt = 1152;
  static const _hardware = 0x01;

  @override
  PcAddresses read() =>
      windowsAddresses(_addresses(), routed: _routed(), interfaces: _told());

  /// What Windows tells of each of the PC's interfaces, by their indexes.
  Map<int, WindowsInterface> _told() {
    final table = calloc<Pointer<Uint8>>();
    try {
      if (_interfaceTable(table) != _done) return const {};
      try {
        final rows = table.value + _rowsAt;
        return {
          for (var at = 0; at < table.value.cast<Uint32>().value; at++)
            if (rows + at * _interfaceRow case final row)
              (row + _rowIndexAt).cast<Uint32>().value: (
                hardware: row[_interfaceFlagsAt] & _hardware != 0,
                type: (row + _typeAt).cast<Uint32>().value,
                mac: [
                  for (
                    var part = 0;
                    part < (row + _macLengthAt).cast<Uint32>().value;
                    part++
                  )
                    row[_macAt + part].toRadixString(16).padLeft(2, '0'),
                ].join(':'),
              ),
        };
      } finally {
        _freeTable(table.value);
      }
    } finally {
      calloc.free(table);
    }
  }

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

/// One of a Mac's or a Linux PC's IPv4 addresses, on the interface its
/// system calls [name], as `en0`, whose index is [interface].
typedef NamedAddress = ({String address, String name, int interface});

/// A Mac's IPv4 addresses as [waysIn] takes them (S573), [read] as macOS
/// tells them, with the address it calls the internet [from], none while it
/// can't: through its Wi-Fi's or its Ethernet's interface, which macOS names
/// `en…` ([_routedThrough]), never a `utun`, a bridge or `awdl0`; its
/// tailnet's on a `utun` alone.
PcAddresses macAddresses(List<NamedAddress> read, {required String? from}) =>
    _routedThrough(
      read,
      from: from,
      own: _wifiOrEthernet.hasMatch,
      tunnel: _macTunnel.hasMatch,
    );

/// A Linux PC's, alike (S573): through an interface that stands on its own
/// hardware, as [standsOnHardware] tells of each by its name, never a VPN's,
/// Docker's or a virtual machine's; its tailnet's on a tunnel's alone, as
/// `tailscale0`, which [isTunnel] tells alike.
PcAddresses linuxAddresses(
  List<NamedAddress> read, {
  required String? from,
  required bool Function(String name) standsOnHardware,
  required bool Function(String name) isTunnel,
}) => _routedThrough(read, from: from, own: standsOnHardware, tunnel: isTunnel);

/// [read] routed through the interface that holds [from] when it's the
/// machine's [own], its Wi-Fi's or its Ethernet's; else, as when a VPN takes
/// every route, through the first of its own with an address of its network,
/// where a phone on it reaches the machine still. An address in Tailscale's
/// 100.64.0.0/10 is left out but on a [tunnel]'s interface, as Docker's or a
/// bridge's may be one too (the coordinator on S573, round 1).
PcAddresses _routedThrough(
  List<NamedAddress> read, {
  required String? from,
  required bool Function(String name) own,
  required bool Function(String name) tunnel,
}) {
  final its = [
    for (final each in read)
      if (own(each.name) && !InternetAddress(each.address).isLinkLocal) each,
  ];
  final routed =
      its.where((each) => each.address == from).firstOrNull ?? its.firstOrNull;
  return (
    routed: routed?.interface,
    addresses: [
      for (final (:address, :name, :interface) in read)
        if (tunnel(name) || !onTailscale(Uri(host: address)))
          (address: address, interface: interface),
    ],
  );
}

/// What macOS names a Wi-Fi's or an Ethernet's interface.
final _wifiOrEthernet = RegExp(r'^en\d+$');

/// What macOS names a tunnel's interface, Tailscale's among them.
final _macTunnel = RegExp(r'^utun\d+$');

/// Where Linux's kernel tells of each interface, a folder by its name.
const _interfaces = '/sys/class/net';

/// Whether the interface Linux calls [name] is a tunnel's, whatever it's
/// named, as OpenVPN's and WireGuard's are yours to name (S573, round 2):
/// Tailscale's, OpenVPN's and WireGuard's carry addresses alone, over no
/// link of their own, as the kernel tells under [root] by its type,
/// ARPHRD_NONE. Docker's and a virtual machine's are Ethernets to it.
bool isTunnel(String name, {String root = _interfaces}) {
  final type = File('$root/$name/type');
  return type.existsSync() && type.readAsStringSync().trim() == _noLink;
}

/// ARPHRD_NONE (if_arp.h).
const _noLink = '65534';

/// Whether the interface Linux calls [name] is the PC's own hardware's, a
/// Wi-Fi's or an Ethernet's, or stands on it, as a bridge or a bond its
/// Ethernet is part of does: as the kernel tells under [root], where such a
/// one's folder holds `device`, and any other's a `lower_…` for each it
/// stands on. Docker's, a virtual machine's and a VPN's stand on none.
bool standsOnHardware(String name, {String root = _interfaces}) {
  final folder = '$root/$name';
  if (FileSystemEntity.typeSync('$folder/device') !=
      FileSystemEntityType.notFound) {
    return true;
  }
  final interface = Directory(folder);
  if (!interface.existsSync()) return false;
  return interface
      .listSync(followLinks: false)
      .map((each) => each.path.split('/').last)
      .where((each) => each.startsWith(_lower))
      .any(
        (each) => standsOnHardware(each.substring(_lower.length), root: root),
      );
}

/// What Linux's folder of an interface names each it stands on by.
const _lower = 'lower_';

/// A Mac's own reading, through libSystem (S573).
final class MacNetwork extends _SocketNetwork {
  MacNetwork();

  /// Its sockaddr_in's first byte is its size, and the next its family.
  @override
  int get _familyAt => 1;

  @override
  PcAddresses read() => macAddresses(_addresses(), from: _from());
}

/// A Linux PC's own reading, through its C library (S573).
final class LinuxNetwork extends _SocketNetwork {
  LinuxNetwork();

  /// Its sockaddr_in's first 2 bytes are its family, the low one first.
  @override
  int get _familyAt => 0;

  @override
  PcAddresses read() => linuxAddresses(
    _addresses(),
    from: _from(),
    standsOnHardware: standsOnHardware,
    isTunnel: isTunnel,
  );
}

/// What a Mac and a Linux PC read alike, through their C library: getifaddrs'
/// IPv4 addresses, each with its interface, and the address the system would
/// call the internet from.
abstract class _SocketNetwork implements PcNetwork {
  final _system = DynamicLibrary.process();

  /// Where a sockaddr_in holds its family.
  int get _familyAt;

  late final _getAddresses = _system
      .lookupFunction<
        Int32 Function(Pointer<Pointer<_IfAddrs>>),
        int Function(Pointer<Pointer<_IfAddrs>>)
      >('getifaddrs');
  late final _freeAddresses = _system
      .lookupFunction<
        Void Function(Pointer<_IfAddrs>),
        void Function(Pointer<_IfAddrs>)
      >('freeifaddrs');
  late final _indexOf = _system
      .lookupFunction<
        Uint32 Function(Pointer<Utf8>),
        int Function(Pointer<Utf8>)
      >('if_nametoindex');
  late final _socket = _system
      .lookupFunction<
        Int32 Function(Int32, Int32, Int32),
        int Function(int, int, int)
      >('socket');
  late final _connect = _system
      .lookupFunction<
        Int32 Function(Int32, Pointer<Uint8>, Uint32),
        int Function(int, Pointer<Uint8>, int)
      >('connect');
  late final _nameOf = _system
      .lookupFunction<
        Int32 Function(Int32, Pointer<Uint8>, Pointer<Uint32>),
        int Function(int, Pointer<Uint8>, Pointer<Uint32>)
      >('getsockname');
  late final _close = _system
      .lookupFunction<Int32 Function(Int32), int Function(int)>('close');

  /// AF_INET, and SOCK_DGRAM, UDP's.
  static const _ipv4 = 2;
  static const _datagram = 2;

  /// A sockaddr_in's size: 2 bytes with its family ([_familyAt]), its port,
  /// 2, its address, 4 in the network's order, then 8 unused.
  static const _addressSize = 16;
  static const _portAt = 2;
  static const _addressAt = 4;

  /// An address of no network, kept for documents (RFC 5737), which only
  /// the default route reaches.
  static const _internet = [192, 0, 2, 1];

  List<NamedAddress> _addresses() {
    final first = calloc<Pointer<_IfAddrs>>();
    try {
      if (_getAddresses(first) != 0) return const [];
      final read = <NamedAddress>[];
      for (var at = first.value; at != nullptr; at = at.ref.next) {
        final address = at.ref.address;
        if (address == nullptr || address[_familyAt] != _ipv4) continue;
        read.add((
          address: _written(address),
          name: at.ref.name.toDartString(),
          interface: _indexOf(at.ref.name),
        ));
      }
      _freeAddresses(first.value);
      return read;
    } finally {
      calloc.free(first);
    }
  }

  /// The address the machine calls the internet from: a UDP socket's own, once
  /// it's to go to [_internet], which sends nothing; none with no route
  /// there.
  String? _from() {
    final socket = _socket(_ipv4, _datagram, 0);
    if (socket < 0) return null;
    final address = calloc<Uint8>(_addressSize);
    final size = calloc<Uint32>()..value = _addressSize;
    try {
      // The size first, where it holds one; else the family takes its place.
      address[0] = _addressSize;
      address[_familyAt] = _ipv4;
      // Any port will do, but none.
      address[_portAt + 1] = 9;
      for (final (part, value) in _internet.indexed) {
        address[_addressAt + part] = value;
      }
      if (_connect(socket, address, _addressSize) != 0) return null;
      if (_nameOf(socket, address, size) != 0) return null;
      return _written(address);
    } finally {
      _close(socket);
      calloc
        ..free(address)
        ..free(size);
    }
  }

  /// The IPv4 address of the sockaddr_in at [address], as `192.168.1.23`.
  static String _written(Pointer<Uint8> address) => [
    for (var part = 0; part < 4; part++) address[_addressAt + part],
  ].join('.');
}

/// A `struct ifaddrs` (ifaddrs.h), as far as it's read here, where macOS and
/// Linux lay it out alike.
final class _IfAddrs extends Struct {
  external Pointer<_IfAddrs> next;
  external Pointer<Utf8> name;

  @Uint32()
  external int flags;

  external Pointer<Uint8> address;
}
