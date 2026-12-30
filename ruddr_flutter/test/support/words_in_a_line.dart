import 'dart:io';

// The guard on what stands among words (L711): a piece in a line is an
// AmongWords, whose own words grow with the line's once. Under Flutter's own
// WidgetSpan they grow twice.

/// The file that makes [AmongWords] of Flutter's own.
const _amongWords = 'lib/src/widgets/among_words.dart';

/// A comment, to the end of its line.
final _comment = RegExp(r'//[^\n]*');

/// One of Flutter's own, but one that's room alone, which has no words,
/// wherever it stands in its line.
final _plain = RegExp(
  r'(?<!\w)WidgetSpan\('
  r'(?!\s*(?:alignment:\s*PlaceholderAlignment\.\w+,\s*)?'
  r'child:\s*SizedBox(?:\.shrink\(\)|\((?:width|height): \d+\))\s*,?\s*\))',
);

/// The lines of [source], from the file at [path], that put a piece among
/// words with Flutter's own `WidgetSpan`, as `path:line: the line`; comments
/// read as none.
List<String> plainPiecesIn(String path, String source) {
  final code = source.replaceAllMapped(
    _comment,
    (comment) => ' ' * comment.group(0)!.length,
  );
  final lines = source.split('\n');
  return [
    for (final found in _plain.allMatches(code))
      switch ('\n'.allMatches(code.substring(0, found.start)).length) {
        final at => '$path:${at + 1}: ${lines[at].trim()}',
      },
  ];
}

/// The lines of the app's code in `lib` that do, as [plainPiecesIn] reads
/// them.
List<String> plainPiecesInLib() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart') && file.path != _amongWords)
      ...plainPiecesIn(file.path, file.readAsStringSync()),
];
