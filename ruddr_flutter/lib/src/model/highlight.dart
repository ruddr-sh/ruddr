import 'package:flutter/foundation.dart';

// Code as the app highlights it (A102; A129; review.md, *An abstract LSP*):
// every file's tokens as its grammar reads them, at once (code_grammar.dart),
// then a review's or a file's as its language's server reads them (S116,
// S148), which refine them; and a message's code blocks, a hover's too,
// by their fences' grammars (A272). The theme gives each kind its colour
// (theme/highlight.dart).

/// What a piece of code is, as the app highlights it: a language server's
/// token types, and the kinds VS Code's Dark+ and Light+ colour a grammar's
/// scopes by.
enum CodeKind {
  /// A keyword or a modifier, `true` and `false` too.
  keyword,

  /// A keyword of control flow, as `if`, `return` and `await`, which Dark+
  /// colours apart from the others.
  control,

  /// A type: a class, an enum, an interface, a type parameter.
  type,

  /// A function's or a method's name.
  method,
  variable,
  parameter,

  /// A property, a field, an enum's value.
  property,

  /// A namespace, as an import's prefix.
  namespace,

  /// A constant's name, or an enum's value, as a grammar reads it.
  constant,

  /// A string, a regular expression's too.
  string,
  number,
  comment,

  /// An annotation or a decorator.
  annotation,

  /// A regular expression's parts, as a grammar reads them.
  regexp,

  /// An escape in a string, as `\n`.
  escape,

  /// A tag: a YAML key, an HTML element's name.
  tag,

  /// A key of data: a JSON object's, an attribute's name.
  key,

  /// A value of data written as words, as YAML's and an attribute's, which
  /// Light+ colours apart from other strings.
  value,

  /// A Markdown heading, bold.
  heading,

  /// Markdown's bold text, and its italic.
  strong,
  emphasis,

  /// What a log's own colours say (A750): what failed, what passed, and what
  /// stands back.
  failed,
  passed,
  faint,

  /// A file a log names, which a click opens.
  place;

  /// Whether it's a name, which Ctrl+click goes to the definition of, as an
  /// editor's go to definition does, and resting on shows what its language
  /// says of.
  bool get isName => switch (this) {
    type ||
    method ||
    variable ||
    parameter ||
    property ||
    namespace ||
    constant ||
    place => true,
    _ => false,
  };
}

/// A token of a line of code: where it starts in the line's text and how
/// long it is, in UTF-16 code units as Dart's strings count them, and what
/// it is.
@immutable
class CodeToken {
  const CodeToken(this.start, this.length, this.kind);

  final int start;
  final int length;
  final CodeKind kind;

  /// Where it ends, past its last code unit.
  int get end => start + length;

  /// Whether it holds the code unit at [offset].
  bool holds(int offset) => offset >= start && offset < end;

  @override
  bool operator ==(Object other) =>
      other is CodeToken &&
      other.start == start &&
      other.length == length &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(start, length, kind);

  @override
  String toString() => '${kind.name} $start+$length';
}

/// The name [tokens] has at [offset] of its line; none there.
CodeToken? nameAt(List<CodeToken> tokens, int offset) => tokens
    .where((token) => token.kind.isName && token.holds(offset))
    .firstOrNull;

/// The word [text], a line of code, has at [offset], where none of its
/// [tokens] stands, as a name: what its grammar leaves plain, which only its
/// language's server names. None on a keyword, a string or whatever else the
/// grammar reads, nor between words.
CodeToken? plainNameAt(List<CodeToken> tokens, String text, int offset) {
  if (tokens.any((token) => token.holds(offset))) return null;
  for (final word in _words.allMatches(text)) {
    if (word.start > offset) return null;
    if (offset < word.end) {
      return CodeToken(word.start, word.end - word.start, CodeKind.variable);
    }
  }
  return null;
}

/// A word a name can be, never one that starts as a number does.
final _words = RegExp(
  r'(?<![\p{L}\p{N}_$])[\p{L}_$][\p{L}\p{N}_$]*',
  unicode: true,
);

/// A line's tokens as its grammar reads them, [grammar], refined by its
/// language's server's, [server], as an editor's semantic colours refine
/// its grammar's: each of the server's in its place, and what of the
/// grammar's they leave. A keyword the grammar reads as control flow stays
/// so, as the server's tokens don't tell it. Both stand in order along the
/// line, and so does what it gives.
List<CodeToken> refinedBy(List<CodeToken> grammar, List<CodeToken> server) {
  if (server.isEmpty) return grammar;
  if (grammar.isEmpty) return server;
  final tokens = <CodeToken>[];
  for (final token in server) {
    final control =
        token.kind == CodeKind.keyword &&
        grammar.any(
          (each) =>
              each.kind == CodeKind.control &&
              each.start <= token.start &&
              each.end >= token.end,
        );
    tokens.add(
      control ? CodeToken(token.start, token.length, CodeKind.control) : token,
    );
  }
  for (final token in grammar) {
    // What of it no token of the server's covers.
    var at = token.start;
    for (final over in server) {
      if (over.end <= at || over.start >= token.end) continue;
      if (over.start > at) {
        tokens.add(CodeToken(at, over.start - at, token.kind));
      }
      at = over.end > at ? over.end : at;
    }
    if (at < token.end) tokens.add(CodeToken(at, token.end - at, token.kind));
  }
  return tokens..sort((a, b) => a.start.compareTo(b.start));
}
