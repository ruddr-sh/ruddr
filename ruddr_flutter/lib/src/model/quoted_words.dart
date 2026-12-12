import 'package:flutter/foundation.dart';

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

  Map<String, Object?> toJson() => {'text': text, 'start': start};

  @override
  bool operator ==(Object other) =>
      other is QuotedWords && other.text == text && other.start == start;

  @override
  int get hashCode => Object.hash(text, start);

  @override
  String toString() => 'QuotedWords("$text" at $start)';
}
