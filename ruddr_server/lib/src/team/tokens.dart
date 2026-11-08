import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// A new secret for a chat's tokens (Chat.tokenSecret): 32 bytes from
/// [random], a secure one, in base64url. The row keeps it from its insert,
/// before the chat's first launch, so every launch's token holds on disk
/// before its agent can call.
String newTokenSecret(Random random) => _encode(_bytes(random, 32));

/// A new token for a launch of the chat whose secret is [secret] (SPEC §20),
/// for RUDDR_TOKEN: the chat's handle (8 bytes of its secret's SHA-256),
/// 8 random bytes from [random], and 16 bytes of an HMAC-SHA-256 of both
/// under the secret, 32 bytes in base64url. Each launch's is its own, and
/// every one a chat's launches got holds for it, the first's after a replay
/// too: whichever launch hc runs, its agent can call.
String newToken(Random random, String secret) {
  final key = _decode(secret)!;
  final head = [..._handle(key), ..._bytes(random, 8)];
  return _encode([...head, ..._mac(key, head)]);
}

/// The handle a token of the chat whose secret is [secret] starts with.
String tokenHandleOf(String secret) => _encode(_handle(_decode(secret)!));

/// The handle [token] starts with, or null when it isn't shaped as a token.
String? handleOfToken(String token) {
  final bytes = _decode(token);
  if (bytes == null || bytes.length != 32) return null;
  return _encode(bytes.sublist(0, 8));
}

/// Whether [token] is one of the chat's whose secret is [secret].
bool isTokenOf(String token, String secret) {
  final bytes = _decode(token);
  final key = _decode(secret);
  if (bytes == null || bytes.length != 32 || key == null) return false;
  final mac = _mac(key, bytes.sublist(0, 16));
  var differs = 0;
  for (var i = 0; i < 16; i++) {
    differs |= mac[i] ^ bytes[16 + i];
  }
  return differs == 0;
}

/// What the chat row keeps of its latest launch's [token] (Chat.tokenHash):
/// its SHA-256, in hex.
String tokenHashOf(String token) =>
    sha256.convert(utf8.encode(token)).toString();

List<int> _handle(List<int> key) => sha256.convert(key).bytes.sublist(0, 8);

List<int> _mac(List<int> key, List<int> head) =>
    Hmac(sha256, key).convert(head).bytes.sublist(0, 16);

List<int> _bytes(Random random, int count) => [
  for (var i = 0; i < count; i++) random.nextInt(256),
];

String _encode(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Uint8List? _decode(String text) {
  if (!RegExp(r'^[A-Za-z0-9_-]*$').hasMatch(text)) return null;
  try {
    return base64Url.decode(base64Url.normalize(text));
  } on FormatException {
    return null;
  }
}
