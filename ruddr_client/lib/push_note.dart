/// The sealed note a push carries through Ruddr's relay (SPEC §24;
/// platform.md, *the push relay*): the one place the server seals a push's
/// fields to its phone's key and the phone opens them, so that the relay,
/// and Firebase after it, carry nothing they can read. Apart from the
/// client's main library, as it holds no protocol.
///
/// A note is libsodium's sealed box (`crypto_box_seal`: X25519, then
/// XSalsa20 and Poly1305), through pinenacl, as unpadded base64url text.
/// What it seals is the push's data as its message would carry it in the
/// clear, `{type, callId, chatId?, decisionId?, approvalId?, threadId?,
/// gone?}`, as JSON: an opened note goes down the same paths as a clear
/// message's data.
/// A call's own, not its gone's, carries its words too, `heading` and
/// `title`, which the phone shows with nothing asked of the PC (S557, A576).
library;

import 'dart:convert';

import 'package:pinenacl/x25519.dart';

/// A phone's note key pair (X25519): its [publicKey] the server seals to,
/// and its private half, which never leaves the phone's keychain, kept
/// there as [text].
final class NoteKeyPair {
  NoteKeyPair._(this._private);

  /// A new pair, from the platform's secure random numbers.
  factory NoteKeyPair.generate() => NoteKeyPair._(PrivateKey.generate());

  /// The pair [text] keeps, as [NoteKeyPair.text] wrote it; null for text
  /// that isn't one.
  static NoteKeyPair? fromText(String text) {
    final bytes = _bytesOf(text);
    if (bytes == null || bytes.length != PrivateKey.keyLength) return null;
    return NoteKeyPair._(PrivateKey(bytes));
  }

  final PrivateKey _private;

  /// Its public half, as the wire carries it: unpadded base64url.
  String get publicKey => _textOf(_private.publicKey.asTypedList);

  /// The pair as the keychain keeps it, which [fromText] reads back: its
  /// private half, unpadded base64url. It is a secret.
  String get text => _textOf(_private.asTypedList);
}

/// Seals and opens a push's note.
abstract final class PushNote {
  /// [fields], a push's data, sealed to [publicKey], a phone's
  /// [NoteKeyPair.publicKey]: only that pair opens it. Each seal is new,
  /// so the same fields never seal to the same note twice.
  ///
  /// Throws a [FormatException] when [publicKey] isn't a key.
  static String seal(Map<String, String> fields, String publicKey) {
    final key = _bytesOf(publicKey);
    if (key == null || key.length != PublicKey.keyLength) {
      throw FormatException('not a note key', publicKey);
    }
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(fields)));
    return _textOf(SealedBox(PublicKey(key)).encrypt(plain));
  }

  /// How long a note of [fields] is, sealed to any key, as [seal] writes it:
  /// what a push carries of them, which APNs holds to its limit (S557).
  static int lengthOf(Map<String, String> fields) {
    final sealed = _sealBytes + utf8.encode(jsonEncode(fields)).length;
    // Unpadded base64url: four characters for each three bytes, and two or
    // three for the one or two bytes after them.
    return (sealed * 4 + 2) ~/ 3;
  }

  /// The fields [note] sealed, opened with [pair]; null for a note sealed
  /// to another key, one changed on its way, or text that isn't a note.
  static Map<String, String>? open(String note, NoteKeyPair pair) {
    final sealed = _bytesOf(note);
    if (sealed == null) return null;
    final String json;
    try {
      json = utf8.decode(SealedBox(pair._private).decrypt(sealed));
    } on Object {
      // pinenacl throws a String for a box that doesn't authenticate.
      return null;
    }
    try {
      if (jsonDecode(json) case final Map<String, Object?> fields
          when fields.values.every((value) => value is String)) {
        return fields.cast<String, String>();
      }
    } on FormatException {
      // Not what a note seals.
    }
    return null;
  }
}

/// What a sealed box adds to what it seals: its one-time public key and
/// its MAC, 32 and 16 bytes (libsodium's `crypto_box_SEALBYTES`).
const _sealBytes = 48;

/// [bytes] as unpadded base64url.
String _textOf(Uint8List bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// The bytes unpadded base64url [text] holds; null for text that isn't.
Uint8List? _bytesOf(String text) {
  try {
    return base64Url.decode(base64Url.normalize(text));
  } on FormatException {
    return null;
  }
}
