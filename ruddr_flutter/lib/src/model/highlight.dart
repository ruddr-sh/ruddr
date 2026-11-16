import 'package:flutter/foundation.dart';

// Code as the app highlights it (A102; review.md, *An abstract LSP*): a
// review's tokens, as its language's server reads them (S116), and later a
// message's code blocks. The theme gives each kind its colour
// (theme/highlight.dart).

/// What a piece of code is, as the app highlights it, from a language
/// server's token types.
enum CodeKind {
  /// A keyword or a modifier, `true` and `false` too.
  keyword,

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

  /// A string, a regular expression's too.
  string,
  number,
  comment,

  /// An annotation or a decorator.
  annotation;

  /// Whether it's a name, which Ctrl+click goes to the definition of, as an
  /// editor's go to definition does, and resting on shows what its language
  /// says of.
  bool get isName => switch (this) {
    type || method || variable || parameter || property || namespace => true,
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
