import 'package:flutter/foundation.dart';

// A file's symbols and their places as its language's server reads them
// (S198; A152; review.md, *Round 4*: the path, then the symbols; the outer
// scopes stay; a cursor that reads): the tree the path bar names the
// symbols around the cursor from and the code keeps the scopes over its top
// line from, and where the cursor's symbol stands in its file.

/// Whether a symbol of [kind], as LSP numbers them, is a type's: a module,
/// a namespace, a class, an enum, an interface or a struct, whose mark is a
/// box with a bar across its top ([CodeSymbol.isType]; Go to's).
bool symbolKindIsType(int kind) => switch (kind) {
  2 || 3 || 5 || 10 || 11 || 23 => true,
  _ => false,
};

/// A symbol a file declares (`textDocument/documentSymbol`), with those it
/// holds: its whole span, from its first line to its last, from 1, and
/// where it starts and ends on them, and its name's place, where a symbol
/// goes to.
@immutable
class CodeSymbol {
  const CodeSymbol({
    required this.name,
    required this.kind,
    required this.line,
    required this.endLine,
    required this.nameLine,
    required this.nameStart,
    this.start = 0,
    this.end = 0,
    this.nameLength = 0,
    this.children = const [],
  });

  final String name;

  /// Its kind, as LSP numbers them: 5 a class, 6 a method, 12 a function…
  final int kind;
  final int line;
  final int start;
  final int endLine;
  final int end;
  final int nameLine;
  final int nameStart;
  final int nameLength;
  final List<CodeSymbol> children;

  /// Whether it holds line [number]; with [column], whether it holds that
  /// place of it, from where it starts on its first line to where it ends
  /// on its last, as two declared on one line each hold their own.
  bool holds(int number, [int? column]) {
    if (number < line || number > endLine) return false;
    if (column == null) return true;
    return (number > line || column >= start) &&
        (number < endLine || column <= end);
  }

  /// Whether it's a type, as a class, an interface, an enum or a struct,
  /// whose mark is a type's; else a function's, a method's or the rest's.
  bool get isType => symbolKindIsType(kind);

  @override
  bool operator ==(Object other) =>
      other is CodeSymbol &&
      other.name == name &&
      other.kind == kind &&
      other.line == line &&
      other.start == start &&
      other.endLine == endLine &&
      other.end == end &&
      other.nameLine == nameLine &&
      other.nameStart == nameStart &&
      other.nameLength == nameLength &&
      listEquals(other.children, children);

  @override
  int get hashCode => Object.hash(
    name,
    kind,
    line,
    start,
    endLine,
    end,
    nameLine,
    nameStart,
    Object.hashAll(children),
  );
}

/// The symbols of [symbols] holding line [line], the outermost first, each
/// inside the one before it; with [column], those holding that place of it,
/// as the cursor's ([CodeSymbol.holds]).
List<CodeSymbol> symbolsAround(
  List<CodeSymbol> symbols,
  int line, {
  int? column,
}) {
  final around = <CodeSymbol>[];
  var level = symbols;
  while (true) {
    final holding = _holdingIn(level, line, column);
    if (holding == null) return around;
    around.add(holding);
    level = holding.children;
  }
}

/// The last of [level]'s symbols holding line [line], with [column] that
/// place of it (A164): searched for among those opening on it or above it,
/// a level in order of their first lines, back from the last of them for
/// as long as any before reaches it; each in turn, a level out of order.
CodeSymbol? _holdingIn(List<CodeSymbol> level, int line, int? column) {
  final reach = _reachOf(level);
  if (reach == null) {
    return level.where((symbol) => symbol.holds(line, column)).lastOrNull;
  }
  var low = 0, high = level.length;
  while (low < high) {
    final middle = (low + high) ~/ 2;
    if (level[middle].line <= line) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  for (var at = low - 1; at >= 0 && reach[at] >= line; at--) {
    if (level[at].holds(line, column)) return level[at];
  }
  return null;
}

/// How far down [level]'s symbols reach, the furthest of those up to each,
/// in order, once worked out for each level; none for a level out of order
/// of their first lines, or with none.
Int32List? _reachOf(List<CodeSymbol> level) {
  if (level.isEmpty) return null;
  final kept = _reaches[level];
  if (kept != null) return kept.isEmpty ? null : kept;
  final reach = Int32List(level.length);
  var furthest = level.first.endLine;
  for (var at = 0; at < level.length; at++) {
    if (at > 0 && level[at].line < level[at - 1].line) {
      _reaches[level] = Int32List(0);
      return null;
    }
    if (level[at].endLine > furthest) furthest = level[at].endLine;
    reach[at] = furthest;
  }
  return _reaches[level] = reach;
}

/// Each level's reach once worked out; an empty one for a level out of
/// order.
final _reaches = Expando<Int32List>('symbols reach');

/// The symbol of [symbols], at any depth, whose name stands at [start] of
/// line [line]; none for none.
CodeSymbol? symbolNamedAt(List<CodeSymbol> symbols, int line, int start) {
  for (final symbol in symbols) {
    if (symbol.nameLine == line && symbol.nameStart == start) return symbol;
    if (symbolNamedAt(symbol.children, line, start) case final found?) {
      return found;
    }
  }
  return null;
}

/// The scope that lines [first] to [last] stand in, as a fold of them hides
/// it (review.md, *Round 6*'s *Under the pointer*): the innermost of
/// [symbols] holding every one of them; none for lines no symbol holds
/// whole.
CodeSymbol? scopeHolding(List<CodeSymbol> symbols, int first, int last) =>
    symbolsAround(
      symbols,
      first,
    ).where((symbol) => symbol.endLine >= last).lastOrNull;

/// The scopes kept over the code's top line, [line] (round 4's `.cv-stk`):
/// those of [symbols] holding it that open on a line above it, the
/// outermost first, the innermost [most] of them.
List<CodeSymbol> scopesOver(
  List<CodeSymbol> symbols,
  int line, {
  int most = 3,
}) {
  final opened = [
    for (final symbol in symbolsAround(symbols, line))
      if (symbol.line < line) symbol,
  ];
  return opened.length <= most ? opened : opened.sublist(opened.length - most);
}

/// The symbols beside [symbol] in [symbols], its own level's, [symbol]
/// among them; the file's top ones for one at its top, or none found.
List<CodeSymbol> siblingsOf(List<CodeSymbol> symbols, CodeSymbol symbol) {
  if (symbols.contains(symbol)) return symbols;
  for (final each in symbols) {
    if (siblingsOf(each.children, symbol) case final found
        when found.isNotEmpty) {
      return found;
    }
  }
  return const [];
}

/// What a file's language's server lacks of its code (S198), so that the
/// app asks it no more of that file.
enum CodePart { symbols, places }

/// A place of the symbol at the cursor in its file
/// (`textDocument/documentHighlight`): its line, from 1, where it starts in
/// it and how long it is, and whether it's written there, as an assignment
/// or a declaration with a value, its box darker.
typedef CodePlace = ({int line, int start, int length, bool write});
