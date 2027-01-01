/// What a picture you send is known by (S795; SPEC §12.2): its bytes, on
/// the server and on each of your devices, wherever it's held. Its id there,
/// such as `20261226T150000.000Z-k0b4a9e27c1d35f688a02-pasted-1432.png`, is
/// when it was kept, its key and its own name. Apart from the client's main
/// library, as it holds no protocol.
library;

import 'dart:convert' show utf8;
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The most a picture may hold: 20 MB.
const largestPicture = 20 * 1024 * 1024;

/// What an id has before a picture's own name: when it was kept, and its key
/// after a `k`, for one kept since S795.
final _before = RegExp(r'^\d{8}T\d{6}\.\d{3}Z-(?:k([0-9a-f]{20})-)?');

final _key = RegExp(r'^[0-9a-f]{20}$');

/// The key of the picture that [bytes] are: the first 20 digits of their
/// SHA-256, in hex. The same bytes have the same key everywhere, and any
/// other bytes another.
String pictureKey(List<int> bytes) =>
    '${sha256.convert(bytes)}'.substring(0, 20);

/// Whether [key] is one a picture may have ([pictureKey]).
bool isPictureKey(String key) => _key.hasMatch(key);

/// The key of the picture [id] names, which a device keeps its bytes by:
/// the same as long as they are, in any chat, page, note or box. Null for
/// one kept before S795: [id] itself names its bytes then, which never
/// change either.
String? pictureKeyOf(String id) => _before.firstMatch(id)?.group(1);

/// The name the picture [id] was pasted or picked by, as `pasted-1432.png`.
String pictureNameOf(String id) => id.replaceFirst(_before, '');

/// Why a call that names the picture [id] is refused, `notFound`, when the
/// server keeps it no more: what [pictureGoneIn] reads.
String pictureGone(String id) => 'the server keeps no picture $id';

/// The id of the picture that a refusal's [message] says the server keeps no
/// more ([pictureGone]), to put up again; null for any other refusal.
String? pictureGoneIn(String message) => _gone.firstMatch(message)?.group(1);

final _gone = RegExp('^${pictureGone(r'(\S+)')}\$');

/// Whether [bytes], a picture's or its first [svgHead] of them, begin as an SVG
/// does: its element, past what a file of XML may say first.
bool isSvg(Uint8List bytes) {
  final head = utf8.decode(
    Uint8List.sublistView(bytes, 0, min(bytes.length, svgHead)),
    allowMalformed: true,
  );
  var at = 0;
  for (
    var said = _beforeSvg.matchAsPrefix(head);
    said != null;
    said = _beforeSvg.matchAsPrefix(head, at)
  ) {
    at = said.end;
  }
  return _svg.matchAsPrefix(head, at) != null;
}

/// How far down its bytes an SVG's own element is looked for.
const svgHead = 4096;

/// One thing a file of XML may say before its element, taken by itself: a comment
/// is read to its own end, never past it.
final _beforeSvg = RegExp(
  r'\uFEFF|\s+|<\?[^>]*>|<!--[\s\S]*?-->|<!DOCTYPE[^>\[]*(?:\[[^\]]*\]\s*)?>',
  caseSensitive: false,
);
final _svg = RegExp(r'<svg[\s>]', caseSensitive: false);
