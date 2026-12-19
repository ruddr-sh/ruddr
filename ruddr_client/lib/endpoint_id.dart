/// An EndpointId as the wire writes it (S477; anywhere.md, *How the two
/// meet*): an Ed25519 public key's 32 bytes, as base64url with no padding,
/// 43 characters. The server names its own so, in a pairing's QR and a
/// claim's answer, and a phone its own, with its claim: one encoding for
/// both, here where the server and the app both reach it.
library;

import 'dart:convert';

/// The EndpointId of the Ed25519 [publicKey].
String endpointIdOf(List<int> publicKey) =>
    base64Url.encode(publicKey).replaceAll('=', '');

/// Whether [words] name an EndpointId just as [endpointIdOf] writes one:
/// 32 bytes, as base64url with no padding.
bool isEndpointId(String words) {
  final List<int> bytes;
  try {
    bytes = base64Url.decode(base64Url.normalize(words));
  } on FormatException {
    return false;
  }
  return bytes.length == _publicKeyBytes && endpointIdOf(bytes) == words;
}

/// [id], an EndpointId as [endpointIdOf] writes it, as the relays and
/// ruddr.sh write one (S480; anywhere.md, What ruddr.sh does): its 32
/// bytes in lowercase hex, 64 characters. Null for one that isn't an
/// EndpointId ([isEndpointId]). Lifted from the server's endpoint key
/// (A332), as the phone names the keys too.
String? endpointIdHex(String id) {
  if (!isEndpointId(id)) return null;
  final bytes = base64Url.decode(base64Url.normalize(id));
  return [
    for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// How many bytes an Ed25519 public key is.
const _publicKeyBytes = 32;
