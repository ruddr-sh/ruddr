import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../model/box_draft.dart';
import '../model/shortcuts.dart';
import '../model/thread.dart';
import 'write_count.dart' show WriteCount;

// Your words' pictures and chips as this device's files keep them, a send's
// that waits for the server and a box's alike (A515, A533).

/// A write of a box, as this device knows it again once the server tells it: by
/// its own count of them ([WriteCount]), and by what it [reads] as
/// ([draftDigest]), which is all that a server from before counts tells.
typedef BoxWrite = ({int count, String reads});

/// How a write in the same box reads back from the server (A589, A607),
/// without keeping its words. Pictures are compared by their server ids
/// and positions.
String draftDigest(BoxDraft box) {
  final reads = jsonEncode([
    box.text,
    box.title,
    box.extra ?? '',
    [
      for (final image in box.images) [image.id, image.at],
    ],
    [for (final chip in box.chips) chipToJson(chip)],
  ]);
  return sha256.convert(utf8.encode(reads)).toString();
}

/// [image] as JSON: by its bytes, while this device has them, and by the id
/// the server keeps it by, once it does.
Map<String, Object?> imageToJson(YourImage image) => {
  'name': image.name,
  if (image.read) 'bytes': base64Encode(image.bytes),
  'id': ?image.id,
  'refused': ?image.refused,
  'placement': ?image.placement,
};

/// The image [json] holds; null for none.
YourImage? imageFromJson(Object? json) => switch (json) {
  {'name': final String name, 'bytes': final String bytes} => YourImage(
    name: name,
    bytes: base64Decode(bytes),
    id: json['id'] as String?,
    refused: json['refused'] as String?,
    placement: json['placement'] as String?,
  ),
  // One of a note's words', which its own send keeps the bytes of (A608).
  {'name': final String name, 'placement': final String placement} => YourImage(
    name: name,
    bytes: Uint8List(0),
    id: json['id'] as String?,
    placement: placement,
  ),
  {'name': final String name, 'id': final String id} => YourImage.kept(
    id: id,
    name: name,
  ),
  _ => null,
};

Map<String, Object?> chipToJson(MessageChip chip) => {
  'kind': chip.kind.name,
  'start': chip.start,
  'end': chip.end,
  'value': chip.value,
};

/// The chip [json] holds; null for none, or one of a kind this build doesn't
/// know.
MessageChip? chipFromJson(Object? json) {
  if (json case {
    'kind': final String named,
    'start': final int start,
    'end': final int end,
    'value': final String value,
  }) {
    if (ChipKind.values.asNameMap()[named] case final kind?) {
      return MessageChip(kind: kind, start: start, end: end, value: value);
    }
  }
  return null;
}
