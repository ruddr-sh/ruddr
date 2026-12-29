// A part's tests as a job on GitHub runs them (S619; SPEC §19, *A check
// that fails on tests alone*): its job's, through the part's own script,
// and once more those that failed, in their company, by the steps a land's
// check runs here (land_steps.dart), so the rules are one: no second run
// for a test file the pull request adds or changes, for more than three
// failing files, nor for a run a kill ended.
//
//   dart ruddr_server/tool/ci_tests.dart <part> <shard> <total> [<from> <to>]
//
// tool/ci/tests.sh runs it, from the repository's root. <part> names the
// script, tool/ci/<part>.sh, which takes the job, then, for the tests that
// run again, their files: a part's, or that of a job of its own that a
// part's change starts, as hc's (S639); <from> and <to> are the two commits the pull
// request's changes stand between.
//
// It exits with the check's exit. When tests passed as they ran again, it
// writes each, its first failure and its first run's output into the
// folder FLAKES_DIR names (job_flakes.dart), for the land that waits on the
// run, and says them in the job's summary. The summary has too how the job
// spent its machine, the line of its script's first run that `spent: `
// starts, so a land's run on GitHub says how long each machine had nothing
// to run (S796). When they fail, it ends with each failing test's own lines,
// of both runs, folded as GitHub's reporter folds a failing test's, which is
// where a land reads what its unit's findings say (Landing.failedLog).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:ruddr_server/src/units/ci_jobs.dart';
import 'package:ruddr_server/src/units/job_flakes.dart';
import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:ruddr_server/src/units/part_paths.dart';

import 'ci_touched.dart' show ciPartsIn;

/// What the steps' lines are marked with, as a land's are with its key.
const _key = 'ci';

Future<void> main(List<String> args) async {
  if (args.length != 3 && args.length != 5) {
    stderr.writeln('usage: ci_tests.dart <part> <shard> <total> [<from> <to>]');
    exit(64);
  }
  final [part, shard, total, ...change] = args;
  final root = Directory.current.path;
  final step = (
    part: part,
    tests: true,
    command: 'tool/ci/$part.sh $shard $total',
    rerun: 'tool/ci/$part.sh 1 1 "\$@"',
    files: null,
    changed: change.isEmpty
        ? const <String>[]
        : await _changedTests(root, part, change.first, change.last),
    guard: null,
  );
  final check = await Process.start(
    '/bin/bash',
    [
      '-c',
      landStepsScript(_key, [step]),
    ],
    includeParentEnvironment: false,
    environment: jobStepsEnvironment(Platform.environment),
  );
  final output = BytesBuilder(copy: false);
  final (_, _, exitCode) = await (
    check.stdout.forEach((bytes) {
      stdout.add(bytes);
      output.add(bytes);
    }),
    check.stderr.forEach(stderr.add),
    check.exitCode,
  ).wait;
  final log = utf8.decode(output.takeBytes(), allowMalformed: true);
  final ran = LandStepsRan.read(log, _key);
  await _keepSpent(log);
  if (exitCode == 0) {
    await _keepFlakes(ran, part: part, job: '$part $shard of $total');
  } else {
    _failures(
      ran,
      withoutStepLines(log, _key),
      exitCode,
    ).forEach(stdout.writeln);
  }
  await stdout.flush();
  exit(exitCode);
}

/// The test files of [part]'s that [from] to [to] adds or changes, from
/// [root], the repository's root, as a land's step takes them; of the parts
/// whose change starts the job [part] names, when it names no part (S639).
Future<List<String>> _changedTests(
  String root,
  String part,
  String from,
  String to,
) async {
  final diff = await Process.run('git', [
    '-C',
    root,
    ...changedArguments(from, to),
  ]);
  if (diff.exitCode != 0) {
    stderr.writeln('ci_tests: git can\'t read what changed: ${diff.stderr}');
    exit(1);
  }
  final parts = ciPartsIn(root);
  final of = parts.any((each) => each.$1 == part)
      ? [part]
      : ciJobs.singleWhere((job) => job.name == part).parts;
  final paths = [
    for (final (name, paths) in parts)
      if (of.contains(name)) ...paths,
  ];
  return [
    for (final path in changedIn('${diff.stdout}'))
      if (path.endsWith('_test.dart') && partHas(paths, path)) path,
  ];
}

/// Keeps in the job's summary how it spent its machine (S796), as its script
/// says in [log] once its first run's tests ended.
Future<void> _keepSpent(String log) async {
  final spent = const LineSplitter()
      .convert(log)
      .where((line) => line.startsWith(_spent))
      .firstOrNull;
  final summary = Platform.environment[jobSummaryVariable];
  if (spent == null || summary == null) return;
  await File(summary).writeAsString(
    '${spent.substring(_spent.length)}\n\n',
    mode: FileMode.append,
  );
}

/// What the line in which a part's script says how it spent its machine
/// starts with.
const _spent = 'spent: ';

/// Keeps the tests of [ran] that passed as they ran again: in the folder of
/// the job's flakes, and in its summary, which names [job].
Future<void> _keepFlakes(
  LandStepsRan ran, {
  required String part,
  required String job,
}) async {
  final rerun = ran.reruns.where((rerun) => rerun.passed).firstOrNull;
  if (rerun == null) return;
  final root = '${Directory.current.path}/';
  final flakes = <JobFlake>[
    for (final test in rerun.failing)
      (
        part: part,
        file: test.file.startsWith(root)
            ? test.file.substring(root.length)
            : test.file,
        name: test.name,
        lines: rerun.failureOf(test),
      ),
  ];
  if (Platform.environment[jobFlakesVariable] case final folder?) {
    await Directory(folder).create(recursive: true);
    await File('$folder/$jobFlakesFile').writeAsString(jobFlakesText(flakes));
    await File('$folder/$jobFirstRunFile').writeAsString(rerun.first);
  }
  if (Platform.environment[jobSummaryVariable] case final summary?) {
    await File(summary).writeAsString(
      [
        '### Failed, then passed as it ran once more: $job',
        for (final flake in flakes) ...[
          '',
          '- `${flake.file}`${flake.name.isEmpty ? ', as it loaded' : ', "${flake.name}"'}',
          '',
          '  ```text',
          for (final line in const LineSplitter().convert(flake.lines))
            '  $line',
          '  ```',
        ],
        '',
      ].join('\n'),
      mode: FileMode.append,
    );
  }
}

/// What the job's log ends with once its tests failed with [exit]: each
/// failing test's lines, of its first run, then of the one after it, the
/// whole folded under its name; then why the job failed. [log] is the
/// output of its one run, for tests that didn't run again.
Iterable<String> _failures(LandStepsRan ran, String log, int exit) sync* {
  Iterable<String> folded(LandTest test, List<String> lines) => [
    '::group::❌ ${[test.file, if (test.name.isNotEmpty) test.name].join(': ')}',
    ...lines,
    '::endgroup::',
  ];
  if (ran.rerunOfFailed case final rerun?) {
    final again = '${rerun.output}';
    for (final test in {...rerun.failing, ...rerun.again}) {
      yield* folded(test, [
        'Its first run:',
        switch (failureIn(rerun.first, test, whole: true)) {
          '' => 'It passed.',
          final lines => lines,
        },
        'As it ran once more, in its company:',
        switch (failureIn(again, test, whole: true)) {
          '' => 'It\'s not among those that failed.',
          final lines => lines,
        },
      ]);
    }
  } else {
    for (final test in ran.failing) {
      yield* folded(test, [failureIn(log, test, whole: true)]);
    }
  }
  yield '::error::${ran.failedWords(exit)}';
}
