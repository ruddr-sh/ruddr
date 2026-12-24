// Which of team.yaml's parts a pull request touches, and how many of
// GitHub's machines each of the CI's jobs takes for it (S399, L516;
// docs/features/lands.md, The checks on GitHub): by the land system's own
// reading of what a change changes and of a part's paths (part_paths.dart),
// and of the parts' paths in tool/ci/parts.txt, which
// ruddr_server/tool/ci_parts.dart writes.
//
//   dart run tool/ci_touched.dart <from> <to>
//   dart run tool/ci_touched.dart --all
//
// Run it from ruddr_server. It prints `<part>=true` or `<part>=false`, a
// line each, in tool/ci/parts.txt's order: whether what <from> to <to>
// changes in the repository touches the part, or, with --all, every part
// as touched, as a run by hand takes them. Then, for each of the CI's jobs
// ([ciJobs]), `<job>_jobs=<n>`, how many machines it takes, 0 for one that
// doesn't run, and `<job>_shards=[1,…,<n>]`, what its matrix deals them,
// as GitHub's step outputs take them. It exits 1, saying why, when the
// file or the change can't be read.
//
// It's the project job's, the first of every pull request's, and imports
// nothing of the server's beyond the paths' reading and the jobs' machines
// (ci_jobs.dart), so it starts in a second where ci_parts.dart, with the
// analyzer and the land system, took a minute and a half.
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/ci_jobs.dart';
import 'package:ruddr_server/src/units/part_paths.dart';

/// The filters' file, from the repository's root.
const ciPartsFile = 'tool/ci/parts.txt';

/// A change [ciPartsTouched] can't read, with git's words.
final class CiChangeException implements Exception {
  CiChangeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Each part [root]'s repository's filters' file holds, in its order, with
/// whether what [from] to [to] changes there touches it; each touched when
/// both are null, as a run by hand takes them.
///
/// Throws [FileSystemException] when the file can't be read, and
/// [CiChangeException] when the change can't.
Future<List<(String, bool)>> ciPartsTouched(
  String root, {
  String? from,
  String? to,
}) async {
  final parts = ciPartsIn(root);
  final List<String>? changed;
  if (from == null || to == null) {
    changed = null;
  } else {
    final diff = await Process.run('git', [
      '-C',
      root,
      ...changedArguments(from, to),
    ]);
    if (diff.exitCode != 0) {
      final words = '${diff.stderr}'.trim();
      throw CiChangeException(
        words.isEmpty ? '${diff.stdout}'.trim() : words,
      );
    }
    changed = changedIn('${diff.stdout}');
  }
  return [
    for (final (name, paths) in parts)
      (name, changed?.any((path) => partHas(paths, path)) ?? true),
  ];
}

/// Each part [root]'s repository's filters' file holds, in its order, with
/// its paths.
///
/// Throws [FileSystemException] when the file can't be read.
List<(String, List<String>)> ciPartsIn(String root) => [
  for (final line in File('$root/$ciPartsFile').readAsLinesSync())
    if (line.trim().isNotEmpty && !line.startsWith('#'))
      if (line.trim().split(RegExp(r'\s+')) case final words)
        (words.first, words.sublist(1)),
];

/// The lines the tool prints for [touched], of [root]'s repository: each
/// part's, then each job's machines and its matrix's shards.
List<String> ciTouchedLines(String root, List<(String, bool)> touched) => [
  for (final (name, touches) in touched) '$name=$touches',
  for (final MapEntry(key: job, value: machines) in ciJobsFor(
    root,
    touched,
  ).entries) ...[
    '${job}_jobs=$machines',
    '${job}_shards=${jsonEncode([for (var i = 1; i <= machines; i++) i])}',
  ],
];

Future<void> main(List<String> args) async {
  final all = args.length == 1 && args.single == '--all';
  if (!all && args.length != 2) {
    stderr.writeln('usage: ci_touched.dart <from> <to> | --all');
    exit(64);
  }
  final root = Directory.current.parent.path;
  final List<String> lines;
  try {
    lines = ciTouchedLines(
      root,
      await ciPartsTouched(
        root,
        from: all ? null : args[0],
        to: all ? null : args[1],
      ),
    );
  } on FileSystemException catch (error) {
    stderr.writeln(
      'ci_touched: ${error.path ?? ciPartsFile} can\'t be read: '
      '${error.message}',
    );
    exit(1);
  } on CiChangeException catch (error) {
    stderr.writeln(
      'ci_touched: what the change touches can\'t be read: $error',
    );
    exit(1);
  }
  lines.forEach(stdout.writeln);
}
