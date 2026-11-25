import '../generated/protocol.dart';
import '../languages/language_server.dart';

/// [symbols], as a language's server gives them, as the app reads them
/// (S198): each with its spans' lines from 1, and those it holds.
List<ReviewSymbol> reviewSymbolsOf(List<CodeSymbol> symbols) => [
  for (final symbol in symbols)
    ReviewSymbol(
      name: symbol.name,
      kind: symbol.kind,
      line: symbol.range.start.line + 1,
      start: symbol.range.start.character,
      endLine: symbol.range.end.line + 1,
      end: symbol.range.end.character,
      nameLine: symbol.selection.start.line + 1,
      nameStart: symbol.selection.start.character,
      nameLength: _lengthOf(symbol.selection),
      children: reviewSymbolsOf(symbol.children),
    ),
];

/// [places], as a language's server marks them, as the app boxes them
/// (S198): each by its line's number from 1.
List<ReviewSymbolPlace> reviewSymbolPlacesOf(List<CodeHighlight> places) => [
  for (final (:range, :use) in places)
    ReviewSymbolPlace(
      line: range.start.line + 1,
      start: range.start.character,
      length: _lengthOf(range),
      use: switch (use) {
        CodeUse.read => ReviewSymbolUse.read,
        CodeUse.write => ReviewSymbolUse.write,
        CodeUse.text => ReviewSymbolUse.text,
      },
    ),
];

/// The parts of [lacks] on the wire, in [CodePart]'s order (S198); none
/// for none.
List<ReviewCodePart>? reviewPartsOf(Set<CodePart> lacks) => lacks.isEmpty
    ? null
    : [
        for (final part in CodePart.values)
          if (lacks.contains(part))
            switch (part) {
              CodePart.symbols => ReviewCodePart.symbols,
              CodePart.places => ReviewCodePart.places,
            },
      ];

/// How long [range] is on its line; 0 for one that runs on to another.
int _lengthOf(CodeRange range) => range.end.line == range.start.line
    ? range.end.character - range.start.character
    : 0;

/// [found] the closest to [words] first (S198; Go to): named [words],
/// case aside, then starting with them, then holding them, then the rest,
/// as their servers matched them, the order they came in kept among each,
/// each by its name as [nameOf] gives it.
List<T> closestSymbols<T>(
  List<T> found,
  String words,
  String Function(T each) nameOf,
) {
  final asked = words.toLowerCase();
  int rankOf(T each) {
    final name = nameOf(each).toLowerCase();
    return name == asked
        ? 0
        : name.startsWith(asked)
        ? 1
        : name.contains(asked)
        ? 2
        : 3;
  }

  final ranked = [
    for (final (order, each) in found.indexed) (rankOf(each), order, each),
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final (_, _, each) in ranked) each];
}

/// Whether [uri], a document's, is a file in [folder] or under it.
bool inFolder(String uri, String folder) {
  final parsed = Uri.tryParse(uri);
  return parsed != null &&
      parsed.isScheme('file') &&
      parsed.toFilePath().startsWith('$folder/');
}
