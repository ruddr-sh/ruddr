import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/endpoint_id.dart';

/// What the server tells of a phone pairing on your Wi-Fi while Pair a
/// phone shows (phone.md, *On your own Wi-Fi*; A308, S448): a code for
/// its QR, a fresh one as each ends, then the phone that paired with one.
@immutable
sealed class PhonePairing {
  const PhonePairing();
}

/// A code a phone pairs with once, until [endsAt], with what the QR carries
/// of the server beside it: the [port] its Wi-Fi listener answers on, the
/// SHA-256 of its certificate, its [key], in hex, the server's
/// [endpointId] (S477; A331), none from a server that holds none, and the
/// pairing [ticket] ruddr.sh took with the code (S480; A332), none while
/// it took none. The name the phone calls this machine is the machine's
/// info's (`Machine.name`), which a rename changes as the code stands.
final class PairingOffer extends PhonePairing {
  const PairingOffer({
    required this.code,
    required this.endsAt,
    required this.port,
    required this.key,
    this.endpointId,
    this.ticket,
  });

  /// Its six letters, as you type them, with no dash or space.
  final String code;

  final DateTime endsAt;
  final int port;
  final String key;
  final String? endpointId;
  final String? ticket;

  @override
  bool operator ==(Object other) =>
      other is PairingOffer &&
      other.code == code &&
      other.endsAt == endsAt &&
      other.port == port &&
      other.key == key &&
      other.endpointId == endpointId &&
      other.ticket == ticket;

  @override
  int get hashCode => Object.hash(code, endsAt, port, key, endpointId, ticket);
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

/// One of the phones paired with this PC, as Pair a phone's panel lists it
/// (phone.md, *On your own Wi-Fi*; S574; design page 102): what
/// `pairing.unpair` ends it by, its [id]; its [name], its model, as
/// `Pixel 9`, or its kind of phone until its app tells it; whether it's
/// [here] now; and when it was last here, [lastHere], none for one that
/// hasn't been since the server keeps it.
@immutable
final class PairedPhone {
  const PairedPhone({
    required this.id,
    required this.name,
    required this.here,
    this.lastHere,
  });

  final int id;
  final String name;
  final bool here;
  final DateTime? lastHere;

  /// Those [phones] in the order the panel lists them: here now first, as
  /// they paired, then the latest here first, and one of no time last.
  static List<PairedPhone> listed(Iterable<PairedPhone> phones) => [
    ...phones.where((phone) => phone.here),
    ...phones.where((phone) => !phone.here && phone.lastHere != null).toList()
      ..sort((a, b) => b.lastHere!.compareTo(a.lastHere!)),
    ...phones.where((phone) => !phone.here && phone.lastHere == null),
  ];

  @override
  bool operator ==(Object other) =>
      other is PairedPhone &&
      other.id == id &&
      other.name == name &&
      other.here == here &&
      other.lastHere == lastHere;

