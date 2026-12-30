import 'package:flutter/foundation.dart';

/// Part of a text, from the character at [from] up to the one at [to].
typedef Stretch = ({int from, int to});

/// The words you selected that a note or a thread is on (S409; docs.md, *A
/// note on words*): a part of its anchor, beside the element of a page or
/// the message of a chat it's in, never a second kind of note or thread.
/// Its card's head quotes them, they stay marked while it's open, and its
/// agent's line quotes them.
@immutable
class QuotedWords {
  const QuotedWords({required this.text, required this.start});

  /// [json], as the page's script tells them: null for none.
  static QuotedWords? fromJson(Object? json) => switch (json) {
    {'text': final String text, 'start': final num start}
        when text.isNotEmpty =>
      QuotedWords(text: text, start: start.toInt()),
    _ => null,
  };

  /// The words, as the selection held them.
  final String text;

  /// Where they start in their element's text, as the page's script reads
  /// it, each run of whitespace one space, or in their message's text, as
  /// the chat drew it: in UTF-16 code units, so that the same words twice
  /// in one element or message stay apart.
  final int start;

  /// Each time they stand in [text], in their order, their runs of whitespace
  /// standing for any run or none, as a copy parts what a selection holds.
  List<Stretch> timesIn(String text) {
    final pattern = RegExp(
      [
        for (final part in this.text.trim().split(RegExp(r'\s+')))
          RegExp.escape(part),
      ].join(r'\s*'),
    );
    return [
      for (final match in pattern.allMatches(text))
        if (match.end > match.start) (from: match.start, to: match.end),
    ];
  }

  /// Whether they take in [others], selected in the same text.
  bool takesIn(QuotedWords others) =>
      others.start >= start &&
      others.start + others.text.length <= start + text.length;

  /// Which of [starts] is nearest [start], from 0; null for none.
  static int? nearestOf(List<int> starts, int start) {
    int? nearest;
    for (final (index, each) in starts.indexed) {
      if (nearest == null ||
          (each - start).abs() < (starts[nearest] - start).abs()) {
        nearest = index;
      }
    }
    return nearest;
  }

  Map<String, Object?> toJson() => {'text': text, 'start': start};

  @override
  bool operator ==(Object other) =>
      other is QuotedWords && other.text == text && other.start == start;

  @override
  int get hashCode => Object.hash(text, start);

  @override
  String toString() => 'QuotedWords("$text" at $start)';
}
