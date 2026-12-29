import 'message_words.dart' show imageTokens;

// A note's text holds each of its pictures as a token, `[image 2]`, in its
// place (L114). Its words change apart from its pictures (A608), so the server
// and the app read them apart, by the same rule.

/// A note's [words], with no token of its pictures in them, and where each
/// picture stands there, [at]: how many of the words' UTF-16 code units, as
/// Dart counts them, stand before the Nth.
typedef NoteWords = ({String words, List<int> at});

/// The words of a note of [text] that carries [pictures] pictures, apart from
/// them. A picture that no token names stands after them all, and a token that
/// names none is words.
NoteWords noteWordsIn(String text, int pictures) {
  final at = List<int?>.filled(pictures, null);
  final words = StringBuffer();
  var from = 0;
  for (final (:start, :end, :number) in _tokensIn(text, pictures)) {
    words.write(text.substring(from, start));
    at[number - 1] = words.length;
    from = end;
  }
  words.write(text.substring(from));
  return (words: '$words', at: [for (final each in at) each ?? words.length]);
}

/// The text of a note of [words] whose pictures stand [at], from its first to
/// its last: each one's token in its place, with nothing added round it, so
/// that [noteWordsIn] reads the same words from it.
String noteTextOf(String words, List<int> at) {
  final text = StringBuffer();
  var from = 0;
  for (final (index, place) in at.indexed) {
    text
      ..write(words.substring(from, place))
      ..write(_token(index + 1));
    from = place;
  }
  return '${text..write(words.substring(from))}';
}

/// Where what stands at [offset] of a note's [text], which carries [pictures]
/// pictures, stands in its words.
int inNoteWords(String text, int pictures, int offset) =>
    _tokensIn(
          text,
          pictures,
        )
        .where((token) => token.start < offset)
        .fold(
          offset,
          (now, token) => now - (token.end - token.start),
        );

/// Where what stands at [offset] of a note's words, whose pictures stand
/// [at], stands in its text: past a picture in the same place, or, as an [end],
/// before it.
int inNoteText(List<int> at, int offset, {bool end = false}) {
  var now = offset;
  for (final (index, place) in at.indexed) {
    if (end ? place < offset : place <= offset) now += _token(index + 1).length;
  }
  return now;
}

/// A picture of a note: which of them it is, its [placement], the image it
/// shows, by its [id], and how many of the words' code units stand before it.
typedef NotePicture = ({String placement, String id, int at});

/// Which of its note's pictures each of the images [ids] is, as one from before
/// placements names them, or an app that knows of none saves them: that of the
/// next copy of its image among [held], those the note had, and a new one its
/// image's id with which of its copies it is.
List<String> placementsFor(
  List<String> ids, [
  List<NotePicture> held = const [],
]) {
  final left = [...held];
  final taken = {for (final picture in held) picture.placement};
  String made(String id) {
    for (var copy = 1; ; copy++) {
      if (taken.add('$id#$copy')) return '$id#$copy';
    }
  }

  return [
    for (final id in ids)
      switch (left.indexWhere((picture) => picture.id == id)) {
        < 0 => made(id),
        final index => left.removeAt(index).placement,
      },
  ];
}

/// [pictures], which stood in the words [was], under new [words], whose app
/// shows them at [places]. One it doesn't name, which came since, stands where
/// it did while the words before it are the same, else after them all; and one
/// it names that isn't among them stays out, since words neither take a picture
/// away nor bring one back.
List<NotePicture> picturesUnder(
  String words, {
  required String was,
  required List<NotePicture> pictures,
  required Iterable<({String placement, int at})> places,
}) {
  final left = {for (final picture in pictures) picture.placement: picture};
  return _inOrder([
    for (final (:placement, :at) in places)
      if (left.remove(placement) case final picture?)
        (placement: placement, id: picture.id, at: at.clamp(0, words.length)),
    for (final (:placement, :id, :at) in left.values)
      (
        placement: placement,
        id: id,
        at: placeAfter(was.substring(0, at), words),
      ),
  ]);
}

/// [pictures] of [words] with one more, [placement], the image [id], [after]
/// the words that stood before it as it was put in.
List<NotePicture> picturesWith(
  String words,
  List<NotePicture> pictures, {
  required String placement,
  required String id,
  required String after,
}) => _inOrder([
  ...pictures,
  (placement: placement, id: id, at: placeAfter(after, words)),
]);

/// Where a picture that stood after the words [before] stands in [words]: there
/// while they begin so, else after them all.
int placeAfter(String before, String words) =>
    words.startsWith(before) ? before.length : words.length;

/// [pictures] by their places, those in one place in the order they're in.
List<NotePicture> _inOrder(List<NotePicture> pictures) {
  final indexed = pictures.indexed.toList()
    ..sort((a, b) {
      final by = a.$2.at.compareTo(b.$2.at);
      return by != 0 ? by : a.$1.compareTo(b.$1);
    });
  return [for (final (_, picture) in indexed) picture];
}

String _token(int number) => '[image $number]';

/// The tokens of [text] that name one of [pictures] pictures, the first of
/// each, in their order.
Iterable<({int start, int end, int number})> _tokensIn(
  String text,
  int pictures,
) sync* {
  final named = <int>{};
  for (final token in imageTokens.allMatches(text)) {
    final number = int.parse(token[1]!);
    if (number > pictures || !named.add(number)) continue;
    yield (start: token.start, end: token.end, number: number);
  }
}
