import 'dart:convert';
import 'dart:io';

import 'landing.dart' show Landing;

/// The artifact a try's run on GitHub leaves (S675; S679;
/// `.github/workflows/try.yml`): [tryResultFile], what it came to, or
/// [tryRefusedFile], why it ran nothing, and in `machines/<machine>/` what
/// each of its machines left, its output as [tryOutputFile].
const tryArtifact = 'try-result';

/// What a try came to, as `ruddr_server/tool/ci_try.dart`'s `tryResult`
/// gives it.
const tryResultFile = 'result.json';

/// Why a try ran nothing, as its deal said it.
const tryRefusedFile = 'refused.txt';

/// One of a try's machines' output, in its folder.
const tryOutputFile = 'output.txt';

/// How many lines of its failures a try's mail carries at most (S679), and
/// how many of each: the rest is in its report.
const tryMailLines = 120;
const tryFailureLines = 25;

/// How long a line of it is at most, as a matcher prints a long value whole
/// on one: the rest of it is in the report too.
const tryLineChars = 300;

/// How many of its last lines a machine whose run failed with no test
/// failing gives, as one whose tests didn't compile.
const _machineLines = 15;

/// What the try whose report is in [folder] came to, as its member is told
/// (S679): `passed · 214 tests`, or `failed · 2 of 214 tests`, the tests
/// that failed under it, each its file, its name and its own lines, then
/// each machine whose run didn't end or failed with no test failing; or why
/// it ran nothing. [where] says where the report is, on its first line. No
/// line is longer than [tryLineChars].
Future<String> tryWords(String folder, {required String where}) async => [
  for (final line in await _wordsIn(folder, where))
    line.length <= tryLineChars
        ? line
        : '${line.substring(0, tryLineChars - 1)}…',
].join('\n');

/// [tryWords]' lines, each as long as it is.
Future<List<String>> _wordsIn(String folder, String where) async {
  final refused = File('$folder/$tryRefusedFile');
  if (await refused.exists()) {
    final words = (await refused.readAsString()).trim();
    return const LineSplitter()
        .convert('ran nothing: $words')
        .take(tryFailureLines)
        .toList();
  }
  final Object? json;
  try {
    json = jsonDecode(await File('$folder/$tryResultFile').readAsString());
  } on FileSystemException {
    return ['ended with no result in its report · $where'];
  } on FormatException {
    return ['ended with a result that can\'t be read · $where'];
  }
  if (json case {
    'passed': final bool passed,
    'tests': final int tests,
    'failed': final List<Object?> failed,
    'unfinished': final List<Object?> unfinished,
    'outside': final List<Object?> outside,
  }) {
    if (passed) return ['passed · ${_tests(tests)} · $where'];
    final blocks = [
      for (final test in failed)
        if (test case {
          'file': final String file,
          'name': final String name,
          'words': final String words,
        })
          ['$file · $name', ..._indented(words, tryFailureLines)],
      for (final machine in unfinished)
        ['$machine didn\'t end: GitHub lost it, or it ran past its time'],
      for (final run in outside)
        if (run case {'machine': final String machine, 'why': final String why})
          [
            '$machine: $why, no test of it failing',
            ..._indented(
              await Landing.lastLines(
                '$folder/machines/$machine/$tryOutputFile',
                _machineLines,
              ),
              _machineLines,
            ),
          ],
    ];
    final ended = failed.isEmpty
        ? 'failed · ${_tests(tests)} ran, none failing'
        : 'failed · ${failed.length} of ${_tests(tests)}';
    return ['$ended · $where', ..._fitted(blocks)];
  }
  return ['ended with a result that can\'t be read · $where'];
}

String _tests(int count) => '$count test${count == 1 ? '' : 's'}';

/// [words]' first [most] lines, two spaces before each.
List<String> _indented(String words, int most) {
  final lines = const LineSplitter().convert(words.trim());
  return [
    for (final line in lines.take(most)) '  $line',
    if (lines.length > most) '  … ${lines.length - most} more lines',
  ];
}

/// [blocks]' lines while they stay within [tryMailLines], the first
/// whatever it takes, then how many it leaves out.
List<String> _fitted(List<List<String>> blocks) {
  final lines = <String>[];
  for (final (at, block) in blocks.indexed) {
    if (at > 0 && lines.length + block.length > tryMailLines) {
      return [...lines, 'and ${blocks.length - at} more, in its report'];
    }
    lines.addAll(block);
  }
  return lines;
}
