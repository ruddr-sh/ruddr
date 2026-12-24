// A member's tests on GitHub's machines, before its unit is handed in (S675;
// .github/workflows/try.yml): what each machine runs, and what they came to.
//
//   git log -1 --format=%B | dart run tool/ci_try.dart deal
//   dart run tool/ci_try.dart result <deal's file> <reports' folder>
//
// Run it from ruddr_server. What's asked is the message of the branch's
// last commit ([TryAsked]): its title, a blank line, how many machines it
// may take, and the test files and folders, a line each:
//
//   try: app-implementer 12
//
//   machines 20
//   ruddr_server/test/units/land_pull_test.dart
//   ruddr_flutter/test/shell
//
// `deal` prints its jobs on one line, as the workflow's matrix reads them
// ([tryJobs]). For what no part runs, it prints why instead, and exits 1.
//
// `result` prints what they came to ([tryResult]), as JSON, from the reports
// tool/ci/flakes.sh wrote, each job's in <reports' folder>/<job's folder>.
// <deal's file> holds what `deal` printed.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'ci_flakes.dart';
import 'ci_part_tests.dart';
import 'ci_touched.dart';

/// The part a try runs tool/test's tests as, which no part of the checks
/// runs: tool/ci/flakes.sh's name for them.
const _tool = 'tool';

/// What a try asks: at most how many [machines], and its [paths], test files
/// and folders from the repository's root.
typedef TryAsked = ({int machines, List<String> paths});

