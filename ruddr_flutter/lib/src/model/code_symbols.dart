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
    final holding = level
        .where((symbol) => symbol.holds(line, column))
        .lastOrNull;
    if (holding == null) return around;
    around.add(holding);
    level = holding.children;
  }
}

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
