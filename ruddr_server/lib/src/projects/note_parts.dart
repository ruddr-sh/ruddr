import 'package:ruddr_client/note_words.dart';

import '../chats/box_drafts.dart' show BoxDrafts;
import '../generated/protocol.dart';

/// What a note holds, each part apart, so that a change of one touches no
/// other (A608; shell.md, *Notes stay plain*): its words, with none of its
/// pictures' tokens in them, the chips picked in them, and its pictures, each
/// in its place. Its row keeps them as one text, which every app reads.
final class NoteParts {
  const NoteParts({
    required this.words,
    required this.chips,
    required this.pictures,
  });

  /// What [note] holds. Its pictures' placements, for one that no app has
  /// changed since they came, are read off it: each its image's id, and which
  /// of that image's copies it is.
  factory NoteParts.of(Note note) {
    final ids = note.images ?? const <String>[];
    final (:words, :at) = noteWordsIn(note.text, ids.length);
    final placements = placementsOf(note);
    return NoteParts(
      words: words,
      chips: [
        for (final chip in note.chips ?? const <MessageChip>[])
          chip.copyWith(
            start: inNoteWords(note.text, ids.length, chip.start),
            end: inNoteWords(note.text, ids.length, chip.end),
          ),
      ],
      pictures: [
        for (final (index, id) in ids.indexed)
          (placement: placements[index], id: id, at: at[index]),
      ],
    );
  }

  final String words;

  /// Where they stand in [words].
  final List<MessageChip> chips;
  final List<NotePicture> pictures;

  /// Which of its pictures each of [note]'s images is.
  static List<String> placementsOf(Note note) {
    final ids = note.images ?? const <String>[];
    if (note.placements case final kept? when kept.length == ids.length) {
      return kept;
    }
    return placementsFor(ids);
  }

  /// It with [words] and the [chips] picked in them, as an app wrote them that
  /// shows its pictures at [places] ([picturesUnder]).
  NoteParts withWords(
    String words, {
    required List<MessageChip> chips,
    required List<NotePlace> places,
  }) => NoteParts(
    words: words,
    chips: chips,
    pictures: picturesUnder(
      words,
      was: this.words,
      pictures: pictures,
      places: [
        for (final NotePlace(:placement, :at) in places)
          (placement: placement, at: at),
      ],
    ),
  );

  /// It with the picture [placement], the image [id], [after] the words that
  /// stood before it as it was put in ([picturesWith]).
  NoteParts withPicture(
    String placement,
    String id, {
    required String after,
  }) => NoteParts(
    words: words,
    chips: chips,
    pictures: picturesWith(
      words,
      pictures,
      placement: placement,
      id: id,
      after: after,
    ),
  );

  /// It without the picture [placement].
  NoteParts without(String placement) => NoteParts(
    words: words,
    chips: chips,
    pictures: [
      for (final picture in pictures)
        if (picture.placement != placement) picture,
    ],
  );

  /// [note] holding this.
  Note onto(Note note) {
    final at = [for (final picture in pictures) picture.at];
    List<T>? some<T>(List<T> each) => each.isEmpty ? null : each;
    return note.copyWith(
      text: noteTextOf(words, at),
      images: some([for (final picture in pictures) picture.id]),
      placements: some([for (final picture in pictures) picture.placement]),
      chips: some([
        for (final chip in chips)
          chip.copyWith(
            start: inNoteText(at, chip.start),
            end: inNoteText(at, chip.end, end: true),
          ),
      ]),
    );
  }

  /// Whether its pictures are [other]'s, each in the same place.
  bool placesAs(NoteParts other) =>
      pictures.length == other.pictures.length &&
      pictures.indexed.every((each) => each.$2 == other.pictures[each.$1]);

  /// Whether [words] and [chips] are the ones it holds.
  bool reads(String words, List<MessageChip> chips) =>
      this.words == words &&
      this.chips.length == chips.length &&
      [
        for (final (index, chip) in chips.indexed)
          (chip.kind, chip.start, chip.end, chip.value) ==
              (
                this.chips[index].kind,
                this.chips[index].start,
                this.chips[index].end,
                this.chips[index].value,
              ),
      ].every((same) => same);
}

/// A note's revision, and those its title and its words were last written at,
/// each with when it was typed ([typedWhen]).
extension NoteClock on Note {
  /// Its revision, which one that no app has changed since they came reads off
  /// when it was last saved.
  int get revision => rev ?? updatedAt.millisecondsSinceEpoch;

  /// It with each clock its own, set once from what it was before a change
  /// first touches it, so that a change of one moves no other's.
  Note get clocked {
    final at = BoxDrafts.toMillis(updatedAt);
    return copyWith(
      rev: revision,
      titleRev: titleRev ?? revision,
      titleAt: titleAt ?? at,
      wordsRev: wordsRev ?? revision,
      wordsAt: wordsAt ?? at,
    );
  }
}
