import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' show Ed25519;
import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:ruddr_client/endpoint_id.dart';

/// The phone's own Ed25519 key (anywhere.md, *How the two meet*; A331),
/// made once in its keychain and never forgotten, as it's the phone's, not
/// a pairing's: its [seed], the 32 bytes iroh takes as the phone's secret
/// key (A332), and its [endpointId], its public key, which goes to your
/// server with each claim.
@immutable
final class PhoneKey {
  const PhoneKey._(this.seed, this.endpointId);

  /// A new key, from a secure random source.
  static Future<PhoneKey> make() async {
    final pair = await Ed25519().newKeyPair();
    return of(await pair.extractPrivateKeyBytes());
  }

  /// The key whose 32 bytes are [seed].
  static Future<PhoneKey> of(List<int> seed) async {
    final pair = await Ed25519().newKeyPairFromSeed(seed);
    final public = await pair.extractPublicKey();
    return PhoneKey._(Uint8List.fromList(seed), endpointIdOf(public.bytes));
  }

  /// What [kept] wrote, read back: none for anything but a key's 32 bytes.
  static Future<PhoneKey?> read(String? kept) async {
    if (kept == null) return null;
    final List<int> seed;
    try {
      seed = base64Url.decode(base64Url.normalize(kept));
    } on FormatException {
      return null;
    }
    return seed.length == _seedBytes ? of(seed) : null;
  }

  static const _seedBytes = 32;

  final Uint8List seed;

  /// Its public key, as the wire names an EndpointId ([endpointIdOf]).
  final String endpointId;

  /// It as the keychain keeps it: its [seed], as base64url.
  String get kept => base64Url.encode(seed);

  @override
  bool operator ==(Object other) =>
      other is PhoneKey && listEquals(other.seed, seed);

  @override
  int get hashCode => Object.hashAll(seed);

  /// Its EndpointId alone: the seed stays out of every log.
  @override
  String toString() => 'PhoneKey($endpointId)';
}
