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
// nothing of the server's beyond the paths' reading, so it starts in a
// second where ci_parts.dart, with the analyzer and the land system, took
// a minute and a half.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ruddr_server/src/units/part_paths.dart';

import 'ci_part_tests.dart';

/// The filters' file, from the repository's root.
const ciPartsFile = 'tool/ci/parts.txt';

/// The fewest machines the app's tests take, whatever else a change touches
/// (S734): beside the server's they had 29 to 31, on which a process took
/// two batches, and compiled the app for each.
const ciAppMachines = 39;

/// How many of the app's test files a machine runs with the app compiled
/// once a process: the 4 processes tool/ci/app.sh runs on GitHub's public
/// runner, each a batch of the 10 files it holds at most (its `most`).
const ciAppFilesAMachine = 4 * 10;

/// The CI's jobs, by their names in the workflow, each with the parts whose
/// change starts it, and how many machines it takes then (L516); null for
/// the app's tests, whose files say how many ([ciJobsFor]). All of them
/// take 56 of the 60 the organization's plan, GitHub's Team, runs at once
/// (L541); the project job and the last, checks, run alone, before the
/// others and after them.
const ciJobs = <({String name, List<String> parts, int? machines})>[
  (name: 'analysis', parts: ['app', 'server'], machines: 1),
  (name: 'client', parts: ['client', 'generated', 'wire'], machines: 1),
  (name: 'server', parts: ['server'], machines: 8),
  (name: 'hc', parts: ['server'], machines: 1),
  (name: 'units', parts: ['units'], machines: 6),
  (name: 'app', parts: ['app'], machines: null),
];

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

/// How many machines each of [ciJobs] takes, by its name, in their order,
/// for the parts [touched] gives ([ciPartsTouched]) of [root]'s repository:
/// its own, once one of its parts is touched, else 0. The app's tests take
/// [ciAppMachines], and more once its files need them for each process to
/// take one batch, so that it compiles the app once (S734).
///
/// Throws [FileSystemException] when the app's tests can't be listed.
Map<String, int> ciJobsFor(String root, List<(String, bool)> touched) {
  final parts = {
    for (final (name, touches) in touched)
      if (touches) name,
  };
  bool started(List<String> each) => each.any(parts.contains);
  int byFiles(String part) => max(
    ciAppMachines,
    (ciPartFilesIn(root, part).length / ciAppFilesAMachine).ceil(),
  );
  return {
    for (final job in ciJobs)
      job.name: !started(job.parts) ? 0 : job.machines ?? byFiles(job.name),
  };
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
