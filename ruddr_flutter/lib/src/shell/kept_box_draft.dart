import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';

import '../model/box_draft.dart';
import '../model/chat.dart' show AgentKind;
import '../model/project.dart' show ProjectId;
import 'image_marks.dart' show KeptPicture, keptOf;
import 'kept_words.dart';

/// [place] as this device's files name where a box stands, a send's that
/// waits for the server and a draft's alike (A517, A533).
Map<String, Object?> placeToJson(DraftPlace place) => {
  'kind': place.kind.name,
  'id': place.id,
  'key': place.key,
};

/// The place [json] names; null for none, or one of a kind this build doesn't
/// know.
DraftPlace? placeFromJson(Object? json) => switch (json) {
  {'kind': final String named, 'id': final int id, 'key': final String key} =>
    switch (DraftPlaceKind.values.asNameMap()[named]) {
      final kind? => DraftPlace(kind, id, key),
      null => null,
    },
  _ => null,
};

/// Why the words back in the box at [place] didn't go, as this device keeps
/// it while they stand there (A592): never the words, which are the server's
/// draft by then, but a digest of them ([digestOf]), to know them by.
@immutable
final class KeptWhy {
  const KeptWhy({required this.place, required this.digest, required this.why});

  final DraftPlace place;
  final String digest;
  final String why;

  static String digestOf(String words) =>
      '${sha256.convert(utf8.encode(words))}';

  Map<String, Object?> toJson() => {
    'place': placeToJson(place),
    'digest': digest,
    'why': why,
  };

  /// What [json] holds; null for none, or one on a kind of place this build
  /// doesn't know.
  static KeptWhy? fromJson(Object? json) => switch (json) {
    {
      'place': final Object kept,
      'digest': final String digest,
      'why': final String why,
    } =>
      switch (placeFromJson(kept)) {
        final place? => KeptWhy(place: place, digest: digest, why: why),
        null => null,
      },
    _ => null,
  };
}

/// What you typed in a box that the server doesn't have, as this device
/// keeps it (A533): where the box stands, when you last typed in it, over
/// which draft of the server's, by its number, [over], what its draft holds,
/// its [pictures] in their places, with the bytes of each the server doesn't
/// keep yet, and the [side] its words are on, a note or a comment on an issue;
/// null for any other's. One a message that [went] late left empty says which
/// draft that took, by its number, and nothing of yours was typed.
@immutable
final class KeptBoxDraft {
  const KeptBoxDraft({
    required this.place,
    required this.at,
    this.over,
    this.went,
    required this.draft,
    this.pictures = const [],
    this.side,
  });

  final DraftPlace place;
  final DateTime at;
  final int? over;
  final int? went;
  final BoxDraft draft;
  final List<KeptPicture> pictures;
  final String? side;

  Map<String, Object?> toJson() => {
    'place': placeToJson(place),
    'at': at.toUtc().toIso8601String(),
    'over': ?over,
    'went': ?went,
    'text': draft.text,
    if (pictures.isNotEmpty)
      'images': [
        for (final (:image, :at) in pictures)
          {...imageToJson(image), 'at': ?at},
      ],
    if (draft.chips.isNotEmpty)
      'chips': [for (final chip in draft.chips) chipToJson(chip)],
    if (draft.title.isNotEmpty) 'title': draft.title,
    if (draft.newChat case final newChat?) 'newChat': _newChatToJson(newChat),
    'extra': ?draft.extra,
    'side': ?side,
  };

  /// What [json] holds; null for none, or one on a kind of place this build
  /// doesn't know.
  static KeptBoxDraft? fromJson(Object? json) {
    if (json case {
      'place': final Object kept,
      'at': final String at,
      'text': final String text,
    }) {
      final place = placeFromJson(kept);
      final typed = DateTime.tryParse(at);
      if (place == null || typed == null) return null;
      final pictures = <KeptPicture>[
        for (final image in json['images'] as List? ?? const [])
          if (imageFromJson(image) case final read?)
            (image: read, at: (image as Map)['at'] as int?),
      ];
      return KeptBoxDraft(
        place: place,
        at: typed.toLocal(),
        over: json['over'] as int?,
        went: json['went'] as int?,
        pictures: pictures,
        side: json['side'] as String?,
        draft: BoxDraft(
          text: text,
          images: keptOf(pictures),
          chips: [
            for (final chip in json['chips'] as List? ?? const [])
              ?chipFromJson(chip),
          ],
          title: json['title'] as String? ?? '',
          newChat: _newChatFromJson(json['newChat']),
          extra: json['extra'] as String?,
        ),
      );
    }
    return null;
  }

  static Map<String, Object?> _newChatToJson(NewChatDraft draft) => {
    'project': ?draft.project?.value,
    'folder': ?draft.folder,
    'kind': ?draft.kind?.name,
    if (draft.kindChosen) 'kindChosen': true,
    'role': ?draft.role,
    if (draft.roleChosen) 'roleChosen': true,
    'model': ?draft.model,
    'effort': ?draft.effort,
    'seed': ?draft.seed,
    'name': ?draft.name,
  };

  static NewChatDraft? _newChatFromJson(Object? json) => json is! Map
      ? null
      : NewChatDraft(
          project: switch (json['project']) {
            final int project => ProjectId(project),
            _ => null,
          },
          folder: json['folder'] as String?,
          kind: switch (json['kind']) {
            final String kind => AgentKind(kind),
            _ => null,
          },
          kindChosen: json['kindChosen'] == true,
          role: json['role'] as String?,
          roleChosen: json['roleChosen'] == true,
          model: json['model'] as String?,
          effort: json['effort'] as String?,
          seed: json['seed'] as String?,
          name: json['name'] as String?,
        );
}
