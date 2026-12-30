import 'package:flutter/painting.dart';

import '../model/code_brackets.dart' show CodeBracket;
import '../model/highlight.dart';
import '../model/review.dart' show CodeTokens;
import '../model/word_changes.dart' show WordRange;
import 'palette.dart';

// The app's one place for how code is highlighted (A102; A129): a review's
// code, Files', and a message's code blocks, a hover's among them (A272).

/// [kind]'s colour in [palette], as VS Code's Dark+ and Light+ colour code
/// ([CodeInks]): variables, parameters and properties in the variables'
/// blue, functions in their yellow, types and namespaces in their teal, and
/// keywords, control flow, constants, strings, numbers, comments and the
/// rest each in their own; none for emphasis, which keeps code's ink.
Color? codeColorOf(CodeKind kind, Palette palette) {
  final inks = palette.codeInks;
  return switch (kind) {
    CodeKind.keyword || CodeKind.annotation || CodeKind.strong => inks.keyword,
    CodeKind.control => inks.control,
    CodeKind.type || CodeKind.namespace => inks.type,
    CodeKind.method => inks.function,
    CodeKind.variable ||
    CodeKind.parameter ||
    CodeKind.property => inks.variable,
    CodeKind.constant => inks.constant,
    CodeKind.string => inks.string,
    CodeKind.number => inks.number,
    CodeKind.comment => inks.comment,
    CodeKind.regexp => inks.regexp,
    CodeKind.escape => inks.escape,
    CodeKind.tag || CodeKind.heading => inks.tag,
    CodeKind.key => inks.key,
    CodeKind.value => inks.value,
    CodeKind.emphasis => null,
    CodeKind.failed => palette.negative,
    CodeKind.passed => palette.levelOk,
    CodeKind.faint => palette.ink3,
    CodeKind.place => palette.code,
  };
}

/// [kind] as code draws it in [palette]: its colour, Markdown's headings
/// and bold text bold, its italic text italic.
TextStyle codeStyleOf(CodeKind kind, Palette palette) => TextStyle(
  color: codeColorOf(kind, palette),
  fontWeight: switch (kind) {
    CodeKind.heading || CodeKind.strong || CodeKind.failed => FontWeight.w600,
    _ => null,
  },
  fontStyle: kind == CodeKind.emphasis ? FontStyle.italic : null,
);

/// [text] in [style], its [tokens] in their kinds' colours: only their
/// colours change, and Markdown's weights and slant in code's monospaced
/// font, so that it lays out as it does plain, and its tokens come without
/// moving a line. [tokens] stand in order along the line; one
/// that runs past its end, or over the one before it, is cut. From [from]
/// on, as a line drawn under its own indent is. [links], names of it that
/// Ctrl+hover shows as links, each found by where it stands, whatever kind
/// it reads as, are underlined in the link's ink, as an editor shows them,
/// each as far as it's shown. The words a changed line changes, [words],
/// in order along it, stand on [wordsGround] (A136; page 4's `--add-hi`
/// and `--del-hi`), the line's own ground under them. Its [brackets], in
/// order along it, each take their depth's colour (A152; round 4's
/// brackets by depth); one that closes none keeps its own. The name under
/// the pointer, [pointed], is underlined in its own colour, or as far
/// toward the link's ink as it's shown as a link, on a faint ground
/// (review.md, *Round 6*'s *Under the pointer*; page 93's `.ref:hover`).
TextSpan codeSpan(
  String text,
  List<CodeToken> tokens,
  TextStyle style,
  Palette palette, {
  int from = 0,
  List<CodeLinkShown> links = const [],
  List<WordRange> words = const [],
  Color? wordsGround,
  List<CodeBracket> brackets = const [],
  CodeToken? pointed,
}) {
  if (tokens.isEmpty &&
      (words.isEmpty || wordsGround == null) &&
      brackets.isEmpty) {
    return TextSpan(text: text.substring(from), style: style);
  }
  // The line's pieces in order, each in its token's style, none between.
  final pieces = <(int, int, TextStyle?)>[];
  var at = from;
  for (final token in tokens) {
    final start = token.start.clamp(at, text.length);
    final end = token.end.clamp(start, text.length);
    if (end <= start) continue;
    if (start > at) pieces.add((at, start, null));
    final shown = links
        .where(
          (link) =>
              link.name.start == token.start &&
              link.name.length == token.length,
        )
        .firstOrNull
        ?.shown;
    final drawn = shown != null && shown > 0
        ? _linkStyleOf(token.kind, palette, shown)
        : codeStyleOf(token.kind, palette);
    pieces.add((
      start,
      end,
      pointed != null &&
              pointed.start == token.start &&
              pointed.length == token.length
          ? _pointedStyleOf(drawn, token.kind, palette, shown ?? 0)
          : drawn,
    ));
    at = end;
  }
  if (at < text.length) pieces.add((at, text.length, null));
  final ground = wordsGround;
  return TextSpan(
    style: style,
    children: [
      for (final (start, end, style) in _withBrackets(
        pieces,
        brackets,
        palette,
      ))
        if (ground == null || words.isEmpty)
          TextSpan(text: text.substring(start, end), style: style)
        else
          ..._onWords(text, start, end, style, words, ground),
    ],
  );
}

