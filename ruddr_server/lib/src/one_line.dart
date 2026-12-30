import 'package:characters/characters.dart';

// A text cut to a line, the same wherever the server cuts one: by whole
// characters as you read them, so that an emoji, a flag or a family on the
// cut stands whole or not at all. Half of one is no Unicode, which an iPhone
// opens no note with (S557).

/// The start of [text]'s first line with any words, at most [max] characters,
/// the last `…` where it's cut; empty for a text with no words.
String oneLine(String text, {int max = 200}) => cutTo(
  text
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => ''),
  max,
);

/// All of [text] on one line, each run of its spaces, line breaks and control
/// characters one space, at most [max] characters, the last `…` where it's
/// cut; whole with no [max].
String onOneLine(String text, {int? max}) {
  final line = text.replaceAll(_spaces, ' ').trim();
  return max == null ? line : cutTo(line, max);
}

final _spaces = RegExp(r'[\s\x00-\x1f]+');

/// [text], or, longer than [max] characters, its first ones and `…`, [max] in
/// all.
String cutTo(String text, int max) {
  // No text has more characters than code units.
  if (text.length <= max) return text;
  final characters = text.characters;
  return characters.skip(max).isEmpty ? text : '${characters.take(max - 1)}…';
}

/// [text]'s first [count] characters, with nothing to say that it's cut.
String startOf(String text, int count) =>
    text.length <= count ? text : '${text.characters.take(count)}';

/// As many of [text]'s first characters as [units] UTF-16 code units hold,
/// for a limit counted in them, with nothing to say that it's cut.
String startWithin(String text, int units) {
  if (text.length <= units) return text;
  final kept = StringBuffer();
  for (final character in text.characters) {
    if (kept.length + character.length > units) break;
    kept.write(character);
  }
  return '$kept';
}

/// [text], or, longer than [units] UTF-16 code units, as many of its first
/// characters as they hold with `…` after them.
String cutWithin(String text, int units) =>
    text.length <= units ? text : '${startWithin(text, units - 1)}…';
