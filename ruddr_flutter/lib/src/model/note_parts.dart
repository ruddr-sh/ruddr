import 'package:flutter/foundation.dart';
import 'package:ruddr_client/note_words.dart';

import 'project.dart';
import 'shortcuts.dart' show MessageChip;

/// What a note holds, each part apart, so that a change of one touches no
/// other (A608; shell.md, *Notes stay plain*): its [words], with none of its
/// pictures' tokens in them, the [chips] picked in them, and its [pictures],
/// each in its place there.
@immutable
final class NoteParts {
  const NoteParts({
    required this.words,
    this.chips = const [],
    this.pictures = const [],
  });

  factory NoteParts.of(Note note) {
    final count = note.images.length;
    final (:words, :at) = noteWordsIn(note.text, count);
    final placements = placementsOf(note);
    return NoteParts(
      words: words,
      chips: [
        for (final chip in note.chips)
          _movedTo(
            chip,
            inNoteWords(note.text, count, chip.start),
            inNoteWords(note.text, count, chip.end),
          ),
      ],
      pictures: [
        for (final (index, image) in note.images.indexed)
          (placement: placements[index], id: image.id ?? '', at: at[index]),
      ],
    );
  }

  final String words;

  /// Where they stand in [words].
  final List<MessageChip> chips;

  /// Each by its image's id, empty for one the server doesn't have yet.
  final List<NotePicture> pictures;

  /// Which of its pictures each of [note]'s images is, read off them for a
  /// note from before they said.
  static List<String> placementsOf(Note note) =>
      [for (final image in note.images) ?image.placement].length ==
          note.images.length
      ? [for (final image in note.images) image.placement!]
      : placementsFor([for (final image in note.images) image.id ?? '']);

  static MessageChip _movedTo(MessageChip chip, int start, int end) =>
      MessageChip(kind: chip.kind, start: start, end: end, value: chip.value);

  /// [note] holding this, each picture as [images] has it, by its placement,
  /// beside those the note has.
  Note onto(Note note, {Map<String, NoteImage> images = const {}}) {
    final known = {
      for (final (index, placement) in placementsOf(note).indexed)
        placement: note.images[index],
      ...images,
    };
    final at = [for (final picture in pictures) picture.at];
    return note.copyWith(
      text: noteTextOf(words, at),
      images: [for (final picture in pictures) known[picture.placement]!],
      chips: [
        for (final chip in chips)
          _movedTo(
            chip,
            inNoteText(at, chip.start),
            inNoteText(at, chip.end, end: true),
          ),
      ],
    );
  }
}

/// The changes of a note a server from before A608 takes only whole, made here
/// on the note as it last told it, as it makes them ([NoteParts]).
extension NoteChanges on Note {
  /// It with [words] and the [chips] picked in them, by an app that shows its
  /// pictures at [places] ([picturesUnder]).
  Note withWords(
    String words, {
    List<MessageChip> chips = const [],
    Iterable<({String placement, int at})> places = const [],
  }) {
    final had = NoteParts.of(this);
    return NoteParts(
      words: words,
      chips: chips,
      pictures: picturesUnder(
        words,
        was: had.words,
        pictures: had.pictures,
        places: places,
      ),
    ).onto(this);
  }

  /// It with [image], its picture [placement], [after] the words that stood
  /// before it as it was put in ([picturesWith]).
  Note withPicture(String placement, NoteImage image, {required String after}) {
    final had = NoteParts.of(this);
    return NoteParts(
      words: had.words,
      chips: had.chips,
      pictures: picturesWith(
        had.words,
        had.pictures,
        placement: placement,
        id: image.id ?? '',
        after: after,
      ),
    ).onto(this, images: {placement: image});
  }

  /// It without its picture [placement].
  Note withoutPicture(String placement) {
    final had = NoteParts.of(this);
    return NoteParts(
      words: had.words,
      chips: had.chips,
      pictures: [
        for (final picture in had.pictures)
          if (picture.placement != placement) picture,
      ],
    ).onto(this);
  }
}
