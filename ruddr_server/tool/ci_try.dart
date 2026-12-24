// A member's tests on GitHub's machines, before its unit is handed in (S675;
// .github/workflows/try.yml): what each machine runs, and what they came to.
//
//   git log -1 --format=%B | dart run tool/ci_try.dart deal
//   dart run tool/ci_try.dart result <deal's file> <reports' folder>
//
// Run it from ruddr_server. The server deals a try as it's asked, by the same
// code (try_deal.dart), and the branch's last commit holds the deal (S733).
// `deal` deals one that came with none, as from a server before that: what's
// asked is that commit's message ([TryAsked]), its title, a blank line, how
// many machines it may take, and the test files and folders, a line each:
//
//   try: app-implementer 12
//
//   machines 20
//   ruddr_server/test/units/land_pull_test.dart
//   ruddr_flutter/test/shell
//
// `deal` prints on one line what its machines run ([tryDeal]): its `jobs`,
// as the workflow's matrix reads them, and `left`, the test files asked for
// that they can't run and leave out, each with why, named by itself or in a
// folder: by its tag, as it runs on another system alone (@TestOn), as a
// Mac's (L563), or as it's in no package's tests (L575). A file no part of
// the checks runs is dealt too, by its package's (S686), and the server's
// tests that start hc's core have a machine of their own, as in a land
// (S704). For a path that isn't there or holds no test, and when they can
// run none of the files, it prints each with why instead, a line each, and
// exits 1.
//
// `result` prints what they came to ([tryResult]), as JSON, from the reports
// tool/ci/flakes.sh wrote, each job's in <reports' folder>/<job's folder>.
// <deal's file> holds what `deal` printed, or the commit's message that holds
// the deal.
//
// Both start as `dart tool/ci_try.dart` too, with no `run`, which runs none
// of the server's build hooks first: neither needs them.
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/ci_deal.dart';
import 'package:ruddr_server/src/units/try_deal.dart';

import 'ci_flakes.dart';

/// What test files say of where they run ([TestFilesRead]), as
/// tool/test_batches.dart reads them, run apart: its analyzer takes some 10
/// seconds to start, which a try with none to read never waits for.
({Map<String, String> notRun, List<String> hc}) readByBatches(
  String root,
  String package,
  List<String> files,
) {
  final read = Process.runSync('dart', [
    '${Directory.current.path}/tool/test_batches.dart',
    '--not-run',
    tryMachinesRun,
    if (package == hcTests.package) ...['--apart', hcTests.tag, hcTests.but],
    ...files,
  ], workingDirectory: '$root/$package');
  if (read.exitCode != 0) {
    throw FlakesException('${read.stderr}'.trim());
  }
  final lines = [
    for (final line in const LineSplitter().convert('${read.stdout}'))
      line.split('\t'),
  ];
  return (
    notRun: {
      for (final line in lines)
        if (line case [final file, final why]) file: why,
    },
    hc: [
      for (final line in lines)
        if (line case [final file]) file,
    ],
  );
}

/// What the runs of [deal]'s jobs came to, from their reports in [reports],
/// as tool/ci/flakes.sh wrote them, for Ruddr's mail to the member:
///
/// - `passed`: whether each run ended with every test passing;
/// - `tests`: how many ran;
/// - `failed`: each test that failed, its `file` from the repository's
///   root, its `name`, and its own `words`;
/// - `unfinished`: each machine whose run didn't end, as one GitHub lost;
/// - `outside`: each run that failed with no test of it failing, its
///   `machine` and its `why`, as one whose tests didn't compile;
/// - `left`: each test file asked for that the deal left out, with why
///   (S686; L563).
Map<String, Object?> tryResult(TryDeal deal, Directory reports) {
  final jobs = deal.jobs;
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
      if (run.exit != _ranNone || !_isAllHcs(run, jobs))
        {
          'machine': flakeFolder(run.job),
          'why': switch (run.exit) {
            _ when stoppedAtLimit(run) => 'stopped after ${run.seconds} s',
            _ranNone => 'it ran none of its tests',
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
    'left': deal.left,
  };
}

/// dart test's exit for a run that left out each of its tests.
const _ranNone = 79;

/// Whether hc's machines, of [jobs], were dealt each file of [run] too: one
/// that ran no test then has none but those that start hc's core, which its
/// part's script leaves to them (S721). A file is dealt to both by the tags
/// it's read to have, which can't tell whether it has any other test.
bool _isAllHcs(FlakeRun run, List<FlakeJob> jobs) {
  Iterable<String> filesIn(FlakeJob job) =>
      tryFilesOf(job).map((file) => '${job.from}/$file');
  final hcs = {
    for (final job in jobs)
      if (job.part == hcTests.part) ...filesIn(job),
  };
  return run.job.part != hcTests.part && hcs.containsAll(filesIn(run.job));
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['deal']:
      try {
        final message = await stdin.transform(utf8.decoder).join();
        final deal = tryDeal(
          Directory.current.parent.path,
          tryAskedIn(message),
          read: readByBatches,
        );
        stdout.writeln(tryDealLine(deal));
      } on FlakesException catch (error) {
        stdout.writeln(error);
        exitCode = 1;
      }
    case ['result', final deal, final reports]:
      stdout.writeln(
        jsonEncode(
          tryResult(
            tryDealOf(File(deal).readAsStringSync()),
            Directory(reports),
          ),
        ),
      );
    default:
      stderr.writeln('usage: ci_try.dart deal | result <deal> <reports>');
      exit(64);
  }
}
