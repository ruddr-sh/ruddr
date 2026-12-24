import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'landing.dart' show JobStop, Landing;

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

/// How large a try's report is before its mail says so (L590).
const tryLargeReport = 50 * _mb;

const _mb = 1024 * 1024;

/// [bytes] as a try's mail says them: `187 MB`, `1 MB` at least.
String megabytes(int bytes) => '${max(1, (bytes / _mb).round())} MB';

/// How large the report in [folder] is, [bytes] to fetch, and what most of
/// what it holds is, for one over [tryLargeReport], so the next is smaller
/// (L590): `it's 187 MB to fetch, and holds 201 MB, 190 MB of it captures`;
/// null for a smaller one. What each machine left counts by its name in
/// that machine's folder, the machines' together.
Future<String?> trySize(String folder, int bytes) async {
  if (bytes <= tryLargeReport) return null;
  final byName = <String, int>{};
  await for (final entry in Directory(
    folder,
  ).list(recursive: true, followLinks: false)) {
    if (entry is! File) continue;
    final name = switch (entry.path.substring(folder.length + 1).split('/')) {
      ['machines', _, final left, ...] => left,
      [final first, ...] => first,
      _ => '',
    };
    byName[name] = (byName[name] ?? 0) + await entry.length();
  }
  final [largest, ...] = byName.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final all = byName.values.fold(0, (sum, each) => sum + each);
  return 'it\'s ${megabytes(bytes)} to fetch, and holds ${megabytes(all)}, '
      '${megabytes(largest.value)} of it ${largest.key}';
}

/// How many of its last lines a machine whose run failed with no test
/// failing gives, as one whose tests didn't compile.
const _machineLines = 15;

/// What the try whose report is in [folder] came to, as its member is told
/// (S679): `passed · 214 tests`, or `failed · 2 of 214 tests`, the tests
/// that failed under it, each its file, its name and its own lines, then
/// each machine whose run failed with no test failing, or didn't end: where
/// it failed, when [stops] has it, by its folder, as one whose setup did
/// (S694), or that GitHub lost it, or stopped it past its time; last,
/// the test files of the folders it asked for that no machine could run,
/// with why (S686); or why it ran nothing, a line each path it can't run.
/// [where] says where the report is, on its first line, or last, for more
/// such paths than the mail carries. No line is longer than [tryLineChars].
Future<String> tryWords(
  String folder, {
  required String where,
  Map<String, JobStop> stops = const {},
}) async => [
  for (final line in await _wordsIn(folder, where, stops))
    line.length <= tryLineChars
        ? line
        : '${line.substring(0, tryLineChars - 1)}…',
].join('\n');

/// [tryWords]' lines, each as long as it is.
Future<List<String>> _wordsIn(
  String folder,
  String where,
  Map<String, JobStop> stops,
) async {
  final refused = File('$folder/$tryRefusedFile');
  if (await refused.exists()) {
    final words = (await refused.readAsString()).trim();
    final lines = const LineSplitter().convert('ran nothing: $words');
    return [
      ..._fitted([
        for (final line in lines) [line],
        // Its deal, which is no machine, may never have got set up.
        if (stops['deal'] case final stop?) stopWords('deal', stop),
      ]),
      if (lines.length > tryMailLines) where,
    ];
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
    final left = _leftOut(json['left']);
    if (passed) return ['passed · ${_tests(tests)} · $where', ...left];
    final blocks = [
      for (final test in failed)
        if (test case {
          'file': final String file,
          'name': final String name,
          'words': final String words,
        })
          ['$file · $name', ..._indented(words, tryFailureLines)],
      for (final machine in unfinished)
        if (stops[machine] case final stop?)
          stopWords('$machine', stop)
        else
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
    return ['$ended · $where', ..._fitted(blocks), ...left];
  }
  return ['ended with a result that can\'t be read · $where'];
}

/// Where a try's job [name] failed, [stop], its step's last lines under it.
List<String> stopWords(String name, JobStop stop) => [
  '$name: ${stop.setup ? 'its setup' : 'it'} failed at ${stop.step}',
  ..._indented(
    stop.lines.skip(max(0, stop.lines.length - _machineLines)).join('\n'),
    _machineLines,
  ),
];

/// The lines for [left], the test files a try left out, each with why: a
/// line for each why, its files under it, a line each, so none is cut.
List<String> _leftOut(Object? left) {
  final byWhy = <String, List<String>>{};
  if (left is Map<String, Object?>) {
    for (final MapEntry(key: file, value: why) in left.entries) {
      byWhy.putIfAbsent('$why', () => []).add(file);
    }
  }
  return [
    for (final MapEntry(key: why, value: files) in byWhy.entries)
      ..._fitted([
        [
          'left out, as ${files.length == 1 ? 'it' : 'each'} $why:',
          '  ${files.first}',
        ],
        for (final file in files.skip(1)) ['  $file'],
      ]),
  ];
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