/// Each line of [text], code, its [tokens], by its number from 1, in their
/// kinds' colours, as [codeSpan] draws a line, as a message's code block is
/// drawn (A272).
List<TextSpan> codeLinesOf(String text, CodeTokens tokens, Palette palette) => [
  for (final (at, line) in text.split('\n').indexed)
    codeSpan(line, tokens[at + 1] ?? const [], const TextStyle(), palette),
];

/// The ground of the words a changed line changes, one [added] or removed,
/// over its own (page 4's `--add-hi` and `--del-hi`; A136): the same colours,
/// stronger.
Color changedWordsGround(Palette palette, {required bool added}) => added
    ? palette.positive.withValues(alpha: .28)
    : palette.negative.withValues(alpha: .20);

/// [pieces], in order along their line, cut at each of [brackets] that
/// has a depth, which takes its depth's colour.
Iterable<(int, int, TextStyle?)> _withBrackets(
  List<(int, int, TextStyle?)> pieces,
  List<CodeBracket> brackets,
  Palette palette,
) sync* {
  if (brackets.isEmpty) {
    yield* pieces;
    return;
  }
  var next = 0;
  for (final (start, end, style) in pieces) {
    var at = start;
    while (next < brackets.length && brackets[next].offset < end) {
      final bracket = brackets[next++];
      final depth = bracket.depth;
      if (bracket.offset < at || depth == null) continue;
      if (bracket.offset > at) yield (at, bracket.offset, style);
      yield (
        bracket.offset,
        bracket.offset + 1,
        (style ?? const TextStyle()).copyWith(
          color: palette.codeInks.bracketAt(depth),
        ),
      );
      at = bracket.offset + 1;
    }
    if (at < end) yield (at, end, style);
  }
}

/// [text] from [start] to [end] in [style], cut where [words] start and
/// end, those parts on [ground].
Iterable<TextSpan> _onWords(
  String text,
  int start,
  int end,
  TextStyle? style,
  List<WordRange> words,
  Color ground,
) sync* {
  var at = start;
  for (final word in words) {
    if (word.end <= at) continue;
    if (word.start >= end) break;
    final from = word.start.clamp(at, end);
    final to = word.end.clamp(from, end);
    if (from > at) yield TextSpan(text: text.substring(at, from), style: style);
    yield TextSpan(
      text: text.substring(from, to),
      style: (style ?? const TextStyle()).copyWith(backgroundColor: ground),
    );
    at = to;
  }
  if (at < end) yield TextSpan(text: text.substring(at, end), style: style);
}

/// A name of a line that Ctrl+hover shows as a link, and how far it's
/// shown, from 0, its kind's colour, to 1, the link's ink and underline,
/// as its motion goes (A129; motion.md, a colour over Motion.short).
typedef CodeLinkShown = ({CodeToken name, double shown});

/// How much of the ink the ground of the name under the pointer takes
/// (page 93's `.ref:hover`).
const _pointedGround = 0.08;

/// [drawn], a name of [kind] under the pointer, as far as [shown] as a
/// link: underlined in its own colour, toward the link's ink as far as
/// it's shown as a link, on a faint ground.
TextStyle _pointedStyleOf(
  TextStyle drawn,
  CodeKind kind,
  Palette palette,
  double shown,
) => drawn.copyWith(
  decoration: TextDecoration.underline,
  decorationColor: Color.lerp(
    codeStyleOf(kind, palette).color ?? palette.codeInks.ink,
    palette.codeInks.link,
    shown,
  ),
  backgroundColor: palette.ink.withValues(alpha: _pointedGround),
);

/// A name of [kind] as a link, [shown] of the way from its kind's style.
TextStyle _linkStyleOf(CodeKind kind, Palette palette, double shown) {
  final style = codeStyleOf(kind, palette);
  final link = palette.codeInks.link;
  return style.copyWith(
    color: Color.lerp(style.color ?? palette.codeInks.ink, link, shown),
    decoration: TextDecoration.underline,
    decorationColor: link.withValues(alpha: link.a * shown),
  );
}
