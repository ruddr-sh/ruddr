import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'highlight.dart';
import 'review.dart' show CodeTokens;

// A text's brackets by depth (A152; review.md, *Round 4*: brackets by depth,
// in VS Code's three colours of each theme; the pair around the cursor
// boxed, and the guide of its block in their colour, joined to its opening
// bracket, every other guide gray): each `(`, `[` and `{` of
// its code and the one that closes it, read over the whole text, those in
// its strings and comments, as its grammar reads them, left out, as VS
// Code's bracket pairs leave them.

/// A bracket of a line: where it stands in the line, in UTF-16 code units,
/// how deep it stands, from 0, the pair it's of, and whether it opens. One
/// that closes no bracket has no depth, and one that's never closed no
/// pair.
@immutable
class CodeBracket {
  const CodeBracket(this.offset, {required this.opens, this.depth, this.pair});

  final int offset;
  final bool opens;
  final int? depth;

  /// Its pair, by its index in [CodeBrackets.pairs].
  final int? pair;

  @override
  bool operator ==(Object other) =>
      other is CodeBracket &&
      other.offset == offset &&
      other.opens == opens &&
      other.depth == depth &&
      other.pair == pair;

  @override
  int get hashCode => Object.hash(offset, opens, depth, pair);
}

/// A bracket and the one that closes it: each one's line, from 1, and where
/// it stands in it, and how deep they stand.
typedef CodeBracketPair = ({
  int openLine,
  int open,
  int closeLine,
  int close,
  int depth,
});

/// A block's guide down a line between its brackets' (round 4's `.gd`): the
/// column its opening line starts its words at, and its brackets' depth.
typedef CodeGuide = ({int column, int depth, int pair});

/// How many colours brackets cycle through by their depth, as VS Code's.
const bracketColours = 3;

/// A text's brackets, by its lines' numbers from 1, and their pairs.
class CodeBrackets {
  CodeBrackets._(this._lines, this.pairs, this._indents);

  /// None read: every line draws its brackets plain.
  static final none = CodeBrackets._(const {}, const [], const []);

  final Map<int, List<CodeBracket>> _lines;

  /// Every pair, in the order their opening brackets stand.
  final List<CodeBracketPair> pairs;

  /// Where each line starts its words, by its number less one; none for a
  /// line of none.
  final List<int?> _indents;

  /// The guides of each line, as last worked out, and of each line with a
  /// block left out.
  final _guides = <int, List<CodeGuide>>{};
  final _guidesWithout = <(int, int), List<CodeGuide>>{};

  /// The columns of the guides of the cursor's blocks, as last worked out.
  final _blockColumns = <int, int>{};

  /// The brackets of line [line], in order along it; none for none.
  List<CodeBracket> on(int line) => _lines[line] ?? const [];

  /// The innermost pair whose brackets hold the place [offset] of line
  /// [line] between them, a caret after its opening bracket and up to its
  /// closing one's; none for none.
  int? around(int line, int offset) => _innermost(
    (pair) =>
        _before(pair.openLine, pair.open, line, offset) &&
        !_before(pair.closeLine, pair.close, line, offset),
  );

  /// The innermost pair holding [offset] of line [line], as [around], whose
  /// brackets stand on lines apart: the block whose guide takes their colour.
  int? blockAround(int line, int offset) => _innermost(
    (pair) =>
        pair.openLine < pair.closeLine &&
        _before(pair.openLine, pair.open, line, offset) &&
        !_before(pair.closeLine, pair.close, line, offset),
  );

  int? _innermost(bool Function(CodeBracketPair pair) holds) {
    // The pairs stand in their opening brackets' order, so the last that
    // holds it opened last, inside the others.
    for (var at = pairs.length - 1; at >= 0; at--) {
      if (holds(pairs[at])) return at;
    }
    return null;
  }

  /// Whether the bracket at [offset] of [line] stands before the caret at
  /// [caret] of [caretLine].
  static bool _before(int line, int offset, int caretLine, int caret) =>
      line < caretLine || (line == caretLine && offset < caret);

  /// The column the guide of pair [pair] stands at: where its opening line
  /// starts its words.
  int columnOf(int pair) => _indents[pairs[pair].openLine - 1]!;

  /// The column the guide of pair [pair] stands at as the cursor's block's
  /// (A355), as VS Code stands its bracket pair's (`getLinesBracketGuides`):
  /// the least of its opening bracket's column, its closing one's, and
  /// where each line after its opening one starts its words, up to its
  /// closing one, those of none left out.
  int blockColumnOf(int pair) => _blockColumns[pair] ??= () {
    final of = pairs[pair];
    var column = math.min(of.open, of.close);
    for (var line = of.openLine + 1; line <= of.closeLine; line++) {
      if (_indents[line - 1] case final indent? when indent < column) {
        column = indent;
      }
    }
    return column;
  }();

  /// Whether words stand before pair [pair]'s closing bracket on its line.
  bool closesAfterWords(int pair) {
    final of = pairs[pair];
    return _indents[of.closeLine - 1]! < of.close;
  }

