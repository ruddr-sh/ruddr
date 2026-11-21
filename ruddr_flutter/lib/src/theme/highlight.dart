import 'package:flutter/painting.dart';

import '../model/highlight.dart';
import 'palette.dart';

// The app's one place for how code is highlighted (A102; A129): a review's
// code and Files' take it now, and a message's code blocks can take it
// later.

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
  };
}

/// [kind] as code draws it in [palette]: its colour, Markdown's headings
/// and bold text bold, its italic text italic.
TextStyle codeStyleOf(CodeKind kind, Palette palette) => TextStyle(
  color: codeColorOf(kind, palette),
  fontWeight: switch (kind) {
    CodeKind.heading || CodeKind.strong => FontWeight.w600,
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
/// each as far as it's shown.
TextSpan codeSpan(
  String text,
  List<CodeToken> tokens,
  TextStyle style,
  Palette palette, {
  int from = 0,
  List<CodeLinkShown> links = const [],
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
    spans.add(
      TextSpan(
        text: text.substring(start, end),
        style: switch (links.where(
          (link) =>
              link.name.start == token.start &&
              link.name.length == token.length,
        )) {
          final shown when shown.isNotEmpty && shown.first.shown > 0 =>
            _linkStyleOf(token.kind, palette, shown.first.shown),
          _ => codeStyleOf(token.kind, palette),
        },
      ),
    );
    at = end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: spans);
}

/// A name of a line that Ctrl+hover shows as a link, and how far it's
/// shown, from 0, its kind's colour, to 1, the link's ink and underline,
/// as its motion goes (A129; motion.md, a colour over Motion.short).
typedef CodeLinkShown = ({CodeToken name, double shown});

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
