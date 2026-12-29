import 'dart:convert';

import '../model/shortcuts.dart';
import '../model/thread.dart';

// Your words' pictures and chips as this device's files keep them, a send's
// that waits for the server and a box's alike (A515, A533).

/// [image] as JSON: by its bytes, while this device has them, and by the id
/// the server keeps it by, once it does.
Map<String, Object?> imageToJson(YourImage image) => {
  'name': image.name,
  if (image.read) 'bytes': base64Encode(image.bytes),
  'id': ?image.id,
  'refused': ?image.refused,
};

/// The image [json] holds; null for none.
YourImage? imageFromJson(Object? json) => switch (json) {
  {'name': final String name, 'bytes': final String bytes} => YourImage(
    name: name,
    bytes: base64Decode(bytes),
    id: json['id'] as String?,
    refused: json['refused'] as String?,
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