  /// The guides down line [line]: one for each column a block between its
  /// brackets' lines starts its opening line at, the innermost block's at
  /// each, in the columns' order; with block [without] left out, so a block
  /// around it at its column stands for it there (A355).
  List<CodeGuide> guidesOn(int line, {int? without}) {
    final all = _guides[line] ??= _guidesOn(line, null);
    if (without == null || !all.any((guide) => guide.pair == without)) {
      return all;
    }
    return _guidesWithout[(line, without)] ??= _guidesOn(line, without);
  }

  List<CodeGuide> _guidesOn(int line, int? without) {
    final byColumn = <int, CodeGuide>{};
    for (final (at, pair) in pairs.indexed) {
      if (pair.openLine >= line) break;
      if (pair.closeLine <= line || at == without) continue;
      final column = columnOf(at);
      // Those opened later are inside those before them.
      byColumn[column] = (column: column, depth: pair.depth, pair: at);
    }
    return [...byColumn.values]..sort((a, b) => a.column.compareTo(b.column));
  }
}

/// The brackets of a text's [lines], each line's [tokens] as its grammar
/// reads them by its number from 1: those its strings, comments and
/// regular expressions hold aren't code, and are left out.
CodeBrackets bracketsOf(List<String> lines, CodeTokens tokens) {
  final on = <int, List<CodeBracket>>{};
  final pairs = <CodeBracketPair>[];
  // What stands open, innermost last: its line, where it is in it, its
  // depth and where its bracket stands in its line's list.
  final open = <({int line, int offset, int char, int index})>[];
  final indents = <int?>[];
  for (final (at, text) in lines.indexed) {
    final number = at + 1;
    indents.add(_indentOf(text));
    final apart = [
      for (final token in tokens[number] ?? const <CodeToken>[])
        if (_notCode(token.kind)) token,
    ];
    var token = 0;
    List<CodeBracket>? brackets;
    for (var offset = 0; offset < text.length; offset++) {
      final char = text.codeUnitAt(offset);
      final opens = _opens(char);
      if (!opens && !_closes(char)) continue;
      while (token < apart.length && apart[token].end <= offset) {
        token++;
      }
      if (token < apart.length && apart[token].holds(offset)) continue;
      brackets ??= on[number] = [];
      if (opens) {
        open.add((
          line: number,
          offset: offset,
          char: char,
          index: brackets.length,
        ));
        brackets.add(CodeBracket(offset, opens: true, depth: open.length - 1));
        continue;
      }
      // A closing bracket closes the innermost one open, when it's of its
      // kind; any other closes nothing, and what stands open stays.
      final matched = open.isNotEmpty && open.last.char == _openerOf(char)
          ? open.length - 1
          : -1;
      if (matched < 0) {
        brackets.add(CodeBracket(offset, opens: false));
        continue;
      }
      final opener = open.removeLast();
      final pair = pairs.length;
      pairs.add((
        openLine: opener.line,
        open: opener.offset,
        closeLine: number,
        close: offset,
        depth: matched,
      ));
      final openBrackets = on[opener.line]!;
      openBrackets[opener.index] = CodeBracket(
        opener.offset,
        opens: true,
        depth: matched,
        pair: pair,
      );
      brackets.add(
        CodeBracket(offset, opens: false, depth: matched, pair: pair),
      );
    }
  }
  // In their opening brackets' order, which [CodeBrackets.around] reads.
  final ordered = [...pairs.indexed]
    ..sort((a, b) {
      final line = a.$2.openLine.compareTo(b.$2.openLine);
      return line != 0 ? line : a.$2.open.compareTo(b.$2.open);
    });
  final index = {for (final (to, (from, _)) in ordered.indexed) from: to};
  return CodeBrackets._(
    {
      for (final MapEntry(:key, :value) in on.entries)
        key: [
          for (final bracket in value)
            CodeBracket(
              bracket.offset,
              opens: bracket.opens,
              depth: bracket.depth,
              pair: bracket.pair == null ? null : index[bracket.pair],
            ),
        ],
    },
    [for (final (_, pair) in ordered) pair],
    indents,
  );
}

bool _notCode(CodeKind kind) => switch (kind) {
  CodeKind.string ||
  CodeKind.comment ||
  CodeKind.regexp ||
  CodeKind.escape => true,
  _ => false,
};

const _round = 0x28, _square = 0x5B, _curly = 0x7B;

bool _opens(int char) => char == _round || char == _square || char == _curly;
bool _closes(int char) => char == 0x29 || char == 0x5D || char == 0x7D;

int _openerOf(int char) => switch (char) {
  0x29 => _round,
  0x5D => _square,
  _ => _curly,
};

/// Where [text] starts its words, past its leading spaces and tabs; none
/// for a line of none.
int? _indentOf(String text) {
  var at = 0;
  while (at < text.length &&
      (text.codeUnitAt(at) == 0x20 || text.codeUnitAt(at) == 0x09)) {
    at++;
  }
  return at < text.length ? at : null;
}