  @override
  int get hashCode => Object.hash(id, name, here, lastHere);
}

/// What a phone needs to pair with this PC, as its QR carries it (phone.md,
/// *On your own Wi-Fi*, rule 4; A308): every way in, so that there's no
/// network to choose, [addresses] in the order the phone tries them, this
/// PC's Wi-Fi first, then its tailnet's; the [port]; the one-time [code];
/// the SHA-256 of the server's certificate, its [key], in hex, which the
/// phone talks to alone; the [name] it calls this PC; the server's
/// [endpointId] (anywhere.md, *How the two meet*; A331), which its claim's
/// answer must name; and the pairing [ticket] ruddr.sh took (S480; A332),
/// which lets the phone through Anywhere's relays to claim, none while it
/// took none. Type it, which reads no QR, has neither.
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
    this.endpointId,
    this.ticket,
  });

  /// The QR of [offer], for a phone that reaches this PC at [addresses] and
  /// calls it [name].
  PairingQr.of(
    PairingOffer offer, {
    required this.addresses,
    required this.name,
  }) : port = offer.port,
       code = offer.code,
       key = offer.key,
       endpointId = offer.endpointId,
       ticket = offer.ticket;

  final List<String> addresses;
  final int port;
  final String code;
  final String key;
  final String name;
  final String? endpointId;
  final String? ticket;

  /// What the QR holds, as
  /// `ruddr://pair?a=192.168.1.23&a=100.101.102.103&p=8744&c=KTF4QX&k=…&n=Studio-PC&e=…&t=…`:
  /// one `a` for each address, in order, `e` with an [endpointId], and `t`
  /// with a [ticket].
  String get payload => Uri(
    scheme: _scheme,
    host: _host,
    queryParameters: {
      'a': addresses,
      'p': '$port',
      'c': code,
      'k': key,
      'n': name,
      'e': ?endpointId,
      't': ?ticket,
    },
  ).toString();

  /// [payload] read back: none for anything else, or for one that lacks an
  /// address, its port, its code or its key, whose `e` names no EndpointId
  /// ([isEndpointId]), or whose `t` is no ticket ([isTicket]).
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
    final endpointId = all['e']?.first;
    final ticket = all['t']?.first;
    if (addresses.isEmpty ||
        port == null ||
        port < 1 ||
        port > 65535 ||
        code == null ||
        key == null ||
        (endpointId != null && !isEndpointId(endpointId)) ||
        (ticket != null && !isTicket(ticket))) {
      return null;
    }
    return PairingQr(
      addresses: addresses,
      port: port,
      code: code,
      key: key,
      name: one('n') ?? '',
      endpointId: endpointId,
      ticket: ticket,
    );
  }

  /// Whether [payload] is a QR of Ruddr's, one [read] can't read too, as an
  /// earlier Ruddr's drawn with no address (A634).
  static bool isOurs(String payload) => switch (Uri.tryParse(payload)) {
    final uri? => uri.isScheme(_scheme) && uri.host == _host,
    null => false,
  };

  /// Whether [words] are a pairing ticket as the server writes one (S480):
  /// 16 bytes, as base64url with no padding, 22 characters.
  static bool isTicket(String words) {
    final List<int> bytes;
    try {
      bytes = base64Url.decode(base64Url.normalize(words));
    } on FormatException {
      return false;
    }
    return bytes.length == _ticketBytes &&
        base64Url.encode(bytes).replaceAll('=', '') == words;
  }

  static const _ticketBytes = 16;

  static const _scheme = 'ruddr';
  static const _host = 'pair';

  @override
  bool operator ==(Object other) =>
      other is PairingQr &&
      listEquals(other.addresses, addresses) &&
      other.port == port &&
      other.code == code &&
      other.key == key &&
      other.name == name &&
      other.endpointId == endpointId &&
      other.ticket == ticket;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(addresses),
    port,
    code,
    key,
    name,
    endpointId,
    ticket,
  );

  @override
  String toString() => payload;
}

/// The PC a phone paired with on the Wi-Fi, as it keeps it beside its
/// token (phone.md, *On your own Wi-Fi*; A309): its [addresses], in the
/// order the phone tries them, the Wi-Fi's first, then the tailnet's; the
/// [port] they answer on; the SHA-256 of its certificate, its [key], in
/// hex, the one the phone's https takes there; the [name] the phone calls
/// it, the QR's, or the machine's info's since; and its server's
/// [endpointId] (anywhere.md, *How the two meet*; A331), which Anywhere
/// dials (A332): none for a PC kept before A331, or one whose server holds
/// none.
@immutable
final class PairedPc {
  const PairedPc({
    required this.addresses,
    required this.port,
    required this.key,
    required this.name,
    this.endpointId,
  });

  /// The PC [qr] pairs with.
  PairedPc.of(PairingQr qr)
    : addresses = qr.addresses,
      port = qr.port,
      key = qr.key,
      name = qr.name,
      endpointId = qr.endpointId;

  final List<String> addresses;
  final int port;
  final String key;
  final String name;
  final String? endpointId;

  /// Its ways in, over https, in order, as
  /// `https://192.168.1.23:8744/`.
  List<Uri> get ways => [
    for (final address in addresses)
      Uri(scheme: 'https', host: address, port: port, path: '/'),
  ];

  /// This, but named [name].
  PairedPc named(String name) => PairedPc(
    addresses: addresses,
    port: port,
    key: key,
    name: name,
    endpointId: endpointId,
  );

  /// This, its server's EndpointId [endpointId].
  PairedPc reaching(String? endpointId) => PairedPc(
    addresses: addresses,
    port: port,
    key: key,
    name: name,
    endpointId: endpointId,
  );

  /// It as the keychain keeps it, beside the token it gave.
  Map<String, Object?> get json => {
    'addresses': addresses,
    'port': port,
    'key': key,
    'name': name,
    'endpointId': ?endpointId,
  };

  /// What [json] gave, read back, with no EndpointId as one kept before
  /// A331 wrote it: none for anything else.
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
        endpointId: switch (json['endpointId']) {
          final String endpointId => endpointId,
          _ => null,
        },
      ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is PairedPc &&
      listEquals(other.addresses, addresses) &&
      other.port == port &&
      other.key == key &&
      other.name == name &&
      other.endpointId == endpointId;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(addresses), port, key, name, endpointId);

  @override
  String toString() => jsonEncode(json);
}
