import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'adapter.dart' show lineForm;

// Claude writes a placeholder ahead of a message's words for each image it
// attached from its path, `[Image #3]`, and nothing in its line tells one from
// the same words of yours (S918). So nothing counts them: Ruddr keeps what it
// typed ([TypedImages]), and a placeholder is an image's where the words of such
// a message follow it ([LineImages.find]; S919).

/// What Ruddr keeps of a message with images as it types it, for its line, which
/// names none of them (S72, S919): the [ids] of its images, in the order its
/// paths stand, null for one that isn't its chat's, as a routine names one of
/// its project's; which are [yours], by their place among them, and not an ask's
/// notes' or a routine's; and the [length] and the [digest] of its words, never
/// the words.
final class TypedImages {
  const TypedImages({
    required this.ids,
    required this.yours,
    required this.length,
    required this.digest,
  });

  /// Of the message with [words], its images' paths out of them.
  factory TypedImages.of(
    String words, {
    required List<String?> ids,
    required List<int> yours,
  }) {
    final bare = _bare(words);
    return TypedImages(
      ids: ids,
      yours: yours,
      length: bare.length,
      digest: _digestOf(bare),
    );
  }

  /// As [toJson] wrote it; null for one kept before S919.
  static TypedImages? fromJson(Map<Object?, Object?> json) => switch (json) {
    {
      'ids': final List<Object?> ids,
      'yours': final List<Object?> yours,
      'length': final int length,
      'digest': final String digest,
    } =>
      TypedImages(
        ids: ids.cast(),
        yours: yours.cast(),
        length: length,
        digest: digest,
      ),
    _ => null,
  };

  final List<String?> ids;
  final List<int> yours;
  final int length;
  final String digest;

  Map<String, Object?> toJson() => {
    'ids': ids,
    'yours': yours,
    'length': length,
    'digest': digest,
  };

  /// Whether its line reads as [other]'s does: nothing in it tells one from the
  /// other.
  bool readsAs(TypedImages other) =>
      length == other.length &&
      digest == other.digest &&
      ids.length == other.ids.length;

  /// [text] as its line and what was typed both hold it: without white space,
  /// which Claude lays out its own way, nor what it keeps none of ([lineForm]).
  static String _bare(String text) => lineForm(text).replaceAll(' ', '');

  static String _digestOf(String bare) =>
      sha256.convert(utf8.encode(bare)).toString().substring(0, 16);

  /// Where this message ends in [text], its words from [start] on; null where
  /// other words stand there.
  int? _endIn(String text, int start) {
    if (length == 0) return start;
    var kept = 0;
    for (final match in _kept.allMatches(text, start)) {
      kept += match.end - match.start;
      if (kept < length) continue;
      return kept == length &&
              _digestOf(_bare(text.substring(start, match.end))) == digest
          ? match.end
          : null;
    }
    return null;
  }

  static final _kept = RegExp(
    r'[^\s\p{Default_Ignorable_Code_Point}]',
    unicode: true,
  );
}

/// The images of a line of Claude's, by what Ruddr typed (S919): their [ids], in
/// order, null for one that isn't its chat's; which are [yours], by their place among them; and where the
/// placeholder of each stands in its text, [marks]. Any other there is words.
final class LineImages {
  const LineImages({
    required this.ids,
    required this.yours,
    required this.marks,
  });

  /// As [toJson] wrote it; null for one kept before S919.
  static LineImages? fromJson(Map<Object?, Object?> json) => switch (json) {
    {
      'ids': final List<Object?> ids,
      'yours': final List<Object?> yours,
      'marks': final List<Object?> marks,
    } =>
      LineImages(ids: ids.cast(), yours: yours.cast(), marks: marks.cast()),
    _ => null,
  };

  final List<String?> ids;
  final List<int> yours;
  final List<int> marks;

  Map<String, Object?> toJson() => {
    'ids': ids,
    'yours': yours,
    'marks': marks,
  };

  /// Those of yours, in order.
  List<String?> get yourIds => [for (final place in yours) ids[place]];

  /// [text], its line's, without their placeholders.
  String wordsIn(String text) {
    final words = StringBuffer();
    var from = 0;
    for (final start in marks) {
      final mark = _markAndSpace.matchAsPrefix(text, start);
      if (mark == null) continue;
      words.write(text.substring(from, start));
      from = mark.end;
    }
    return '$words${text.substring(from)}';
  }

  /// The images [text] holds of the messages [typed], several where Claude's box
  /// joined them (L103), and which of [typed] those are. Of two that read alike,
  /// the first of [typed]. Null where it holds none of them, or not [count]
  /// images in all, when its line tells how many: others stand there too, as
  /// those of words typed into its terminal.
  static ({LineImages images, List<int> typed})? find(
    String text,
    List<TypedImages> typed, {
    int? count,
  }) {
    final marks = _mark.allMatches(text).toList();
    final found = <int>[];
    final ids = <String?>[];
    final yours = <int>[];
    final at = <int>[];
    // Where the last found ends: what stands before is its words.
    var from = 0;
    var next = 0;
    while (next < marks.length) {
      final mark = marks[next];
      ({int index, int end})? message;
      if (mark.start >= from) {
        for (final (index, it) in typed.indexed) {
          if (found.contains(index) ||
              !_together(text, marks, next, it.ids.length) ||
              // With no words to know it by, only where a message starts.
              it.length == 0 &&
                  mark.start != from &&
                  !_starts.hasMatch(text.substring(0, mark.start)) ||
              // One whose words start with another's is that one, the longer.
              message != null && it.length <= typed[message.index].length) {
            continue;
          }
          if (it._endIn(text, marks[next + it.ids.length - 1].end)
              case final end?) {
            message = (index: index, end: end);
          }
        }
      }
      if (message == null) {
        next++;
        continue;
      }
      final it = typed[message.index];
      found.add(message.index);
      yours.addAll([for (final place in it.yours) ids.length + place]);
      ids.addAll(it.ids);
      at.addAll([
        for (final mark in marks.skip(next).take(it.ids.length)) mark.start,
      ]);
      next += it.ids.length;
      from = message.end;
    }
    if (found.isEmpty || count != null && count != ids.length) return null;
    return (
      images: LineImages(ids: ids, yours: yours, marks: at),
      typed: found,
    );
  }

  /// Whether [count] of [marks] stand together in [text] from the one at [first]
  /// on, with white space alone between them.
  static bool _together(
    String text,
    List<RegExpMatch> marks,
    int first,
    int count,
  ) =>
      count > 0 &&
      first + count <= marks.length &&
      [
        for (var n = first + 1; n < first + count; n++)
          text.substring(marks[n - 1].end, marks[n].start),
      ].every((between) => between.trim().isEmpty);

  /// What stands ahead of a message's start: nothing, its command's name, or a
  /// note that Claude's box joined before it.
  static final _starts = RegExp(
    r'^\s*(?:/\S+\s*)?$|</(?:hc|ruddr-[a-z]+)>\s*$',
  );

  static final _mark = RegExp(r'\[Image #\d+\]');
  static final _markAndSpace = RegExp(r'\[Image #\d+\] ?');
}
