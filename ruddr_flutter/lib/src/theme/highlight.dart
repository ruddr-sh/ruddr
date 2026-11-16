import 'package:flutter/painting.dart';

import '../model/highlight.dart';
import 'palette.dart';

// The app's one place for how code is highlighted (A102): a review's code
// takes it now, and a message's code blocks can take it later.

/// [kind]'s colour in [palette], as page 4 highlights code (`--code-k`,
/// `--code-t`, `--code-s`, `--code-c`): keywords and annotations in the
/// second kind's colour, types in the first's, strings in the warning's,
/// comments in the third ink; null for every other kind, which code's own
/// ink draws.
Color? codeColorOf(CodeKind kind, Palette palette) => switch (kind) {
  CodeKind.keyword || CodeKind.annotation => palette.kind2,
  CodeKind.type => palette.kind1,
  CodeKind.string => palette.levelWarn,
  CodeKind.comment => palette.ink3,
  _ => null,
};

/// [text] in [style], its [tokens] in their kinds' colours: only their
/// colours change, so that it lays out as it does plain, and its tokens
/// come without moving a line. [tokens] stand in order along the line; one
/// that runs past its end, or over the one before it, is cut. From [from]
/// on, as a line drawn under its own indent is.
TextSpan codeSpan(
  String text,
  List<CodeToken> tokens,
  TextStyle style,
  Palette palette, {
  int from = 0,
}) {
  if (tokens.isEmpty) {
    return TextSpan(text: text.substring(from), style: style);
  }
  final spans = <TextSpan>[];
  var at = from;
  for (final token in tokens) {
    final start = token.start.clamp(at, text.length);
    final end = token.end.clamp(start, text.length);
    if (end <= start) continue;
    if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
    final color = codeColorOf(token.kind, palette);
    spans.add(
      TextSpan(
        text: text.substring(start, end),
        style: color == null ? null : TextStyle(color: color),
      ),
    );
    at = end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: spans);
}