/// What the commit's message [message] asks ([TryAsked]).
///
/// Throws [FlakesException] for one that names no machines, or no path.
TryAsked tryAskedIn(String message) {
  final lines = [
    for (final line in const LineSplitter().convert(message).skip(1))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final machines = lines.isEmpty
      ? null
      : int.tryParse(
          RegExp(r'^machines (\d+)$').firstMatch(lines.first)?[1] ?? '',
        );
  if (machines == null || machines < 1 || lines.length < 2) {
    throw FlakesException(
      'its commit\'s message asks for no tests: after its title, `machines '
      '<n>`, then a test file or folder a line',
    );
  }
  return (machines: machines, paths: lines.sublist(1));
}

/// The jobs of [asked] in the repository at [root], each a machine with one
/// run: its share of its part's files, dealt in turn, as many a machine as a
/// check gives it ([ciJobsFor]), so it ends about when a check's job does. Past [TryAsked.machines], the part with the most takes
/// fewer.
///
/// Throws [FlakesException] for a path no part runs, a folder with no tests,
/// and more parts than machines; [FileSystemException] when the CI's files
/// can't be read.
List<FlakeJob> tryJobs(String root, TryAsked asked) {
  final tests = {
    ...ciPartTestsIn(root),
    if (Directory('$root/tool/test').existsSync()) _tool: ['tool/test/'],
  };
  final files = ciFilesByPart(root, tests, [
    for (final path in asked.paths) ..._filesAt(root, tests, path),
  ]);
  final machines = {
    for (final MapEntry(key: part, value: files) in files.entries)
      part: _machinesOf(root, part, tests[part]!, files.length),
  };
  if (machines.length > asked.machines) {
    throw FlakesException(
      'its tests are of ${machines.length} parts, a machine each at least, '
      'and it may take ${asked.machines}',
    );
  }
  while (machines.values.fold(0, (sum, each) => sum + each) > asked.machines) {
    final most = machines.values.reduce(max);
    final part = machines.keys.firstWhere((part) => machines[part] == most);
    machines[part] = most - 1;
  }
  final setups = ciSetupsIn(root);
  return [
    for (final MapEntry(key: part, value: count) in machines.entries)
      for (var place = 1; place <= count; place++)
        (
          part: part,
          place: place,
          from: tests[part]!.first.split('/').first,
          // The project job's setup has the tool's packages.
          needs: setups[part]?.needs ?? '',
          packages: setups[part == _tool ? 'project' : part]?.packages ?? '',
          runs: [
            'files:${[for (var at = place - 1; at < files[part]!.length; at += count) files[part]![at]].join(',')}',
          ],
        ),
  ];
}

/// The test files at [path], a file or a folder of [root]'s: a folder's are
/// those the parts run ([tests]), so one that holds others too, as
/// ruddr_server/test does, runs what the parts would.
List<String> _filesAt(
  String root,
  Map<String, List<String>> tests,
  String path,
) {
  final named = path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  if (!Directory('$root/$named').existsSync()) return [named];
  final run = [
    for (final file in _testsIn(root, named))
      if (tests.values.any((part) => _runs(part, file))) file,
  ];
  if (run.isEmpty) {
    throw FlakesException('no part runs a test in $named');
  }
  return run;
}

/// Whether a part whose tests are [part] runs [file].
bool _runs(List<String> part, String file) => part.any(
  (each) => each.endsWith('/') ? file.startsWith(each) : file == each,
);

/// The test files in [folder], from [root], sorted.
List<String> _testsIn(String root, String folder) => [
  for (final entry in Directory('$root/$folder').listSync(recursive: true))
    if (entry is File && entry.path.endsWith('_test.dart'))
      entry.path.substring(root.length + 1),
]..sort();

/// How many machines [count] files of [part]'s take, whose tests are
/// [tests]: as many files a machine as a check of that part alone gives it.
int _machinesOf(String root, String part, List<String> tests, int count) {
  final check = part == _tool ? 1 : ciJobsFor([(part, true)])[part]!;
  final all = [
    for (final each in tests)
      if (each.endsWith('/'))
        ..._testsIn(root, each.substring(0, each.length - 1))
      else
        each,
  ].length;
  return min(count, (count * check / all).ceil());
}

/// What the runs of [jobs] came to, from their reports in [reports], as
/// tool/ci/flakes.sh wrote them, for Ruddr's mail to the member:
///
/// - `passed`: whether each run ended with every test passing;
/// - `tests`: how many ran;
/// - `failed`: each test that failed, its `file` from the repository's
///   root, its `name`, and its own `words`;
/// - `unfinished`: each machine whose run didn't end, as one GitHub lost;
/// - `outside`: each run that failed with no test of it failing, its
///   `machine` and its `why`, as one whose tests didn't compile.
Map<String, Object?> tryResult(List<FlakeJob> jobs, Directory reports) {
  final found = foundIn(jobs, reports);
  final failed = [
    for (final MapEntry(key: test, value: tally) in found.tallies.entries)
      if (tally.first case final first?)
        {'file': test.file, 'name': test.name, 'words': first.words},
  ];
  final unfinished = [
    for (final run in found.runs)
      if (run.exit == null) flakeFolder(run.job),
  ];
  final outside = [
    for (final run in found.outside)
      {
        'machine': flakeFolder(run.job),
        'why': switch (run.exit) {
          _ when stoppedAtLimit(run) => 'stopped after ${run.seconds} s',
          // dart test's exit for a run that left out each of its tests.
          79 => 'it ran none of its tests',
          final exit => 'it ended with exit $exit',
        },
      },
  ];
  return {
    'passed':
        jobs.isNotEmpty &&
        failed.isEmpty &&
        unfinished.isEmpty &&
        outside.isEmpty,
    'tests': found.tallies.values.where((tally) => tally.shown).length,
    'failed': failed,
    'unfinished': unfinished,
    'outside': outside,
  };
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['deal']:
      try {
        final message = await stdin.transform(utf8.decoder).join();
        final jobs = tryJobs(
          Directory.current.parent.path,
          tryAskedIn(message),
        );
        stdout.writeln(flakeMatrix(jobs));
      } on FlakesException catch (error) {
        stdout.writeln(error);
        exitCode = 1;
      }
    case ['result', final deal, final reports]:
      stdout.writeln(
        jsonEncode(
          tryResult(
            flakeJobsOf(File(deal).readAsStringSync()),
            Directory(reports),
          ),
        ),
      );
    default:
      stderr.writeln('usage: ci_try.dart deal | result <deal> <reports>');
      exit(64);
  }
}
