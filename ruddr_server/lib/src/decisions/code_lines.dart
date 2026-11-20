import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../generated/protocol.dart';
import 'decision_markdown.dart';

/// The lines of [block]'s code references ([codeReferencesOf]) as the
/// files in [folder] have them now, the folder of the chat that writes the
/// block, in the references' order. A reference is `path:N` or `path:N-M`,
/// its path relative to [folder] or absolute; one that leaves [folder],
/// through `..`, an absolute path elsewhere or a link out, one of no file
/// there, one with no lines, and one whose first line is past its file's
/// end get none, and show their path and lines only. Lines past the file's
/// end are cut there.
Future<List<DecisionCode>> codeLinesOf(
  DecisionBlock block,
  String folder,
) async => [
  for (final reference in codeReferencesOf(block.text))
    if (await _linesOf(reference, folder) case (final first, final lines))
      DecisionCode(
        block: block.id,
        reference: reference,
        firstLine: first,
        lines: lines,
      ),
];

/// [text]'s lines, its last newline ending its last line: a review's
/// file's, and Files' (S132).
List<String> linesIn(String text) {
  final lines = text.split('\n');
  if (text.endsWith('\n')) lines.removeLast();
  return lines;
}

/// The most lines [linesShown] shows.
const shownLines = 20;

/// [lines], the first numbered [first], as an agent is shown the lines a
/// note is on, after its words (S115): an empty line, then a line each,
/// numbered, at most [shownLines], then how many more.
String linesShown(int first, List<String> lines) => [
  '',
  for (final (at, line) in lines.take(shownLines).indexed)
    '  ${first + at} | $line',
  if (lines.length > shownLines) '  … ${lines.length - shownLines} more lines',
].join('\n');

/// A reference's lines: `N`, or `N-M` with a hyphen or an en dash.
final _range = RegExp(r'^([1-9][0-9]*)(?:[-–]([1-9][0-9]*))?$');

/// The file and lines [reference] names, `path:N` or `path:N-M`, a hyphen
/// or an en dash between its lines, each part trimmed: a decision's code
/// reference, and a review's note on lines (S115); null for one that
/// names no file's lines, or whose lines end before they start.
({String path, int first, int last})? fileLinesOf(String reference) {
  final colon = reference.lastIndexOf(':');
  if (colon <= 0) return null;
  final range = _range.firstMatch(reference.substring(colon + 1).trim());
  if (range == null) return null;
  final first = int.parse(range[1]!);
  final last = int.parse(range[2] ?? range[1]!);
  if (last < first) return null;
  final path = reference.substring(0, colon).trim();
  if (path.isEmpty) return null;
  return (path: path, first: first, last: last);
}

/// [reference]'s first line's number and its lines, as the file in
/// [folder] has them; null when it gets none ([codeLinesOf]).
Future<(int, List<String>)?> _linesOf(String reference, String folder) async {
  final named = fileLinesOf(reference);
  if (named == null) return null;
  final (:path, :first, :last) = named;
  final String root;
  final String file;
  try {
    root = await Directory(folder).resolveSymbolicLinks();
    file = await File(
      path.startsWith('/') ? path : '$folder/$path',
    ).resolveSymbolicLinks();
    if (!file.startsWith('$root/') || !await FileSystemEntity.isFile(file)) {
      return null;
    }
    final lines = const LineSplitter().convert(
      utf8.decode(await File(file).readAsBytes(), allowMalformed: true),
    );
    if (first > lines.length) return null;
    return (first, lines.sublist(first - 1, min(last, lines.length)));
  } on FileSystemException {
    return null;
  }
}
