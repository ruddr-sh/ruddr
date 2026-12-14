import 'dart:convert';

import 'package:flutter/foundation.dart';

/// What the server tells of a phone pairing on your Wi-Fi while Pair a
/// phone shows (phone.md, *On your own Wi-Fi*; A308, S448): a code for
/// its QR, a fresh one as each ends, then the phone that paired with one.
@immutable
sealed class PhonePairing {
  const PhonePairing();
}

/// A code a phone pairs with once, until [endsAt], with what the QR carries
/// of the server beside it: the [port] its Wi-Fi listener answers on and
/// the SHA-256 of its certificate, its [key], in hex. The name the phone
/// calls this machine is the machine's info's (`Machine.name`), which a
/// rename changes as the code stands.
final class PairingOffer extends PhonePairing {
  const PairingOffer({
    required this.code,
    required this.endsAt,
    required this.port,
    required this.key,
  });

  /// Its six letters, as you type them, with no dash or space.
  final String code;

  final DateTime endsAt;
  final int port;
  final String key;

  @override
  bool operator ==(Object other) =>
      other is PairingOffer &&
      other.code == code &&
      other.endsAt == endsAt &&
      other.port == port &&
      other.key == key;

  @override
  int get hashCode => Object.hash(code, endsAt, port, key);
}

/// A phone paired with the code given last, on the [system] its claim
/// named, as `Android`; none for one this app doesn't know (SPEC §12.1).
final class PhonePaired extends PhonePairing {
  const PhonePaired({this.system});

  final String? system;

  @override
  bool operator ==(Object other) =>
      other is PhonePaired && other.system == system;

  @override
  int get hashCode => system.hashCode;
}

/// What a phone needs to pair with this PC, as its QR carries it (phone.md,
/// *On your own Wi-Fi*, rule 4; A308): every way in, so that there's no
/// network to choose, [addresses] in the order the phone tries them, this
/// PC's Wi-Fi first, then its tailnet's; the [port]; the one-time [code];
/// the SHA-256 of the server's certificate, its [key], in hex, which the
/// phone talks to alone; and the [name] it calls this PC.
///
/// The QR holds its [payload], which [read] reads back, as the phone's scan
/// does (A309).
@immutable
final class PairingQr {
  const PairingQr({
    required this.addresses,
    required this.port,
    required this.code,
    required this.key,
    required this.name,
  });

  /// The QR of [offer], for a phone that reaches this PC at [addresses] and
  /// calls it [name].
  PairingQr.of(
    PairingOffer offer, {
    required this.addresses,
    required this.name,
  }) : port = offer.port,
       code = offer.code,
       key = offer.key;

  final List<String> addresses;
  final int port;
  final String code;
  final String key;
  final String name;

  /// What the QR holds, as
  /// `ruddr://pair?a=192.168.1.23&a=100.101.102.103&p=8744&c=KTF4QX&k=…&n=Studio-PC`:
  /// one `a` for each address, in order.
  String get payload => Uri(
    scheme: _scheme,
    host: _host,
    queryParameters: {
      'a': addresses,
      'p': '$port',
      'c': code,
      'k': key,
      'n': name,
    },
  ).toString();

  /// [payload] read back: none for anything else, or for one that lacks an
  /// address, its port, its code or its key.
  static PairingQr? read(String payload) {
    final uri = Uri.tryParse(payload);
    if (uri == null || !uri.isScheme(_scheme) || uri.host != _host) {
      return null;
    }
    final all = uri.queryParametersAll;
    String? one(String name) => switch (all[name]) {
      [final value, ...] when value.isNotEmpty => value,
      _ => null,
    };
    final addresses = [...?all['a']]..removeWhere((each) => each.isEmpty);
    final port = int.tryParse(one('p') ?? '');
    final code = one('c');
    final key = one('k');
    if (addresses.isEmpty ||
        port == null ||
        port < 1 ||
        port > 65535 ||
        code == null ||
        key == null) {
      return null;
    }
    return PairingQr(
      addresses: addresses,
      port: port,
      code: code,
      key: key,
      name: one('n') ?? '',
    );
  }

  static const _scheme = 'ruddr';
  static const _host = 'pair';

  @override
  bool operator ==(Object other) =>
      other is PairingQr &&
      listEquals(other.addresses, addresses) &&
      other.port == port &&
      other.code == code &&
      other.key == key &&
      other.name == name;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(addresses), port, code, key, name);

  @override
  String toString() => payload;
}

/// The PC a phone paired with on the Wi-Fi, as it keeps it beside its
/// token (phone.md, *On your own Wi-Fi*; A309): its [addresses], in the
/// order the phone tries them, the Wi-Fi's first, then the tailnet's; the
/// [port] they answer on; the SHA-256 of its certificate, its [key], in
/// hex, the one the phone's https takes there; and the [name] the phone
/// calls it, the QR's, or the machine's info's since.
@immutable
final class PairedPc {
  const PairedPc({
    required this.addresses,
    required this.port,
    required this.key,
    required this.name,
  });

  /// The PC [qr] pairs with.
  PairedPc.of(PairingQr qr)
    : addresses = qr.addresses,
      port = qr.port,
      key = qr.key,
      name = qr.name;

  final List<String> addresses;
  final int port;
  final String key;
  final String name;

  /// Its ways in, over https, in order, as
  /// `https://192.168.1.23:8744/`.
  List<Uri> get ways => [
    for (final address in addresses)
      Uri(scheme: 'https', host: address, port: port, path: '/'),
  ];

  /// This, but named [name].
  PairedPc named(String name) =>
      PairedPc(addresses: addresses, port: port, key: key, name: name);

  /// It as the keychain keeps it, beside the token it gave.
  Map<String, Object?> get json => {
    'addresses': addresses,
    'port': port,
    'key': key,
    'name': name,
  };

  /// What [json] gave, read back: none for anything else.
  static PairedPc? fromJson(Object? json) => switch (json) {
    {
      'addresses': final List<Object?> addresses,
      'port': final int port,
      'key': final String key,
      'name': final String name,
    }
        when addresses.isNotEmpty =>
      PairedPc(
        addresses: [for (final address in addresses) '$address'],
        port: port,
        key: key,
        name: name,
      ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is PairedPc &&
      listEquals(other.addresses, addresses) &&
      other.port == port &&
      other.key == key &&
      other.name == name;

  @override
  int get hashCode => Object.hash(Object.hashAll(addresses), port, key, name);

  @override
  String toString() => jsonEncode(json);
}
