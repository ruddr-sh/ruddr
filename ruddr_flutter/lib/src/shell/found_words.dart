import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import 'find_field.dart' show findsIn;

// What a Find found, marked where it stands: in the Decisions view's rows,
// and in the chats' (L651).

/// What the Find over the chats' rows under it looks for, which each marks
/// in what it shows of what that Find reads: its name, its project and its
/// line. Nothing while it doesn't look, or with none over them.
class FoundWords extends InheritedWidget {
  const FoundWords({super.key, required this.find, required super.child});

  final String find;

  /// What the Find over [context] looks for.
  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FoundWords>()?.find ?? '';

  @override
  bool updateShouldNotify(FoundWords oldWidget) => find != oldWidget.find;
}

/// The words [spans] draw.
String wordsOf(List<TextSpan> spans) =>
    spans.map((span) => span.text ?? '').join();

/// Each of [spans] with where its words start and end in theirs.
List<(TextSpan, (int, int))> placed(List<TextSpan> spans) {
  var at = 0;
  return [
    for (final span in spans) (span, (at, at += (span.text ?? '').length)),
  ];
}

/// Whether [unit] is part of a word, a letter or a figure, as a mark runs
/// to its word's end.
bool _inWord(String unit) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(unit);

/// [words], drawn in spans, with each match of what a Find looks for,
/// [find], in them, as [findsIn] reads it, marked on the accent's tint to the
/// end of its word (the find state's `mark`).
List<TextSpan> foundMarked(List<TextSpan> words, String find, Palette palette) {
  final wanted = find.trim().toLowerCase();
  if (wanted.isEmpty) return words;
  final mark = TextStyle(backgroundColor: palette.accentSoft);
  final text = wordsOf(words);
  final lower = text.toLowerCase();
  final marked = <(int, int)>[];
  var from = 0;
  while (from < text.length) {
    final at = lower.indexOf(wanted, from);
    if (at < 0) break;
    var end = at + wanted.length;
    while (end < text.length && _inWord(text[end])) {
      end++;
    }
    marked.add((at, end));
    from = end;
  }
  // Each span cut where a match starts or ends within it.
  return [
    for (final (span, (begin, end)) in placed(words))
      for (final (cut, next) in _cuts(begin, end, marked))
        TextSpan(
          text: span.text!.substring(cut - begin, next - begin),
          style: marked.any((match) => match.$1 <= cut && next <= match.$2)
              ? span.style?.merge(mark) ?? mark
              : span.style,
        ),
  ];
}

/// The pieces from [begin] to [end] that the starts and ends of [marked]
/// cut it in.
List<(int, int)> _cuts(int begin, int end, List<(int, int)> marked) {
  final at = {
    begin,
    end,
    for (final (start, stop) in marked) ...[start, stop],
  }.where((at) => at >= begin && at <= end).toList()..sort();
  return [
    for (var index = 0; index + 1 < at.length; index++)
      (at[index], at[index + 1]),
  ];
}
